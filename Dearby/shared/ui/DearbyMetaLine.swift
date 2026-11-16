import SwiftUI

/// 목록 행과 상세 머리의 메타 줄(시안 `meta`): 아이콘 · 굵은 라벨 · 값. 값이 길면 라벨 옆 자리에서 줄바꿈한다.
/// 아이콘은 장식이라 화면 읽기에서 숨기고, 라벨과 값은 한 덩어리로 읽는다.
/// `accentValue`는 값을 청록 배지 글자(12/700)로 올린다: 내 활동 행의 다음 일정 D-day(시안 ① `D-5`)
struct DearbyMetaLine: View {
  let systemImage: String
  var label: String?
  let value: String
  var accentValue = false
  /// 값 뒤에 붙는 청록 배지 글(12/700): 날짜 뒤의 D-day(`모집 시작 12월 1일 (화) D-15`)
  var accent: String?
  /// 아이콘은 웹 MetaLine처럼 글자색 15pt이고 큰 글씨에서 글자와 함께 커진다
  @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 15

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Image(systemName: systemImage)
        .font(.system(size: iconSize))
        .foregroundStyle(Color(.textPrimary))
        .frame(width: iconSize)
        .accessibilityHidden(true)
      if let accent {
        // 라벨 · 날짜 · 남은 날을 한 글로 이어 큰 글씨에서 낱말 단위로 줄바꿈되게 한다(칸을 나누면 라벨이 글자마다 꺾인다)
        let labelText = Text(label ?? "")
          .font(.dearby(.controlLabel)).foregroundStyle(Color(.textPrimary))
        let valueText = Text(value.isEmpty ? "" : " \(value)")
          .font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
        let accentText = Text(" \(accent)")
          .font(.dearby(.badge)).foregroundStyle(Color.accentColor)
        Text("\(labelText)\(valueText)\(accentText)")
          .fixedSize(horizontal: false, vertical: true)
      } else if let label {
        Text(label)
          .dearbyText(.controlLabel)
          .foregroundStyle(Color(.textPrimary))
      }
      if accent == nil, !value.isEmpty {
        Text(value)
          .font(.dearby(accentValue ? .badge : .caption))
          .foregroundStyle(accentValue ? Color.accentColor : Color(.textSecondary))
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }
}
