import Foundation
import Observation

/// 앱 참여 신청의 흐름(서버 participation.md "앱 참여 신청" · "지원서 질문과 답변", 웹 features/join-activity와 같은 동작):
/// 지원서 질문을 받아 두고(`GET /v1/activities/{id}/questions`, 토큰 없이), 신청 · 다시 신청 · 답 고치기 · 트랙 바꾸기는 모두
/// `POST /v1/activities/{id}/applications` 하나다(대기 · 승인이면 상태는 그대로이고 트랙과 답만 바뀐다). 낸 답은 `GET /v1/my-applications/{id}`.
/// 취소는 내 기록 지우기라 담기 모델(`ActivitySaveModel.remove`)이 한다
@Observable
final class JoinModel {
  let activityID: String
  /// 지원서 질문. 받기 전이면 nil(받기 전에는 시트를 열지 않는다: 질문 없이 열면 필수 답이 빠진다)
  private(set) var questions: [ApplicationQuestion]?
  /// 내 신청과 낸 답. 신청한 뒤에만 묻는다
  private(set) var application: MyApplication?
  private(set) var isLoadingQuestions = false
  private(set) var isApplying = false
  /// 시트 아래 한 줄(칸 하나를 짚지 않는 실패)
  var failure: String?
  /// 질문 id → 서버가 짚은 칸의 문제(필수 답 · 형식)
  private(set) var fieldErrors: [String: String] = [:]
  /// 정원이 찼다고 들은 트랙(409 `TRACK_FULL`). 남은 자리는 서버가 주지 않아 신청해 봐야 안다
  private(set) var fullTrackIDs: Set<String> = []
  /// 이 활동을 관리한다(`activity.edit`, `GET /v1/activities/{id}/my-permissions`, 웹과 같은 판정). 참여 막대 대신 안내 한 줄
  private(set) var isHost = false

  init(activityID: String) {
    self.activityID = activityID
  }

  /// 내 권한을 묻는다(로그인했을 때만). 못 받으면 관리자가 아닌 것으로 둔다
  func loadPermissions(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        isHost = DebugFixtures.value("HOST") == "1"
        return
      }
    #endif
    guard session.userID != nil else {
      isHost = false
      return
    }
    let mine: MyPermissions? = try? await session.send(
      APIRequest(method: .get, path: "/v1/activities/\(activityID)/my-permissions"))
    isHost = mine?.permissions.contains("activity.edit") ?? false
  }

  private nonisolated struct MyPermissions: Decodable, Sendable {
    let permissions: [String]
  }

  /// 질문을 받는다. 받았으면 true
  @discardableResult
  func loadQuestions(using session: SessionStore) async -> Bool {
    if questions != nil { return true }
    #if DEBUG
      if DebugFixtures.isOn {
        questions =
          DebugFixtures.decode(
            DebugFixtures.applicationQuestions, as: ApplicationQuestionSet.self
          ).questions
        return true
      }
    #endif
    isLoadingQuestions = true
    defer { isLoadingQuestions = false }
    do {
      let set: ApplicationQuestionSet = try await session.sendPublic(
        APIRequest(method: .get, path: "/v1/activities/\(activityID)/questions"))
      questions = set.questions
      return true
    } catch let error as APIError where error.status == 404 || error.code == "NOT_APP_JOIN" {
      // 질문을 둘 수 없는 활동이거나 질문 주소가 없는 서버: 질문 없이 신청한다
      questions = []
      return true
    } catch {
      return false
    }
  }

  /// 낸 답을 다시 받는다(신청한 뒤). 신청이 없으면 비운다
  func loadApplication(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        application = DebugFixtures.myApplication(activityID: activityID).map {
          DebugFixtures.decode($0, as: MyApplication.self)
        }
        return
      }
    #endif
    do {
      application = try await session.send(
        APIRequest(method: .get, path: "/v1/my-applications/\(activityID)"))
    } catch let error as APIError where error.status == 404 {
      application = nil
    } catch {}
  }

  /// 시트를 열 때 지난 실패를 지운다
  func resetErrors() {
    failure = nil
    fieldErrors = [:]
  }

  /// 신청한다. `answers`가 nil이면 낸 답 그대로(트랙만 바꾸기). 성공하면 서버가 돌려준 내 기록
  func apply(trackIDs: [String], answers: [AnswerBody]?, using session: SessionStore) async
    -> MyActivity?
  {
    guard !isApplying else { return nil }
    isApplying = true
    defer { isApplying = false }
    resetErrors()
    #if DEBUG
      if DebugFixtures.isOn {
        if let full = trackIDs.first(where: { DebugFixtures.fullTrackIDs.contains($0) }) {
          handle(DebugFixtures.trackFullError(full), trackIDs: trackIDs)
          return nil
        }
        return DebugFixtures.appliedActivity(activityID: activityID, trackIDs: trackIDs)
      }
    #endif
    do {
      let mine: MyActivity = try await session.send(
        APIRequest(
          method: .post, path: "/v1/activities/\(activityID)/applications",
          body: ApplicationBody(trackIds: trackIDs, answers: answers)))
      await loadApplication(using: session)
      return mine
    } catch SessionError.signedOut {
      return nil
    } catch is CancellationError {
      return nil
    } catch let error as APIError {
      handle(error, trackIDs: trackIDs)
      return nil
    } catch {
      failure = ApplicationText.failure(error)
      return nil
    }
  }

  /// 신청 실패를 그 자리에 둔다: 필수 답은 그 칸, 찬 트랙은 고를 수 없게 표시하고 시트 아래 한 줄
  private func handle(_ error: APIError, trackIDs: [String]) {
    switch error.code {
    case "ANSWER_REQUIRED":
      if let id = ApplicationText.trailingID(error),
        questions?.contains(where: { $0.id == id }) == true
      {
        fieldErrors[id] = "꼭 답해 주세요"
      } else {
        failure = ApplicationText.failure(error)
      }
    case "TRACK_FULL":
      if let id = ApplicationText.fullTrackID(error), trackIDs.contains(id) {
        fullTrackIDs.insert(id)
      }
      failure = ApplicationText.trackFull(error)
    default:
      failure = ApplicationText.failure(error)
    }
  }
}
