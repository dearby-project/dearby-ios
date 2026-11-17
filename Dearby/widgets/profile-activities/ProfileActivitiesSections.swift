import SwiftUI

/// `List` 안에 놓는 내 프로필의 활동 탭(시안 ㉗-a): 섹션 `참여 중`(다음 일정이 가까운 순) → `지난 활동`(끝난 날이 최근인 순).
/// 순서는 서버가 정해 주고(`GET /v1/profiles/me/activities`) 지난 활동은 `status`가 `ENDED`인 행이다. 행은 홈의 내 활동 행이다.
/// 비어 있는 섹션은 그리지 않고, 둘 다 비면 한 줄 빈 표시를 둔다. 행을 누르면 활동 상세로 가는 값(`ActivityDestination`)을
/// 쓰므로 부르는 `NavigationStack`에 `dearbyDetailDestinations()`가 있어야 한다.
/// 지난 활동 추가(서버 participation.md): 목록에 없어 직접 적은 개인 기록(`본인이 기록함`)과 호스트의 확인을 기다리는 참여 확인 요청도
/// 섞여 나온다. 개인 기록은 활동 상세가 없어 누르면 고치기(`onEditPersonal`)이고, 맨 아래 `지난 활동 추가`가 그 화면으로 간다
struct ProfileActivitiesSections: View {
  let status: MyActivitiesStore.Status
  let items: [MyActivityEntry]
  let failureMessage: String?
  let onEditPersonal: (PersonalRecordValue) -> Void
  let reload: () -> Void

  var body: some View {
    switch status {
    case .loaded:
      let participating = items.filter { $0.status != .ended }
      let past = items.filter { $0.status == .ended }
      if items.isEmpty {
        Section {
          DearbyEmptyLine(text: "아직 참여한 활동이 없어요", systemImage: "person.crop.rectangle.stack")
        }
      }
      rows("참여 중", participating)
      rows("지난 활동", past)
      Section {
        NavigationLink {
          PastActivityAddView()
        } label: {
          Label("지난 활동 추가", systemImage: "plus.circle")
            .dearbyText(.bodyLarge)
            .foregroundStyle(Color.accentColor)
            .frame(minHeight: 44)
        }
      }
    case .failed:
      Section {
        DearbyFailureRow(message: failureMessage ?? "", retryTitle: "다시 불러오기", retry: reload)
      }
    case .idle, .loading:
      Section {
        ForEach(0..<2, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    }
  }

  @ViewBuilder
  private func rows(_ title: String, _ items: [MyActivityEntry]) -> some View {
    if !items.isEmpty {
      Section(title) {
        ForEach(items) { entry in
          switch entry {
          case .activity(let item):
            NavigationLink(value: ActivityDestination(item.activity)) {
              MyActivityRow(item: item)
            }
            .listRowInsets(.dearbyRow)
          case .personal(let record):
            Button {
              onEditPersonal(record.value)
            } label: {
              PersonalRecordRow(record: record)
            }
            .listRowInsets(.dearbyRow)
          }
        }
      }
    }
  }
}
