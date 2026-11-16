import SwiftUI

/// 구분 고르기 메뉴에 넘기는 값: 묶음과 항목, 고른 항목 id, 고를 때 할 일
struct ActivityTrackPicker {
  let groups: [ActivityTrackGroup<ActivityTrackSummary>]
  let chosen: Set<String>
  /// 묶음에서 항목을 골랐다. nil이면 모두 해제(`선택 안 함`)
  let choose:
    (_ choice: (group: ActivityTrackGroup<ActivityTrackSummary>, trackID: String)?) -> Void
}

/// 구분 고르기 드롭다운(시안 ③-d ③-e): 묶음마다 소제목과 항목, 맨 아래 `선택 안 함`(모든 묶음 해제).
/// 고르지 않은 묶음이 남으면 고른 뒤에도 열려 있고 마지막 묶음을 고르면 닫힌다. 바깥을 누르면 닫힌다.
/// 메뉴는 코드로 열 수 없어 머리의 구분 줄과 카드의 `선택하기 ›`가 같은 내용의 메뉴를 각자 가진다
struct ActivityTrackMenu<Trigger: View>: View {
  let picker: ActivityTrackPicker
  @ViewBuilder let trigger: Trigger

  var body: some View {
    Menu {
      ForEach(picker.groups) { group in
        Section {
          ForEach(group.tracks) { track in
            let isChosen = picker.chosen.contains(track.id)
            Toggle(
              isOn: Binding(
                get: { isChosen },
                set: { _ in picker.choose((group, track.id)) })
            ) {
              Text(track.name)
              // 정원이 찬 트랙(서버 #277 `full`)은 미리 막는다. 이미 고른 트랙은 그대로 둔다
              if track.full == true { Text("정원이 찼어요") }
            }
            .disabled(track.full == true && !isChosen)
            .menuActionDismissBehavior(closesAfterChoosing(in: group) ? .automatic : .disabled)
          }
        } header: {
          Label(group.name, systemImage: ActivityLabels.trackSymbol(group.icon))
        }
      }
      Section {
        Button("선택 안 함") { picker.choose(nil) }
      }
    } label: {
      trigger
    }
    // 목록 줄 안에서 줄 전체가 아니라 이 글자만 눌리게 한다
    .buttonStyle(.borderless)
  }

  /// 이 묶음에서 고르면 모든 묶음을 고른 것이 된다
  private func closesAfterChoosing(
    in group: ActivityTrackGroup<ActivityTrackSummary>
  ) -> Bool {
    picker.groups.allSatisfy { other in
      other.id == group.id || other.tracks.contains { picker.chosen.contains($0.id) }
    }
  }
}

/// 카드 안의 `선택하기 ›`(시안 ③-f ③-h): 누르면 구분 고르기 메뉴가 열린다
struct ActivityTrackChooseButton: View {
  let picker: ActivityTrackPicker

  var body: some View {
    ActivityTrackMenu(picker: picker) {
      HStack(spacing: 2) {
        Text("선택하기")
        Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
          .accessibilityHidden(true)
      }
      .dearbyText(.controlLabel)
      .foregroundStyle(Color.accentColor)
    }
    .accessibilityHint("구분 고르기")
  }
}
