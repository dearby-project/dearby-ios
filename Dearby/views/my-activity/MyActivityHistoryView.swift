import SwiftUI

/// 내 활동 참여 이력(시안 ⑧-0 · ⑧-0b): 홈의 `내 활동 ›`로 들어오는 날짜별 목록. 활동 시작일(참여 중 · 끝남) 또는 다음 일정 날짜
/// (대기 중 · 지원 · 찜)로 묶고(서버 `date`) 과거가 위, 처음에는 오늘 근처가 보인다. 고정 헤더는 보이는 맨 위 날짜이고
/// 누르면 날짜 피커(`DatePicker(.graphical)` 말풍선)가 열려 고른 날짜로 스크롤한다. 날짜 소제목 오른쪽에는 앞으로의 날짜만 `D-5`를 붙인다.
/// 행은 홈의 내 활동 행(`MyActivityRow`)이고 끝난 활동은 회색 `활동 종료` 줄이다. 로그인한 사용자의 목록이라 로그아웃하면 비운다.
/// 아직 없는 것: 캘린더 구독(webcal, 서버 #105) · `내 활동 | 팔로우` 전환(서버 #107) · 지도 버튼(⑩)
struct MyActivityHistoryView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = MyActivitiesStore(query: .history)
  @State private var model = MyActivityHistoryModel()
  @State private var answers = StageAnswerModel()
  @State private var toast: ToastMessage?
  /// 고치는 개인 기록(지난 활동 추가에서 직접 적은 것)
  @State private var editing: PersonalRecordValue?

  var body: some View {
    let today = CalendarDay.today()
    let groups = MyActivityLabels.groupByDate(store.entries)
    ScrollViewReader { proxy in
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
                MyActivityDayHeader(day: group.day, today: today).id(group.id)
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
                  .onAppear { model.rowAppeared(in: group.id) }
                  .onDisappear { model.rowDisappeared(in: group.id) }
                }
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
      .safeAreaInset(edge: .top, spacing: 0) {
        if let day = topDay(in: groups) {
          MyActivityTopDate(
            day: day, today: today, showsPicker: $model.showsPicker,
            select: { model.pick($0, in: groups) })
        }
      }
      .refreshable { await store.load(using: session) }
      .onChange(of: store.entries, initial: true) { model.update(groups: groups) }
      .onChange(of: store.status, initial: true) {
        if store.status == .loaded { model.scrollToTodayOnce(in: groups, today: today) }
      }
      .onChange(of: model.scrollTarget) {
        guard let target = model.scrollTarget else { return }
        model.scrollTarget = nil
        // 목록이 그려진 다음 틱에 움직인다(방금 받은 목록은 아직 배치 전일 수 있다)
        Task {
          await Task.yield()
          proxy.scrollTo(target, anchor: .top)
        }
      }
    }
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

  /// 고정 헤더의 날짜: 보이는 맨 위 묶음. 목록이 없으면 헤더도 없다
  private func topDay(in groups: [MyActivityLabels.DayGroup]) -> CalendarDay? {
    guard store.status == .loaded else { return nil }
    return groups.first { $0.id == model.topGroupID }?.day ?? groups.first?.day
  }
}

/// 날짜 소제목 줄(시안 `dh`): `11월 8일 일요일` + 앞으로의 날짜면 오른쪽에 청록 `D-5`(오늘은 `오늘`, 14일을 넘으면 날짜가 이미 보여서 없음, 지난 날짜도 없음. DayCount)
private struct MyActivityDayHeader: View {
  let day: CalendarDay
  let today: CalendarDay

  var body: some View {
    let remaining = today.days(until: day)
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(day.text(.full, today: today))
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
      if let count = DayCount.text(daysLeft: remaining) {
        Text(count)
          .font(.dearby(.badge))
          .foregroundStyle(Color.accentColor)
          // 화면 읽기: `D-5` 대신 `5일 후`
          .accessibilityLabel(remaining == 0 ? "오늘" : "\(remaining)일 후")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
    .listRowInsets(
      EdgeInsets(
        top: 16, leading: DearbyMetrics.screenHorizontal, bottom: 4,
        trailing: DearbyMetrics.screenHorizontal)
    )
    .listRowSeparator(.hidden)
  }
}

/// 목록 위에 고정되는 보이는 맨 위 날짜(시안 `hh`, 22/700 + 작은 아래 꺾쇠). 누르면 날짜 피커 말풍선이 열린다
private struct MyActivityTopDate: View {
  let day: CalendarDay
  let today: CalendarDay
  @Binding var showsPicker: Bool
  let select: (CalendarDay) -> Void

  var body: some View {
    HStack {
      Button {
        showsPicker = true
      } label: {
        HStack(spacing: 6) {
          Text(day.text(.dated, today: today))
            .dearbyText(.section)
            .foregroundStyle(Color(.textPrimary))
          Image(systemName: "chevron.down")
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        }
      }
      .buttonStyle(.dearbyPress)
      .accessibilityLabel("날짜 고르기, \(day.text(.dated, today: today))")
      .popover(isPresented: $showsPicker) {
        DatePicker(
          "날짜", selection: pickerSelection, displayedComponents: .date
        )
        .datePickerStyle(.graphical)
        .labelsHidden()
        .environment(\.calendar, CalendarDay.seoul)
        .environment(\.timeZone, CalendarDay.seoul.timeZone)
        // 말풍선은 내용이 폭을 정하는데 그래픽 달력은 스스로 폭을 주지 않아 한 열로 쪼그라든다(2026-11-17 시뮬레이터에서 재현). 폭을 직접 준다
        .frame(width: 320)
        .padding(12)
        .presentationCompactAdaptation(.popover)
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.vertical, 8)
    .background(Color(.screenBackground))
  }

  /// 피커는 `Date`를 쓰고 우리는 서울 날짜를 쓴다. 날짜를 고르면 그 서울 날짜를 넘긴다
  private var pickerSelection: Binding<Date> {
    Binding(
      get: { day.date(at: .startOfDay) },
      set: { select(CalendarDay.today(now: $0)) })
  }
}

#Preview {
  NavigationStack {
    MyActivityHistoryView()
  }
  .environment(SessionStore())
}
