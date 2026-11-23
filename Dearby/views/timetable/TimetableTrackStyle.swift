import SwiftUI

/// 시간표의 트랙 색(1세대 시간표 · 웹 · Android와 같은 값). 열 순서대로 청록 · 남색 · 주황 · 분홍 · 연두 · 보라, 일곱째부터 되풀이.
/// 라이트는 파스텔 면 + 진한 글자, 다크는 같은 계열 색의 20% 불투명 면 + 옅은 글자.
/// 색만으로 구분하지 않도록 알약에는 늘 트랙 이름이 들어간다
struct TimetableTrackStyle {
  let face: Color
  let ink: Color

  private static func hex(_ value: UInt32, opacity: Double = 1) -> UIColor {
    UIColor(
      red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
      blue: CGFloat(value & 0xFF) / 255, alpha: opacity)
  }

  private static func adaptive(light: UIColor, dark: UIColor) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
  }

  /// (라이트 면, 라이트 글, 다크 면, 다크 글)
  private static let palette: [(UInt32, UInt32, UInt32, UInt32)] = [
    (0xCCFBF1, 0x134E4A, 0x2DD4BF, 0xCCFBF1),
    (0xE0E7FF, 0x312E81, 0x818CF8, 0xE0E7FF),
    (0xFFEDD5, 0x7C2D12, 0xFB923C, 0xFFEDD5),
    (0xFCE7F3, 0x831843, 0xF472B6, 0xFCE7F3),
    (0xECFCCB, 0x365314, 0xA3E635, 0xECFCCB),
    (0xF3E8FF, 0x581C87, 0xC084FC, 0xF3E8FF),
  ]

  /// 열 순서(0부터)의 색
  static func at(_ index: Int) -> TimetableTrackStyle {
    let entry = palette[((index % palette.count) + palette.count) % palette.count]
    return TimetableTrackStyle(
      face: adaptive(light: hex(entry.0), dark: hex(entry.2, opacity: 0.2)),
      ink: adaptive(light: hex(entry.1), dark: hex(entry.3)))
  }

  /// 묶음 안에서의 순서로 고른 색. 묶음을 모르면 첫 색
  static func of(trackID: String, groups: [ActivityTrackGroup<TrackChoiceTrack>])
    -> TimetableTrackStyle
  {
    for group in groups {
      if let index = group.tracks.firstIndex(where: { $0.id == trackID }) { return at(index) }
    }
    return at(0)
  }

  /// 공통 항목의 알약(`KEYNOTE` 등): 민트 면 + 민트 위 청록 글자
  static var common: TimetableTrackStyle {
    TimetableTrackStyle(face: Color(.tealSoft), ink: Color(.mintForeground))
  }
}

/// 트랙 알약: 항목 카드 · 목록 줄 위의 작은 것(`compact`)과 트랙 머리의 큰 것
struct TimetableTrackPill: View {
  let text: String
  let style: TimetableTrackStyle

  var body: some View {
    Text(text)
      .dearbyText(.microSemibold)
      .foregroundStyle(style.ink)
      .lineLimit(1)
      .padding(.horizontal, 8)
      .padding(.vertical, 2)
      .background(style.face, in: .capsule)
      .fixedSize()
  }
}

/// 목록 보기의 점을 잇는 선(1세대 활동 상세의 "행사 일정"): 왼쪽 시간, 가운데 점, 오른쪽 제목과 부가 줄.
/// 점은 청록, 담은 항목은 체크 든 채운 점, 쉬는 시간은 속 빈 점. 점과 점은 가는 세로선으로 잇고 첫 점 위 · 마지막 점 아래에는 선이 없다.
/// 아주 큰 글씨에서는 시간 열이 좁아 깨지므로 시간을 제목 위 줄로 옮긴다
struct TimetableDotRow<Content: View, Trailing: View>: View {
  enum Dot { case plain, picked, hollow, none }

