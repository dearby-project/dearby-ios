import Foundation

/// 상세 화면(활동 · 시리즈 · 조직 · 프로필)에서 공유하는 웹 주소.
/// 계약("상세의 주소와 공유하기"): `{웹}/activities/{id}` · `/programs/{id}` · `/organizations/{id}` · `/users/{핸들}`.
/// 앱이 받는 주소(`DeepLink`)와 같은 모양이라 받은 사람의 앱이 깔려 있으면 같은 상세가 열린다(유니버설 링크).
/// 웹 주소는 빌드 설정(`DEARBY_WEB_ORIGIN`)에서 오고 호스트를 적어 두지 않는다
enum DetailShareTarget: Equatable {
  case activity(id: String)
  case program(id: String)
  case organization(id: String)
  /// 핸들은 `@` 없이
  case profile(handle: String)

  /// 공유하는 웹 주소. 핸들이 비었으면 nil
  func url(webOrigin: URL = AppConfig.current.webOrigin) -> URL? {
    switch self {
    case .activity(let id): webOrigin.appending(path: "activities/\(id.lowercased())")
    case .program(let id): webOrigin.appending(path: "programs/\(id.lowercased())")
    case .organization(let id): webOrigin.appending(path: "organizations/\(id.lowercased())")
    case .profile(let handle):
      handle.isEmpty ? nil : webOrigin.appending(path: "users/\(handle.lowercased())")
    }
  }

  /// 공유 문구: `제목 · Dearby`(주소는 따로 붙는다)
  static func message(title: String) -> String {
    "\(title) · Dearby"
  }
}
