import SwiftUI

/// 트랙 고르기 시트(계약 "트랙을 골라야 일정이 보입니다", 웹 `TrackSheet`): 일정이 갈리는 구분마다 묶음 목록 하나이고 줄을 누르면 그 항목이 골라진다
/// (고른 줄은 민트 면과 라디오). 모든 구분을 골라야 `일정 보기`가 눌린다. 지원자의 트랙에는 `내 트랙` 배지. 열 때 지금 보고 있는 트랙이 골라져 있다.
/// * 정원을 둔 트랙은 이름 아래 `정원 30명`(서버 activity.md "트랙 설정". 남은 자리는 오지 않아 `정원이 찼어요`는 그릴 수 없다)
/// * 호스트가 다른 트랙의 일정을 가린 구분(`lockedGroupIDs`, 확정된 참가자만)은 내 트랙 줄만 두고 고를 수 없다
struct TrackChoiceSheet: View {
  let choice: TrackChoice
  /// 트랙 id → 정원(활동 한 건의 항목에서). 타임라인의 항목에는 정원이 없다
  var capacities: [String: Int] = [:]
  var lockedGroupIDs: Set<String> = []
  let onSubmit: ([String]) -> Void
  @Environment(\.dismiss) private var dismiss
  /// 구분 id → 고른 항목 id
  @State private var picked: [String: String]

  init(
    choice: TrackChoice, capacities: [String: Int] = [:], lockedGroupIDs: Set<String> = [],
    onSubmit: @escaping ([String]) -> Void
  ) {
    self.choice = choice
    self.capacities = capacities
    self.lockedGroupIDs = lockedGroupIDs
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
          let isLocked = lockedGroupIDs.contains(group.id)
          Section {
            ForEach(
              isLocked
                ? group.tracks.filter { choice.myTrackIds?.contains($0.id) == true } : group.tracks
            ) { track in
              let isSelected = picked[group.id] == track.id
              Button {
                picked[group.id] = track.id
              } label: {
                HStack(spacing: 12) {
                  VStack(alignment: .leading, spacing: 2) {
                    Text(track.name)
                      .dearbyText(.bodyLarge)
                      .foregroundStyle(Color(.textPrimary))
                    if let capacity = ActivityTimelineLabels.capacityText(capacities[track.id]) {
                      Text(capacity)
                        .dearbyText(.caption)
                        .foregroundStyle(Color(.textSecondary))
                    }
                  }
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
              .disabled(isLocked)
              .listRowBackground(Color(isSelected ? .mintSolid : .screenBackground))
              .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
          } header: {
            DearbyListCaption(group.name)
          } footer: {
            if isLocked {
              DearbyListCaption("호스트가 다른 \(group.name)의 일정을 가렸어요")
            }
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
        .sharedBackgroundVisibility(.hidden)
      }
      .dearbyBottomCTA("일정 보기", isEnabled: isComplete) {
        onSubmit(choice.groups.compactMap { picked[$0.id] })
        dismiss()
      }
    }
    .presentationDetents([.large])
  }
}
