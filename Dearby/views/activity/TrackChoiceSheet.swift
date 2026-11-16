import SwiftUI

/// 트랙 고르기 시트(계약 "트랙을 골라야 일정이 보입니다", 웹 `TrackSheet`): 일정이 갈리는 구분마다 묶음 목록 하나이고 줄을 누르면 그 항목이 골라진다
/// (고른 줄은 민트 면과 라디오). 모든 구분을 골라야 `일정 보기`가 눌린다. 지원자의 트랙에는 `내 트랙` 배지. 열 때 지금 보고 있는 트랙이 골라져 있다
struct TrackChoiceSheet: View {
  let choice: TrackChoice
  let onSubmit: ([String]) -> Void
  @Environment(\.dismiss) private var dismiss
  /// 구분 id → 고른 항목 id
  @State private var picked: [String: String]

  init(choice: TrackChoice, onSubmit: @escaping ([String]) -> Void) {
    self.choice = choice
    self.onSubmit = onSubmit
    _picked = State(
      initialValue: Dictionary(
        uniqueKeysWithValues: choice.groups.compactMap { group in
          group.tracks.first { choice.trackIds.contains($0.id) }.map { (group.id, $0.id) }
        }))
  }

  private var isComplete: Bool { choice.groups.allSatisfy { picked[$0.id] != nil } }

  var body: some View {
    NavigationStack {
      List {
        ForEach(choice.groups) { group in
          Section {
            ForEach(group.tracks) { track in
              let isSelected = picked[group.id] == track.id
              Button {
                picked[group.id] = track.id
              } label: {
                HStack(spacing: 12) {
                  Text(track.name)
                    .dearbyText(.bodyLarge)
                    .foregroundStyle(Color(.textPrimary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                  if choice.myTrackIds?.contains(track.id) == true {
                    // 고른 줄은 민트 면이라 그 위에서는 선 배지로 둔다
                    DearbyBadge("내 트랙", kind: isSelected ? .muted : .mint)
                  }
                  DearbyRadio(isSelected: isSelected)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
              }
              .listRowBackground(Color(isSelected ? .mintSolid : .screenBackground))
              .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
          } header: {
            DearbyListCaption(group.name)
          }
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("트랙 고르기")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(role: .close) { dismiss() }
        }
      }
      .dearbyBottomCTA("일정 보기", isEnabled: isComplete) {
        onSubmit(choice.groups.compactMap { picked[$0.id] })
        dismiss()
      }
    }
    .presentationDetents([.large])
  }
}
