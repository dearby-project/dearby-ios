import SwiftUI

/// 선발 결과 묻기의 질문 면(시안 ㉖-b): 민트 면(모서리 16)에 `서류 발표 결과를 남겨 주세요` 15/600, 아래 `통과`(청록 채움) · `탈락`(선 단추) · `아직 몰라요`(글자 단추).
/// 모달 없이 행 바로 아래(글 열)에 놓인다. 답하는 동안은 단추를 막는다
struct StageQuestionPanel: View {
  let question: StagePrompt.Question
  let isBusy: Bool
  let answer: (_ passed: Bool) -> Void
  let postpone: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("\(question.title) 결과를 남겨 주세요")
        .dearbyText(.innerTitle)
        .foregroundStyle(Color(.textPrimary))
      buttons
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(.tealSoft), in: .rect(cornerRadius: DearbyRadius.section, style: .continuous))
    .accessibilityElement(children: .contain)
  }

  private var buttons: some View {
    HStack(spacing: 8) {
      Button("통과") { answer(true) }
        .buttonStyle(.dearby(.primary, size: .small))
      Button("탈락") { answer(false) }
        .buttonStyle(.dearby(.outline, size: .small))
      Button("아직 몰라요", action: postpone)
        .dearbyText(.controlLabel)
        .foregroundStyle(Color(.mintForeground))
        .frame(minWidth: 44, minHeight: 44)
        .buttonStyle(.borderless)
    }
    .disabled(isBusy)
  }
}

/// 내 활동 행 + 선발 결과 질문: 질문이 있으면 행(누르면 활동 상세) 아래 글 열에 질문 면을 놓는다.
/// 답하면 서버가 돌려준 내 활동으로 목록을 바꾸고(`onAnswered`), 실패하면 토스트(`onFailure`)
struct MyActivityLinkRow: View {
  let item: MyActivity
  var tasks: ActivityTasks?
  /// 오늘 일정이 있는 활동의 오늘 카드(홈). 있으면 줄이 오늘 시각을 보이고 로고 아래에 `LIVE` 토글이 붙는다
  var today: TodayTimetableCard?
  let answers: StageAnswerModel
  let onAnswered: (MyActivity) -> Void
  let onFailure: (ToastMessage) -> Void
  @Environment(SessionStore.self) private var session

  var body: some View {
    if let question = StagePrompt.question(item), !answers.isHidden(question) {
      VStack(alignment: .leading, spacing: 8) {
        link
        StageQuestionPanel(
          question: question, isBusy: answers.busyScheduleID == question.scheduleID,
          answer: { passed in
            Task {
              switch await answers.answer(question, passed: passed, using: session) {
              case .success(let mine): onAnswered(mine)
              case .failure(let failure): onFailure(.failure(failure.message))
              }
            }
          },
          postpone: { answers.postpone(question) }
        )
        .padding(.leading, 76)
      }
    } else {
      link
    }
  }

  private var link: some View {
    let row = MyActivityRow(item: item, tasks: tasks, today: today)
    // `LIVE` 토글은 링크 밖에서 알약 자리에 얹는다(링크와 겹치지 않고 따로 눌리며, 화면 읽기에서도 따로 읽힌다)
    return NavigationLink(value: ActivityDestination(item.activity)) { row }
      .todayLiveToggleOverlay(activityID: item.activityId, isOn: row.hasLiveSlot)
  }
}

/// 활동 상세의 첫 질문 카드(시안 ㉖-b3): 머리 바로 아래 일정 카드 위에, 라벨(`D-DAY · 서류 발표`) → 제목(`결과를 남겨 주세요`) → 버튼 셋. `List` 안의 한 줄이다
struct StageQuestionCard: View {
  let question: StagePrompt.Question
  let isBusy: Bool
  let answer: (_ passed: Bool) -> Void
  let postpone: () -> Void

  var body: some View {
    DearbySectionCard {
      VStack(alignment: .leading, spacing: 4) {
        Text(question.label())
          .font(.dearby(.badge))
          .foregroundStyle(Color.accentColor)
        Text("\(question.title) 결과를 남겨 주세요")
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
          .accessibilityAddTraits(.isHeader)
      }
      HStack(spacing: 8) {
        Button("통과") { answer(true) }
          .buttonStyle(.dearby(.primary, size: .small))
        Button("탈락") { answer(false) }
          .buttonStyle(.dearby(.outline, size: .small))
        Button("아직 몰라요", action: postpone)
          .dearbyText(.controlLabel)
          .foregroundStyle(Color(.mintForeground))
          .frame(minWidth: 44, minHeight: 44)
          .buttonStyle(.borderless)
      }
      .disabled(isBusy)
    }
    .padding(.vertical, 6)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }
}
