import Foundation

/// 프로젝트 저장 · 지우기 · 앱 미리 보기 · GitHub 가져오기 · 기여 수 세기가 실패했을 때 사용자에게 보이는 문구.
/// 로그인이 끝난 경우(`SessionError.signedOut`)는 부르는 쪽이 화면을 닫는다. 401은 세션이 refresh로 먼저 흡수한다
nonisolated enum ProjectFailure {
  static let tooOften = "너무 자주 요청했어요. 잠시 뒤 다시 시도해 주세요"
  static let offline = "인터넷 연결을 확인하고 다시 시도해 주세요"

  /// 프로젝트 저장 · 지우기
  static func saveMessage(for error: Error) -> String {
    switch error {
    case ProfileUpdateError.busy: return "저장하고 있어요. 잠시 뒤 다시 시도해 주세요"
    case APIError.transport: return offline
    case let error as APIError:
      switch (error.status, error.code) {
      case (400, _): return error.detail ?? "입력한 내용을 확인해 주세요"
      case (401, _): return "로그인이 만료됐어요. 다시 로그인해 주세요"
      case (409, "PROJECT_LIMIT_REACHED"):
        return "프로젝트는 \(ProjectLimits.projects)개까지 만들 수 있어요"
      case (429, _): return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      case (502, _): return "App Store에서 앱 정보를 가져오지 못했어요. 잠시 뒤 다시 시도해 주세요"
      default: return "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"
      }
    default: return "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 고치려던 프로젝트가 없다(다른 곳에서 지움 404) 또는 내 것이 아니다(403, 목록이 옛 계정의 것으로 남음): 목록을 다시 불러오고 시트를 닫는다
  static func isProjectGone(_ error: Error) -> Bool {
    guard case let error as APIError = error else { return false }
    return error.status == 404 || error.status == 403
  }

  /// 앱 링크 미리 보기. 틀린 주소(400)는 다시 시도해도 같다
  static func previewMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: return offline
    case let error as APIError where error.status == 400:
      return error.detail ?? "앱 링크로 읽을 수 없는 주소예요"
    case let error as APIError where error.status == 429: return tooOften
    default: return "앱 정보를 불러오지 못했어요"
    }
  }

  static func canRetryPreview(_ error: Error) -> Bool {
    if case let error as APIError = error, error.status == 400 { return false }
    return true
  }

  enum GitHubStep {
    /// 공개 저장소 목록
    case list
    /// 비공개 · 조직 저장소 가져오기
    case grant
    /// GitHub 연결
    case connect
    /// 기여 수 세기
    case count
  }

  /// GitHub 쪽 오류(서버 profile.md의 오류 표)
  static func githubMessage(for error: Error, step: GitHubStep) -> String {
    let fallback =
      switch step {
      case .list: "GitHub에서 저장소를 가져오지 못했어요. 잠시 뒤 다시 시도해 주세요"
      case .grant: "비공개 · 조직 저장소를 가져오지 못했어요. 잠시 뒤 다시 시도해 주세요"
      case .connect: "GitHub를 연결하지 못했어요. 잠시 뒤 다시 시도해 주세요"
      case .count: "기여 수를 세지 못했어요. 잠시 뒤 다시 세어 주세요"
      }
    if case APIError.transport = error { return offline }
    guard case let error as APIError = error else { return fallback }
    switch error.code {
    case "PROVIDER_DISABLED":
      return step == .count ? "지금은 기여 수를 셀 수 없어요" : "지금은 이 기능을 쓸 수 없어요"
    case "GITHUB_CODE_INVALID": return "GitHub 확인이 만료됐어요. 다시 시도해 주세요"
    case "SOCIAL_LINK_NOT_CONNECTED":
      return step == .count
        ? "GitHub를 연결하면 기여 수를 셀 수 있어요" : "GitHub가 연결돼 있지 않아요. 연결한 뒤 시도해 주세요"
    case "GITHUB_ACCOUNT_NOT_FOUND":
      return "연결한 GitHub 계정을 찾을 수 없어요. 설정에서 GitHub를 끊고 다시 연결해 주세요"
    case "GITHUB_ACCOUNT_MISMATCH": return "연결한 GitHub 계정과 다른 계정이에요. 연결한 계정으로 다시 시도해 주세요"
    case "GITHUB_CONTRIBUTIONS_RATE_LIMITED": return "기여 수를 너무 자주 세었어요. 잠시 뒤 다시 세어 주세요"
    case "SOCIAL_LINK_ALREADY_CONNECTED":
      return "다른 GitHub 계정이 이미 연결돼 있어요. 연결을 끊은 뒤 다시 연결해 주세요"
    case "PROFILE_NOT_FOUND": return "프로필을 먼저 만들어 주세요"
    default: break
    }
    if error.status == 429 { return tooOften }
    if step == .connect, error.status == 400, let detail = error.detail { return detail }
    if step == .connect, error.status == 401 {
      return "GitHub 연결을 확인하지 못했어요. 처음부터 다시 연결해 주세요"
    }
    return fallback
  }

  /// GitHub가 연결돼 있지 않다고 서버가 답했다(다른 곳에서 끊음): 프로필을 다시 불러와 줄을 맞춘다
  static func isGitHubDisconnected(_ error: Error) -> Bool {
    if case let error as APIError = error { return error.code == "SOCIAL_LINK_NOT_CONNECTED" }
    return false
  }

  /// 서버가 그 가져오기를 꺼 두었다(503)
  static func isProviderDisabled(_ error: Error) -> Bool {
    if case let error as APIError = error { return error.code == "PROVIDER_DISABLED" }
    return false
  }
}
