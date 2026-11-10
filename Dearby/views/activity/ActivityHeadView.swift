import SwiftUI

/// 활동 상세의 머리(시안 ③ ④): 커버 → 종류 → 조직 · 프로그램 → 활동 이름 → 남은 시간 캡슐과 상태 배지 → 모집 · 활동 · 장소 줄.
/// 목록의 요약으로도 상세 응답으로도 그릴 수 있어서 상세가 오기 전에 줌 전환이 닿을 머리를 먼저 보인다.
/// 내 활동에 추가 · 캘린더 연동 버튼(다음 이슈)이 이 아래에 붙는다
struct ActivityHeadView: View {
  let head: ActivityHead
  let today: CalendarDay

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      ProgramCover(program: head.program)
      VStack(alignment: .leading, spacing: 4) {
        if let kind = ProgramKind.label(for: head.program.kind) {
          Label(kind, systemImage: ProgramKind.symbol(for: head.program.kind))
            .font(.dearby(.caption))
            .foregroundStyle(Color(.textSecondary))
        }
        Text(ActivityLabels.hostLine(head.program))
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
        Text(head.name)
          .font(.dearby(.title))
          .foregroundStyle(Color(.textPrimary))
          .accessibilityAddTraits(.isHeader)
      }
      badges
      VStack(alignment: .leading, spacing: 3) {
        if let recruitment = ActivityLabels.recruitmentText(head.recruitment, today: today) {
          DearbyMetaLine(systemImage: "calendar", label: "모집", value: recruitment)
        }
        if let period = periodLine {
          DearbyMetaLine(systemImage: "clock", label: "활동", value: period)
        }
        if let place = placeLine {
          DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
        }
      }
    }
  }

  /// 구분이 바꾸는 칸은 값 대신 어떤 묶음을 골라야 보이는지 안내한다(표시 규칙)
  private var periodLine: String? {
    head.periodPending.isEmpty
      ? ActivityLabels.headPeriod(head.period, today: today)
      : ActivityChoices.chooseText(head.periodPending)
  }

  private var placeLine: String? {
    head.placePending.isEmpty
      ? ActivityLabels.placeLine(head.place) : ActivityChoices.chooseText(head.placePending)
  }

  /// 남은 시간 캡슐(분 단위로 바뀐다)과 모집 상태 배지. 둘 다 없으면 줄 자체를 그리지 않는다
  @ViewBuilder
  private var badges: some View {
    if let badge = ActivityLabels.statusBadge(head.status) {
      HStack(spacing: 6) {
        TimelineView(.periodic(from: .now, by: 30)) { context in
          if let countdown = ActivityLabels.countdown(
            status: head.status, recruitment: head.recruitment, now: context.date)
          {
            Text(countdown.text)
              .font(.dearby(.badge))
              .foregroundStyle(.white)
              .padding(.horizontal, 10)
              .padding(.vertical, 4)
              .background(Color(.tealFill), in: .capsule)
              .accessibilityLabel(countdown.spoken)
          }
        }
        Text(badge)
          .font(.dearby(.badge))
          .foregroundStyle(Color.accentColor)
          .padding(.horizontal, 10)
          .padding(.vertical, 4)
          .background(Color(.tealSoft), in: .capsule)
      }
    }
  }
}

/// 프로그램 커버. 커버가 없거나 받지 못하면 브랜드 색 바탕에 프로그램 이름(시안 ④ "커버가 없을 때")
private struct ProgramCover: View {
  let program: Program

  var body: some View {
    Color.clear
      .aspectRatio(ratio, contentMode: .fit)
      .overlay {
        AsyncImage(url: URL.web(program.cover?.url)) { phase in
          if let image = phase.image {
            image.resizable().scaledToFill()
          } else {
            fallback
          }
        }
      }
      .clipShape(.rect(cornerRadius: DearbyRadius.card, style: .continuous))
      .accessibilityHidden(true)
  }

  /// 커버 비율을 따르되 너무 길거나 납작하지 않게
  private var ratio: CGFloat {
    guard let width = program.cover?.width, let height = program.cover?.height, height > 0 else {
      return 16.0 / 9.0
    }
    return min(max(CGFloat(width) / CGFloat(height), 1.3), 2.0)
  }

  private var fallback: some View {
    let tint = HexColor(program.brandColor) ?? HexColor(program.organization.brandColor)
    return Text(program.name)
      .font(.dearby(.title))
      .foregroundStyle(tint?.isLight == true ? Color.black.opacity(0.85) : Color.white)
      .multilineTextAlignment(.center)
      .padding(16)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(tint?.color ?? Color(.tealFill))
  }
}
