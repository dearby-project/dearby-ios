import SwiftUI

/// "열리면 알림"(계약 02 "발견" · 서버 discover.md): 모집 예정인 활동에 걸어 두면 모집이 시작될 때 알림을 한 번 받는다.
/// 걸기 `PUT /v1/recruitment-alerts/{activityId}`, 풀기 `DELETE`. 로그인이 필요해서 부르는 쪽이 로그인 시트를 거친다
enum RecruitmentAlert {
  /// 건다(`alerted` true) 또는 푼다. 이미 그 상태여도 서버는 같은 답을 준다
  static func set(_ alerted: Bool, activityID: String, using session: SessionStore) async throws {
    let path = "/v1/recruitment-alerts/\(activityID)"
    if alerted {
      let _: RecruitmentAlertState = try await session.send(APIRequest(method: .put, path: path))
    } else {
      try await session.send(APIRequest(method: .delete, path: path))
    }
  }

  /// 내가 걸었는지(활동 상세). 로그아웃이거나 받지 못하면 false
  static func isSet(activityID: String, using session: SessionStore) async -> Bool {
    #if DEBUG
      if DebugFixtures.isOn { return DebugFixtures.value("ALERT") == "on" }
    #endif
    guard session.userID != nil else { return false }
    let state: RecruitmentAlertState? = try? await session.send(
      APIRequest(method: .get, path: "/v1/recruitment-alerts/\(activityID)"))
    return state?.alerted ?? false
  }

  /// 걸거나 풀지 못했을 때의 문구
  static func failureMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.code == "RECRUITMENT_NOT_UPCOMING":
      "이미 모집이 시작됐거나 끝난 활동이에요"
    case let error as APIError where error.status == 404: "찾을 수 없는 활동이에요"
    default: "알림을 바꾸지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}

/// "열리면 알림" 단추(민트 작은 버튼). 걸었으면 채운 종과 `알림 받는 중`으로 바뀌고 다시 누르면 푼다
struct RecruitmentAlertButton: View {
  let isOn: Bool
  var isBusy = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 4) {
        Image(systemName: isOn ? "bell.fill" : "bell")
          .accessibilityHidden(true)
        Text(isOn ? "알림 받는 중" : "열리면 알림")
      }
    }
    .buttonStyle(.dearby(isOn ? .outline : .mint, size: .small))
    .disabled(isBusy)
    .accessibilityLabel("열리면 알림")
    .accessibilityValue(isOn ? "켜짐" : "꺼짐")
    .accessibilityHint(isOn ? "누르면 알림을 취소해요" : "모집이 시작되면 알림을 한 번 보내요")
  }
}

/// 활동 상세 행동 줄의 "열리면 알림" 칸: 담기 칸(`ActivitySaveButton`)과 같은 부품 · 같은 크기다.
/// 걸지 않았으면 빈 종과 `열리면 알림`(카드 면), 걸었으면 채운 종과 `알림 받는 중`(민트 면)이고 다시 누르면 푼다
struct RecruitmentAlertTile: View {
  let isOn: Bool
  var isBusy = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      DearbyActionTile(
        title: isOn ? "알림 받는 중" : "열리면 알림", systemImage: isOn ? "bell.fill" : "bell",
        isOn: isOn)
    }
    .buttonStyle(.borderless)
    .disabled(isBusy)
    .accessibilityLabel("열리면 알림")
    .accessibilityValue(isOn ? "켜짐" : "꺼짐")
    .accessibilityHint(isOn ? "누르면 알림을 취소해요" : "모집이 시작되면 알림을 한 번 보내요")
  }
}

#Preview {
  VStack(spacing: 12) {
    RecruitmentAlertButton(isOn: false) {}
    RecruitmentAlertButton(isOn: true) {}
  }
  .padding()
  .background(Color(.screenBackground))
}
