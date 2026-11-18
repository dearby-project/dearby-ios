import SwiftUI

/// 목록 행과 상세 머리의 메타 줄(시안 `meta`): 아이콘 · 굵은 라벨 · 값. 값이 길면 라벨 옆 자리에서 줄바꿈한다.
/// 아이콘은 장식이라 화면 읽기에서 숨기고, 라벨과 값은 한 덩어리로 읽는다.
/// `lead`는 맨 앞에 오는 청록 배지 글자(12/700)다: D-n 규칙의 `D-5 · 코딩테스트 발표`(DayCount, 2026-11-18)
struct DearbyMetaLine: View {
  let systemImage: String
  var label: String?
  let value: String
  /// 맨 앞의 청록 배지 글(12/700)과 가운뎃점: `D-2 · 모집 시작 11월 20일 (금)`. 라벨 · 값은 그 뒤에 온다
  var lead: String?
  /// 아이콘은 웹 MetaLine처럼 글자색 15pt이고 큰 글씨에서 글자와 함께 커진다
  @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 15

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Image(systemName: systemImage)
        .font(.system(size: iconSize))
        .foregroundStyle(Color(.textPrimary))
        .frame(width: iconSize)
        .accessibilityHidden(true)
      if let lead {
        // 앞의 남은 날 · 라벨 · 값을 한 글로 이어 큰 글씨에서 낱말 단위로 줄바꿈되게 한다(칸을 나누면 라벨이 글자마다 꺾인다)
        let leadText = Text(lead)
          .font(.dearby(.badge)).foregroundStyle(Color.accentColor)
        let dotText = Text(label == nil ? "" : " · ")
          .font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
        let labelText = Text(label ?? "")
          .font(.dearby(.controlLabel)).foregroundStyle(Color(.textPrimary))
        let valueText = Text(value.isEmpty ? "" : " \(value)")
          .font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
        Text("\(leadText)\(dotText)\(labelText)\(valueText)")
          .fixedSize(horizontal: false, vertical: true)
      } else {
        if let label {
          Text(label)
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(.textPrimary))
        }
        if !value.isEmpty {
          Text(value)
            .font(.dearby(.caption))
            .foregroundStyle(Color(.textSecondary))
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .accessibilityElement(children: .combine)
  }
}
