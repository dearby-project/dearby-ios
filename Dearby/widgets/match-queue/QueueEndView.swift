import SwiftUI

/// 맞춤 대기열을 다 봤을 때(시안 ㉒-b): 그림 + 제목 + 보조 문구 한 묶음이 가운데에 오고, 이번 묶음에서 찜한 활동이 있으면 그 아래에 목록으로 보인다
/// (2026-11-17 결정: 다 보고 나서 찜한 것을 다시 찾아볼 수 있게. 누르면 그 활동의 상세). 더 받아도 그대로였거나 오늘 고른 활동이 없으면 제목이 "오늘 더 고를 활동이 없어요"다
struct QueueEndView: View {
  let title: String
  /// 이번 묶음에서 찜한 활동(묶음 순서)
  var bookmarked: [QueueItem] = []
  var onOpen: (QueueItem) -> Void = { _ in }

  var body: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(spacing: 24) {
          VStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
              .font(.system(size: bookmarked.isEmpty ? 112 : 72))
              .foregroundStyle(Color(.tealFill))
              .padding(.bottom, 16)
              .accessibilityHidden(true)
            Text(title)
              .dearbyText(.section)
              .foregroundStyle(Color(.textPrimary))
            Text("내일 새 활동을 골라 드려요")
              .dearbyText(.body)
              .foregroundStyle(Color(.textSecondary))
          }
          .multilineTextAlignment(.center)
          .accessibilityElement(children: .combine)
          if !bookmarked.isEmpty { bookmarkedList }
        }
        .frame(maxWidth: .infinity, minHeight: geometry.size.height)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private var bookmarkedList: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("이번 묶음에서 찜한 활동")
        .dearbyText(.controlLabel)
        .foregroundStyle(Color(.textSecondary))
        .accessibilityAddTraits(.isHeader)
      VStack(spacing: 0) {
        ForEach(Array(bookmarked.enumerated()), id: \.element.id) { index, item in
          if index > 0 { Rectangle().fill(Color(.divider)).frame(height: 0.5) }
          Button {
            onOpen(item)
          } label: {
            HStack(spacing: 8) {
              VStack(alignment: .leading, spacing: 1) {
                Text(item.activity.name)
                  .dearbyText(.innerTitle)
                  .foregroundStyle(Color(.textPrimary))
                  .multilineTextAlignment(.leading)
                Text(ActivityLabels.hostLine(item.program))
                  .dearbyText(.caption)
                  .foregroundStyle(Color(.textSecondary))
                  .lineLimit(1)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(.textSecondary))
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .contentShape(.rect)
          }
          .buttonStyle(.dearbyPress(cornerRadius: 0))
        }
      }
      .background(Color(.card), in: .rect(cornerRadius: DearbyRadius.section, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: DearbyRadius.section, style: .continuous)
          .strokeBorder(Color(.cardBorder), lineWidth: 1)
      }
      .clipShape(.rect(cornerRadius: DearbyRadius.section, style: .continuous))
    }
    .padding(.horizontal, 4)
  }
}
