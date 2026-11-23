import SwiftUI

/// 맞춤 대기열의 카드(시안 ㉒ "소개팅 앱 카드식"): 카드 한 장이 시리즈(프로그램) 하나다(2026-11-23). 프로그램 커버(없으면 브랜드 색 위 로고) 전면에 아래 스크림(검정 0 → 85%)을 깔고
/// 종류 · 여는 쪽 → 시리즈 이름(글자 계층 title) → 대표 활동 한 줄(`11기 · 모집 중`) → 유리 칩(기수 n개 · 활동 기간 · 장소 · 이유 칩에 없는 분야) → 마감 캡슐과 ⓘ.
/// 시간 · 모집 상태 · 마감 캡슐은 대표 활동(`item.activity`)의 것이다.
/// 비율은 세로 9:16이고 크기는 부르는 쪽이 정한다(계약 "맞춤 대기열 화면"). 위아래로 넘기는 일은 감싼 스크롤이 맡는다.
/// 카드를 한 번 누르면 바로 시리즈 화면(`Button`, 두 번 누르기를 기다리지 않는다). 화면 읽기에는 한 덩어리로 읽고
/// 자세히 · 찜 · 건너뛰기 · 이 시리즈 다시 안 보기(관심 없어요)를 동작으로 제공한다.
/// 카드 안 글은 크기에 상한을 둔다(접근성 1단계까지): 9:16 카드는 크기가 정해져 있어 그보다 커지면 글이 카드 밖으로 밀려난다.
/// 칩 · 마감 캡슐은 글자와 함께 커지고 두 줄까지 쓴다(자르지 않는다)
struct QueueActivityCard: View {
  let item: QueueItem
  let onOpen: () -> Void
  let onLike: () -> Void
  let onSkip: () -> Void
  let onDismiss: () -> Void
  /// 모집 예정 카드의 "열리면 알림" · 모집 마감 카드의 "시리즈 팔로우"(화면 읽기 동작으로만 쓴다. 단추는 행동 줄에 있다)
  let onToggleAlert: () -> Void
  let onToggleFollow: () -> Void

  /// 글 묶음의 잰 높이(로고 상자 자리)
  @State private var textHeight: CGFloat = 200

  private struct Chip: Hashable {
    let systemImage: String
    var label: String?
    let text: String
  }

  private var program: Program { item.program }
  private var host: String { program.hostName ?? program.name }

  /// 대표 활동의 모집 상태 글(`모집 중` · `모집 예정` · `모집 마감` · 활동 기간이 끝났으면 `끝남`). 모르는 상태면 nil
  private var statusText: String? {
    ActivityLabels.queueStatusText(
      item.activity.recruitmentStatus, period: item.activity.period, today: .today())
  }

  /// 제목 아래 대표 활동 한 줄: `11기 · 모집 중`(마감 · 시작 날짜는 이유 칩과 마감 캡슐이 말한다)
  private var representativeLine: String {
    [item.representativeName, statusText].compactMap(\.self).joined(separator: " · ")
  }

  /// 기수 수 · 활동 기간 · 장소 · 이유 칩에 없는 분야
  private var chips: [Chip] {
    var chips: [Chip] = []
    if item.activityCount >= 2 {
      chips.append(Chip(systemImage: "square.stack", text: "기수 \(item.activityCount)개"))
    }
    if let period = ActivityLabels.headPeriod(item.activity.period, today: .today()) {
      chips.append(Chip(systemImage: "calendar", label: "활동", text: period))
    }
    if let place = ActivityLabels.placeLine(item.activity.place) {
      chips.append(Chip(systemImage: "mappin", text: place))
    }
    chips += item.fields.filter { !item.reasons.contains($0.name) }.map {
      Chip(systemImage: "tablecells", text: $0.name)
    }
    return chips
  }

  /// 남은 시간 캡슐: `D-12 · 마감`, 모집 예정은 `D-2 · 모집 시작`, 14일을 넘으면 `12월 23일 (수) · 마감`(DayCount)
  private var countdown: (text: String, spoken: String)? {
    ActivityLabels.headCountdown(
      status: item.activity.recruitmentStatus, recruitment: item.activity.recruitment, now: .now
    ).map {
      (
        DayCount.badge(
          $0.text, what: ActivityLabels.headCountdownWhat(item.activity.recruitmentStatus)),
        $0.spoken
      )
    }
  }

