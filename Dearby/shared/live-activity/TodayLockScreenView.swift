import SwiftUI

// 잠금 화면 카드(시안 ㉕-a · ㉕-b). 앱의 홈 맨 위 Live 카드와 위젯 확장의 라이브 액티비티가 같은 뷰를 쓴다
// (계약 02 "앱의 Live 카드": 잠금 화면 모양 그대로). 이 파일은 앱과 위젯 확장(DearbyWidgets) 둘 다 컴파일한다(프로젝트의 동기화 폴더 예외).
// 그래서 앱의 다른 타입을 쓰지 않고 글꼴도 이름으로 직접 부른다.

extension TodayActivityAttributes {
  /// 잠금 화면 카드의 어두운 면(시스템이 라이브 액티비티를 라이트에서도 어둡게 그려 위젯 배경과 앱 카드가 같은 값을 쓴다)
  static let lockScreenSurface = Color(red: 0x16 / 255, green: 0x1A / 255, blue: 0x24 / 255)
}

/// 잠금 화면 카드(시안 ㉕-a · ㉕-b): 어두운 면에 `LIVE`(초록 점) · 남은 시간 → 지금 항목 제목(17/700) → 활동 이름 → 다음 항목 → 진행 막대.
/// 항목 사이 빈 시간이면 이동 모드(청록 `○○로 이동` → 다음 항목 → 빈 시간이 얼마나 지났는지 막대), 시작 전은 첫 항목과 시작까지 남은 시간,
/// 끝났으면 `오늘 일정이 모두 끝났어요`다. 시스템이 잠금 화면의 라이브 액티비티를 라이트 모드에서도 어둡게 그려 글자는 흰색으로 고정한다.
/// 위젯 확장에는 끄는 단추를 두지 않는다(계약 02: 끄는 곳은 iOS 시스템 설정). 앱의 홈 카드는 머리 줄의 `LIVE` 자리에 켜고 끄는 알약(`liveToggle`)을 얹는다
struct TodayLockScreenView: View {
  let attributes: TodayActivityAttributes
  let state: TodayActivityAttributes.ContentState
  let now: Date
  /// 앱의 홈 카드가 머리 줄의 `LIVE` 표시 자리에 얹는 켜고 끄는 알약(위젯 확장은 nil: 안내를 끄는 곳은 시스템 설정).
  /// 있으면 머리 줄 왼쪽의 점 · `LIVE` 글자 대신 이것이 앉는다(시작 전에는 `시작 전` 글자가 알약 옆에 붙는다)
  var liveToggle: AnyView?

  private static let live = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
  private static let teal = Color(red: 0x5F / 255, green: 0xD4 / 255, blue: 0xD2 / 255)