  let time: String
  var dot = Dot.plain
  var isFirst = false
  var isLast = false
  var dimmed = false
  /// 있으면 줄(담기 단추 앞까지)이 누르는 단추가 된다
  var action: (() -> Void)?
  var spoken: String?
  var hint: String?
  @ViewBuilder var content: Content
  @ViewBuilder var trailing: Trailing
  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .caption) private var timeWidth: CGFloat = 104
  /// 첫 줄 가운데까지(점이 앉는 높이)
  @ScaledMetric(relativeTo: .subheadline) private var dotCenter: CGFloat = 20

  private let railWidth: CGFloat = 20

  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      if let action {
        Button(action: action) { main }
          .buttonStyle(.dearbyPress(cornerRadius: DearbyRadius.control))
          .accessibilityLabel(spoken ?? "")
          .accessibilityHint(hint ?? "")
      } else {
        main
      }
      trailing
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private var main: some View {
    HStack(alignment: .top, spacing: 8) {
      if !typeSize.isAccessibilitySize {
        Text(time)
          .dearbyText(.caption)
          .monospacedDigit()
          .foregroundStyle(Color(.textSecondary))
          .frame(width: timeWidth, alignment: .leading)
          .padding(.top, dotCenter - 10)
          .accessibilityHidden(true)
      }
      rail
      VStack(alignment: .leading, spacing: 2) {
        if typeSize.isAccessibilitySize {
          Text(time)
            .dearbyText(.caption)
            .monospacedDigit()
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        }
        content
      }
      .opacity(dimmed ? 0.6 : 1)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.vertical, 8)
    }
    .contentShape(.rect)
  }

  private var rail: some View {
    ZStack(alignment: .top) {
      if isFirst && isLast {
        EmptyView()
      } else if isLast {
        Rectangle().fill(Color(.divider)).frame(width: 1, height: dotCenter)
      } else {
        Rectangle().fill(Color(.divider)).frame(width: 1)
          .frame(maxHeight: .infinity)
          .padding(.top, isFirst ? dotCenter : 0)
      }
      dotView.offset(y: dotCenter - (dot == .picked ? 9 : 4))
    }
    .frame(width: railWidth)
    .frame(maxHeight: .infinity, alignment: .top)
    .accessibilityHidden(true)
  }

  @ViewBuilder
  private var dotView: some View {
    switch dot {
    case .plain:
      Circle().fill(Color(.tealFill)).frame(width: 8, height: 8)
    case .picked:
      Image(systemName: "checkmark.circle.fill")
        .font(.system(size: 18))
        .foregroundStyle(Color(.tealFill))
        .background(Color(.screenBackground), in: .circle)
    case .none:
      EmptyView()
    case .hollow:
      Circle().fill(Color(.screenBackground))
        .overlay { Circle().strokeBorder(Color(.textSecondary), lineWidth: 1.5) }
        .frame(width: 8, height: 8)
    }
  }
}

/// 목록 줄 제목 아래의 옅은 줄: 트랙 알약(공통 항목은 `KEYNOTE` 같은 표시 이름) · 부가 글(발표자 등)
struct TimetableItemCaption: View {
  let item: TimetableItem
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  /// 알약 뒤에 붙일 글(발표자 · 소속 · 장소)
  let text: String

  var body: some View {
    let tracks = groups.flatMap(\.tracks).filter { item.trackIds.contains($0.id) }
    let common = item.trackIds.isEmpty ? (ActivityLabels.nonEmpty(item.label) ?? "공통") : nil
    if !tracks.isEmpty || common != nil || !text.isEmpty {
      WrappingHStack(spacing: 6) {
        ForEach(tracks) { track in
          TimetableTrackPill(
            text: track.name, style: .of(trackID: track.id, groups: groups))
        }
        if let common { TimetableTrackPill(text: common, style: .common) }
        if !text.isEmpty {
          Text(text)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .multilineTextAlignment(.leading)
        }
      }
    }
  }
}