  var body: some View {
    // 카드 전체가 `자세히` 단추다(한 번 누르면 바로 열린다). ⓘ는 같은 동작의 작은 단추라 카드 단추 안에 겹쳐 넣지 않고 위에 얹는다
    Button(action: onOpen) { face }
      .buttonStyle(.plain)
      .overlay(alignment: .bottomTrailing) { infoButton }
      .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
      .shadow(color: Color(.cardShadow), radius: 10, y: 4)
      .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(program.name), \(host)")
      .accessibilityValue(spokenDetails)
      .accessibilityAddTraits(.isButton)
      .accessibilityAction(named: "자세히", onOpen)
      .accessibilityAction(named: item.bookmarked ? "찜 취소" : "찜", onLike)
      .accessibilityAction(named: "건너뛰기", onSkip)
      .accessibilityActions {
        // 모집 상태에 맞는 것만 둔다: 모집 예정이면 알림, 모집 마감이면 시리즈 팔로우
        if item.activity.recruitmentStatus == .upcoming {
          Button(item.recruitmentAlert ? "열리면 알림 취소" : "열리면 알림", action: onToggleAlert)
        }
        if item.activity.recruitmentStatus == .closed {
          Button(item.programFollowed ? "시리즈 팔로우 취소" : "시리즈 팔로우", action: onToggleFollow)
        }
      }
      .accessibilityAction(named: "이 시리즈 다시 안 보기", onDismiss)
      .accessibilityAction(.default, onOpen)
  }

  /// 카드 앞면: 커버 위에 스크림과 글
  private var face: some View {
    ZStack(alignment: .bottomLeading) {
      // 커버가 없으면 로고 상자는 글 묶음 위 남는 자리의 가운데에 둔다(글 묶음 높이를 잰 값만큼 올림. 큰 글씨에서 글과 겹치지 않게)
      QueueCoverTile(
        program: program, logoSize: 76, logoBottomInset: program.cover == nil ? textHeight : 0)
      VStack(alignment: .leading, spacing: 8) {
        kindLine
        Text(program.name)
          .dearbyText(.title)
          .lineSpacing(0)
          .fixedSize(horizontal: false, vertical: true)
        Text(representativeLine)
          .dearbyText(.innerTitle)
          .foregroundStyle(.white.opacity(0.9))
          .fixedSize(horizontal: false, vertical: true)
        if !chips.isEmpty {
          WrappingHStack(spacing: 6) {
            ForEach(chips, id: \.self) { chip in
              chipView(chip)
            }
          }
        }
        HStack(alignment: .bottom) {
          if let countdown {
            Label(countdown.text, systemImage: "flag")
              .font(.dearby(.badge))
              .foregroundStyle(.white)
              .lineLimit(2)
              .padding(.horizontal, 12)
              .padding(.vertical, 6)
              .frame(minHeight: 32)
              .background(Color(.tealFill), in: .rect(cornerRadius: 16, style: .continuous))
          }
          Spacer(minLength: 0)
          // ⓘ가 들어갈 자리(눌리는 단추는 `infoButton`)
          Color.clear.frame(width: 44, height: 44)
        }
        .padding(.top, 4)
      }
      .foregroundStyle(.white)
      .padding(18)
      .padding(.top, 40)
      .dynamicTypeSize(...DynamicTypeSize.accessibility1)
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        textHeight = $0
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        LinearGradient(
          stops: [
            .init(color: .black.opacity(0), location: 0),
            .init(color: .black.opacity(0.8), location: 0.3),
            .init(color: .black.opacity(0.85), location: 1),
          ], startPoint: .top, endPoint: .bottom))
    }
  }

  private var infoButton: some View {
    Button(action: onOpen) {
      Image(systemName: "info")
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(.white)
        .frame(width: 36, height: 36)
        .glassEffect(.regular, in: .circle)
        // 눈에 보이는 원은 36이고 누르는 자리는 44까지 넓힌다
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(.rect)
    }
    .accessibilityLabel("자세히")
    .padding(18)
  }

  /// 화면 읽기에는 종류 · 태그 · 마감까지 한 덩어리로 읽는다
  private var spokenDetails: String {
    var parts = [ProgramKind.label(for: program.kind), representativeLine].compactMap { $0 }
    parts += chips.map { [$0.label, $0.text].compactMap { $0 }.joined(separator: " ") }
    parts += item.reasons
    if let countdown { parts.append(countdown.spoken) }
    return parts.joined(separator: ", ")
  }

  private var kindLine: some View {
    HStack(spacing: 5) {
      Image(systemName: ProgramKind.symbol(for: program.kind))
      Text("\(ProgramKind.label(for: program.kind) ?? "") · \(host)")
    }
    .dearbyText(.controlLabel)
    .foregroundStyle(.white.opacity(0.8))
  }

  private func chipView(_ tag: Chip) -> some View {
    // 라벨과 값을 한 글로 이어 두 줄 안에서 낱말 단위로 줄바꿈한다
    HStack(alignment: .firstTextBaseline, spacing: 5) {
      Image(systemName: tag.systemImage)
      if let label = tag.label {
        Text("\(Text(label).fontWeight(.semibold)) \(tag.text)")
      } else {
        Text(tag.text)
      }
    }
    .dearbyText(.caption)
    .foregroundStyle(.white)
    .lineLimit(2)
    .multilineTextAlignment(.leading)
    .padding(.horizontal, 11)
    .padding(.vertical, 5)
    .frame(minHeight: 30)
    .glassEffect(.regular, in: .rect(cornerRadius: 15, style: .continuous))
  }
}