  var body: some View {
    let snapshot = state.snapshot(at: now)
    VStack(alignment: .leading, spacing: 6) {
      switch snapshot.phase {
      case .live:
        if let current = snapshot.current {
          session(current, next: snapshot.next)
        } else if let next = snapshot.next {
          moving(to: next)
        }
      case .before:
        if let first = snapshot.next { beforeStart(first) }
      case .ended:
        ended
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// 위 줄: 시점 표시(왼쪽)와 남은 시간(오른쪽)
  private func header(
    _ label: String, dot: Color, trailing: some View
  ) -> some View {
    HStack(spacing: 6) {
      if let liveToggle {
        // 알약 자리는 `LIVE`일 때만 `진행 중`으로 읽는다(`시작 전`에는 읽지 않고 옆 글자가 상태를 말한다)
        liveToggle.accessibilityHidden(label != "LIVE")
        if label != "LIVE" {
          Text(label)
            .font(.custom("Pretendard-Bold", size: 12, relativeTo: .caption))
            .foregroundStyle(dot)
        }
      } else {
        Circle().fill(dot).frame(width: 8, height: 8)
        Text(label)
          .font(.custom("Pretendard-Bold", size: 12, relativeTo: .caption))
          .foregroundStyle(dot)
      }
      Spacer(minLength: 8)
      trailing
    }
  }

  private func remaining(until target: Date, suffix: String, color: Color = .white) -> some View {
    HStack(spacing: 4) {
      Text(timerInterval: now...max(target, now.addingTimeInterval(1)), countsDown: true)
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
      Text(suffix)
    }
    .font(.custom("Pretendard-SemiBold", size: 13, relativeTo: .footnote))
    .foregroundStyle(color)
  }

  private func activityName(_ opacity: Double = 0.7) -> some View {
    Text(attributes.activityName)
      .font(.custom("Pretendard-Regular", size: 13, relativeTo: .footnote))
      .foregroundStyle(.white.opacity(opacity))
      .lineLimit(1)
  }

  private func nextLine(_ next: TodayActivityItem?) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      if let next {
        Text(next.displayTitle)
          .font(.custom("Pretendard-SemiBold", size: 13, relativeTo: .footnote))
          .foregroundStyle(.white)
          .lineLimit(1)
        Text(
          "→ "
            + ([
              "\(Self.clock(next.start)) 시작", next.placeText,
            ].compactMap { $0 }.joined(separator: " · "))
        )
        .font(.custom("Pretendard-Regular", size: 12, relativeTo: .caption))
        .foregroundStyle(.white.opacity(0.65))
        .lineLimit(1)
      }
    }
    .padding(.top, 6)
  }

  private func bar(_ range: ClosedRange<Date>) -> some View {
    ProgressView(timerInterval: range, countsDown: false) {
      EmptyView()
    } currentValueLabel: {
      EmptyView()
    }
    .progressViewStyle(.linear)
    .tint(Self.teal)
    .padding(.top, 8)
  }

  private func session(_ current: TodayActivityItem, next: TodayActivityItem?) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      header("LIVE", dot: Self.live, trailing: remaining(until: current.end, suffix: "남음"))
      Text(current.displayTitle)
        .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
        .foregroundStyle(.white)
        .lineLimit(2)
      activityName()
      nextLine(next)
      bar(current.start...max(current.end, current.start.addingTimeInterval(1)))
    }
  }

  /// 이동 모드: 지난 항목의 끝부터 다음 항목의 시작까지를 막대로 보인다
  private func moving(to next: TodayActivityItem) -> some View {
    let previousEnd =
      state.items.filter { $0.end <= now }.map(\.end).max() ?? now.addingTimeInterval(-60)
    return VStack(alignment: .leading, spacing: 6) {
      header(
        "LIVE", dot: Self.live,
        trailing: remaining(until: next.start, suffix: "후 시작", color: Self.teal))
      HStack(spacing: 8) {
        Image(systemName: "figure.walk")
          .font(.system(size: 20, weight: .semibold))
        Text(next.placeText.map { "\($0)(으)로 이동" } ?? "다음 항목으로 이동")
          .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
          .lineLimit(1)
      }
      .foregroundStyle(Self.teal)
      Text(next.displayTitle)
        .font(.custom("Pretendard-SemiBold", size: 13, relativeTo: .footnote))
        .foregroundStyle(.white)
        .lineLimit(1)
      activityName()
      bar(previousEnd...max(next.start, previousEnd.addingTimeInterval(1)))
    }
  }

  private func beforeStart(_ first: TodayActivityItem) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      header(
        "시작 전", dot: .white.opacity(0.6),
        trailing: remaining(until: first.start, suffix: "후 시작"))
      Text(first.displayTitle)
        .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
        .foregroundStyle(.white)
        .lineLimit(2)
      activityName()
      Text(
        ["\(Self.clock(first.start)) 시작", first.placeText].compactMap { $0 }.joined(
          separator: " · ")
      )
      .font(.custom("Pretendard-Regular", size: 12, relativeTo: .caption))
      .foregroundStyle(.white.opacity(0.65))
    }
  }

  private var ended: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label("오늘 일정이 모두 끝났어요", systemImage: "checkmark.circle")
        .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
        .foregroundStyle(.white)
      activityName()
    }
  }

  /// `10:50`. 항목 시각은 서울 시각이다(앱의 시간표 · 오늘 카드와 같게)
  static func clock(_ date: Date) -> String {
    var style = Date.FormatStyle(date: .omitted, time: .shortened)
    style.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
    style.locale = Locale(identifier: "en_GB")
    return date.formatted(style)
  }
}
