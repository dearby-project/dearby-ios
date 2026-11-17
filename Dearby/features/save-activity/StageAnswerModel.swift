import Foundation
import Observation

/// 선발 결과 묻기(`StagePrompt`)에 답한다: `통과` · `탈락`은 `PUT /v1/stage-records/{scheduleId}`로 남기고 서버가 돌려준 내 활동으로 목록을 바꾸며,
/// `아직 몰라요`는 이 실행 동안 그 질문을 접는다(다음 날 같은 시각의 알림은 서버가 한 번 다시 보낸다)
@Observable
final class StageAnswerModel {
  private(set) var busyScheduleID: String?
  private(set) var postponed: Set<String> = []

  func isHidden(_ question: StagePrompt.Question) -> Bool {
    postponed.contains(question.scheduleID)
  }

  func postpone(_ question: StagePrompt.Question) {
    postponed.insert(question.scheduleID)
  }

  /// 남긴다. 성공하면 서버의 내 활동을, 실패하면 알릴 글을 돌려준다
  func answer(_ question: StagePrompt.Question, passed: Bool, using session: SessionStore) async
    -> Result<MyActivity, StageAnswerFailure>
  {
    busyScheduleID = question.scheduleID
    defer { busyScheduleID = nil }
    do {
      let mine = try await StageRecords.set(
        scheduleID: question.scheduleID,
        optionID: passed ? question.passedOptionID : question.failedOptionID, using: session)
      return .success(mine)
    } catch {
      return .failure(StageAnswerFailure(message: StageRecords.failureMessage(for: error)))
    }
  }
}

nonisolated struct StageAnswerFailure: Error, Sendable {
  let message: String
}
