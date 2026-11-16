import Foundation

/// 선발 단계의 본인 기록(서버 participation.md "PUT · DELETE /v1/stage-records/{scheduleId}", 계약 02 "본인 기록").
/// 지원함으로 담은 활동의 선발 일정마다 `합격` · `불합격`을 남긴다. 버튼 이름은 고정이고 선택지는 종류(`PASSED` · `FAILED`)로 찾는다.
/// Dearby가 확인하지 않은 기록이라 화면은 `본인이 기록함`으로 표시한다
enum StageRecords {
  /// 남기거나(`optionID`) 지운다(nil). 서버는 그 일정이 딸린 활동의 내 활동을 돌려준다
  static func set(scheduleID: String, optionID: String?, using session: SessionStore) async throws
    -> MyActivity
  {
    #if DEBUG
      if DebugFixtures.isOn { throw StageRecordFixtureError() }
    #endif
    let path = "/v1/stage-records/\(scheduleID)"
    if let optionID {
      return try await session.send(
        APIRequest(method: .put, path: path, body: StageRecordBody(statusOptionId: optionID)))
    }
    return try await session.send(APIRequest(method: .delete, path: path))
  }

  /// 결과를 남길 수 있는 선발 일정: 합격이나 불합격 선택지가 있는 것
  static func recordable(_ mine: MyActivity) -> [MyActivitySchedule] {
    mine.resolved.schedules.filter { schedule in
      schedule.phase == .selection
        && schedule.statusOptions.contains { $0.kind == "PASSED" || $0.kind == "FAILED" }
    }
  }

  /// 시스템 알림(선발 결과 묻기)의 통과 · 탈락 행동: 내 활동을 물어 그 일정의 선택지를 종류로 찾아 남긴다
  static func answer(
    activityID: String, scheduleID: String, kind: String, optionID: String? = nil,
    using session: SessionStore
  ) async throws {
    // 알림이 선택지를 실어 왔으면 바로 남긴다(서버 #112 뒤로 늘 실린다)
    if let optionID {
      _ = try await set(scheduleID: scheduleID, optionID: optionID, using: session)
      return
    }
    let mine: MyActivity = try await session.send(
      APIRequest(method: .get, path: "/v1/my-activities/\(activityID)"))
    guard
      let option = mine.resolved.schedules.first(where: { $0.id == scheduleID })?.statusOptions
        .first(where: { $0.kind == kind })
    else { return }
    _ = try await set(scheduleID: scheduleID, optionID: option.id, using: session)
  }

  /// 수료 본인 기록(`PUT · DELETE /v1/my-activities/{activityId}/completion`, 수집한 활동에서만). 서버가 내 활동을 돌려준다
  static func setCompleted(_ completed: Bool, activityID: String, using session: SessionStore)
    async throws -> MyActivity
  {
    #if DEBUG
      if DebugFixtures.isOn { throw StageRecordFixtureError() }
    #endif
    return try await session.send(
      APIRequest(
        method: completed ? .put : .delete, path: "/v1/my-activities/\(activityID)/completion"))
  }

  /// 수료를 본인이 남길 수 있는지: 수집한 활동(바깥 신청)을 지원함에 담았고 참가자이며 이벤트가 아니다
  static func canRecordCompletion(_ mine: MyActivity, joinMode: JoinMode, programMode: String?)
    -> Bool
  {
    joinMode == .external && mine.saveType == .applied && mine.selectionStatus == .done
      && programMode != "EVENT"
  }

  static func failureMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.code == "NOT_APPLIED": "지원함에 담은 활동만 결과를 남길 수 있어요"
    case let error as APIError where error.code == "STAGE_NOT_IN_MY_SCHEDULES":
      "지금 고른 트랙에 없는 단계예요"
    case let error as APIError where error.code == "NOT_PARTICIPANT":
      "모든 단계를 합격으로 남긴 뒤에 수료를 기록할 수 있어요"
    case let error as APIError where error.code == "NOT_PROGRAM": "이벤트에는 수료가 없어요"
    case let error as APIError where error.code == "APP_JOIN_ACTIVITY": "이 활동의 수료는 주최 측이 표시해요"
    case let error as APIError where error.status == 404: "담은 활동을 찾을 수 없어요"
    default: "결과를 남기지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}

nonisolated private struct StageRecordBody: Encodable, Sendable {
  let statusOptionId: String
}

#if DEBUG
  /// 가짜 상태에서는 서버로 보내지 않는다(화면만 본다)
  private struct StageRecordFixtureError: Error {}
#endif
