import SwiftUI

/// 내 활동 화면(시안 ⑧-0): 홈의 `내 활동 ›`로 들어오는 목록. 줄마다의 다음 날짜(줄 오른쪽 `D-n · 무엇`과 같은 날)로 묶고 날짜 소제목을 둔다
/// (계약 02 "내 활동 줄의 날짜 묶음"): `오늘` · `내일` · `11월 25일 (수)`, 가까운 날짜부터, 다음 날짜가 없는 줄(끝난 활동 · 찜 · 개인 기록)은 맨 아래 `날짜 없음`.
/// 행은 홈의 내 활동 행(`MyActivityRow`)이고 끝난 활동은 회색 `활동 종료` 줄이다. 로그인한 사용자의 목록이라 로그아웃하면 비운다.
/// 아직 없는 것: 캘린더 구독(webcal, 서버 #105) · `내 활동 | 팔로우` 전환(서버 #107) · 지도 버튼(⑩)
struct MyActivityHistoryView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = MyActivitiesStore(query: .history)
  @State private var answers = StageAnswerModel()
  @State private var toast: ToastMessage?
  /// 고치는 개인 기록(지난 활동 추가에서 직접 적은 것)
  @State private var editing: PersonalRecordValue?

  var body: some View {
    let today = CalendarDay.today()
    let groups = MyActivityLabels.groupByNextDay(store.entries) { entry in
      entry.activity.flatMap { MyActivityLabels.nextDay($0, today: today) }
    }
    List {
      Group {
        switch store.status {
        case .loaded where groups.isEmpty:
          Section {
            DearbyEmptyLine(text: "아직 담은 활동이 없어요", systemImage: "person.crop.rectangle.stack")
            NavigationLink {
              PastActivityAddView()
            } label: {
              Label("지난 활동 추가", systemImage: "plus.circle")
                .dearbyText(.bodyLarge)
                .foregroundStyle(Color.accentColor)
                .frame(minHeight: 44)
            }
          }
        case .loaded:
          ForEach(groups) { group in
            Section {
              ForEach(group.items) { entry in
                Group {
                  switch entry {
                  case .activity(let item):
                    MyActivityLinkRow(
                      item: item, answers: answers, onAnswered: { store.replace($0) },
                      onFailure: { toast = $0 }
                    )
                  case .personal(let record):
                    // 개인 기록은 활동 상세가 없다: 누르면 고치기 시트
                    Button {
                      editing = record.value
                    } label: {
                      PersonalRecordRow(record: record)
                    }
                  }
                }
                .listRowInsets(.dearbyRow)
              }
            } header: {
              DearbyDayHeader(title: MyActivityLabels.dayHeading(group.day, today: today))
            }
          }
        case .failed:
          Section {
            DearbyFailureRow(message: store.failureMessage ?? "", centered: true) {
              Task { await store.load(using: session) }
            }
          }
        case .idle, .loading:
          Section {
            ForEach(0..<3, id: \.self) { index in
              ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
            }
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    // 떠 있는 `캘린더 연동`이 마지막 행을 가리지 않게 끝에 여백을 둔다
    .contentMargins(.bottom, 80, for: .scrollContent)
    .refreshable { await store.load(using: session) }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("내 활동")
    .dearbyToast($toast)
    .toolbarVisibility(.hidden, for: .tabBar)
    // 지난 활동 추가(계약 05): Dearby를 쓰기 전에 참여한 활동을 활동 기록에 넣는다
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink {
          PastActivityAddView()
        } label: {
          Image(systemName: "plus")
        }
        .accessibilityLabel("지난 활동 추가")
      }
    }
    .sheet(
      item: $editing, onDismiss: { Task { await store.load(using: session) } }
    ) { PastActivityFormSheet(original: $0) }
    // 캘린더 구독(계약 "캘린더로 내보내기"): 담은 활동이 캘린더 앱에 들어가는 주소. 시안 `fab`처럼 오른쪽 아래에 떠 있는 청록 알약이다
    .overlay(alignment: .bottomTrailing) {
      NavigationLink {
        CalendarSubscriptionView()
      } label: {
        Label("캘린더 연동", systemImage: "calendar.badge.plus")
          .font(.dearby(.controlLabel))
          .foregroundStyle(.white)
          .padding(.leading, 16)
          .padding(.trailing, 20)
          .frame(height: 52)
          .background(Color(.tealFill), in: .capsule)
          .shadow(color: Color(.tealFill).opacity(0.32), radius: 12, y: 8)
      }
      .buttonStyle(.dearbyPress(cornerRadius: 26))
      .padding(.trailing, 20)
      .padding(.bottom, 16)
    }
    // 로그인 · 로그아웃 · 계정 바뀜에 맞춰 받는다. 상세에서 담기 · 빼기를 하고 돌아와도 다시 받는다
    .task(id: session.userID) { await store.load(using: session) }
  }
}

#Preview {
  NavigationStack {
    MyActivityHistoryView()
  }
  .environment(SessionStore())
}
