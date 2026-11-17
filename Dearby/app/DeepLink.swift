import DearbyCore
import Foundation

/// 앱이 받는 주소: 웹 주소(유니버설 링크 `https://dearby.wid.io.kr/…`)와 `dearby://` 스킴. 두 주소가 같은 경로를 같은 화면으로 잇는다.
///
/// | 경로 | 가는 곳 |
/// | --- | --- |
/// | `/x#<코드>` | QR 탭에서 바로 받기(받은 뒤 상세는 연락처 탭) |
/// | `/claim#<코드>` | 웹에서 받아 둔 명함(게스트)을 로그인한 계정으로 옮기기 |
/// | `/activities/{id}` · `/programs/{id}` · `/organizations/{id}` | 그 상세 화면 |
/// | `/activities/{id}/timetable` | 그 활동의 오늘 "내 일정"(잠금 화면의 진행 중 표시를 누르면 `dearby://`로 온다) |
/// | `/users/{handle}` | 그 사람의 프로필 |
/// | `/verify-affiliation?…oobCode=…` | 소속 인증 메일의 링크(Firebase가 돌려보낸 주소): 소속 추가를 잇는다 |
/// | `/discover` · `/qr`(옛 `/cards`) · `/contacts` · `/profile` · `/`(`/home`) | 그 탭 |
/// | 그 밖 | 가장 가까운 탭의 첫 화면(Safari로 넘기지 않는다: 웹이 다시 앱을 열어 왕복하지 않게) |
///
/// `dearby://`는 호스트가 첫 조각이다(`dearby://activities/{id}`, `dearby://cards`, `dearby://x#<코드>`).
enum DeepLink: Equatable {
  case tab(AppTab)
  /// 명함 교환 코드(QR의 주소 조각)
  case exchange(code: String)
  /// 게스트 이관 코드(웹의 "앱에서 이어받기"가 만든 10분짜리 코드)
  case claim(code: String)
  case activity(id: String)
  /// 활동의 오늘 "내 일정"
  case activityTimetable(id: String)
  case program(id: String)
  case organization(id: String)
  case profile(handle: String)
  /// 소속 인증 메일의 1회용 코드
  case affiliationLink(code: String, organizationID: String?)

  /// 운영 웹의 호스트. Debug 빌드(웹 주소가 localhost)도 이 호스트의 링크를 받는다: Associated Domains가 이 호스트에만 걸려 있어
  /// 기기에서 열리는 유니버설 링크는 늘 이 주소다(Debug의 API가 다른 서버면 그 코드나 id는 그 서버에 없을 수 있다)
  static let productionHost = "dearby.wid.io.kr"

  /// 앱이 받는 주소가 아니면 nil(다른 호스트의 https, 모르는 스킴)
  init?(url: URL, webOrigin: URL = AppConfig.current.webOrigin) {
    let segments: [String]
    switch url.scheme?.lowercased() {
    case "dearby":
      // GitHub 인가 콜백(`social-links/github?code=…`)은 인증 브라우저 세션이 직접 받는다. 1회용 code를 담은 주소가 라우터에 남지 않게 버린다
      guard let host = url.host()?.lowercased(), host != "social-links" else { return nil }
      segments = [host] + Self.segments(of: url)
    case "https", "http":
      guard let host = url.host()?.lowercased(),
        host == Self.productionHost || host == webOrigin.host()?.lowercased()
      else { return nil }
      segments = Self.segments(of: url)
    default:
      return nil
    }
    self = Self.route(segments, url: url)
  }

  private static func segments(of url: URL) -> [String] {
    url.path().split(separator: "/").map { String($0).removingPercentEncoding ?? String($0) }
  }

  private static func route(_ segments: [String], url: URL) -> DeepLink {
    let first = segments.first?.lowercased() ?? ""
    let second = segments.count > 1 ? segments[1] : nil
    switch first {
    case "x":
      // 코드의 모양은 공용 코어가 본다. 주소의 조각만 쓰므로 호스트는 위에서 가른 그 주소의 것을 그대로 넘긴다
      let origin = "https://\(productionHost)"
      let scanned = "\(origin)/x#\(url.fragment() ?? "")"
      if let code = exchangeCodeFromUrl(scanned: scanned, webOrigin: origin) {
        return .exchange(code: code)
      }
      return .tab(.qr)
    case "claim":
      // 이관 코드는 교환 코드와 같은 모양(URL에 그대로 쓰는 43자)이라 같은 규칙으로 본다
      let origin = "https://\(productionHost)"
      let scanned = "\(origin)/x#\(url.fragment() ?? "")"
      if let code = exchangeCodeFromUrl(scanned: scanned, webOrigin: origin) {
        return .claim(code: code)
      }
      return .tab(.contacts)
    case "activities":
      if let id = second, isID(id) {
        if segments.count > 2, segments[2].lowercased() == "timetable" {
          return .activityTimetable(id: id.lowercased())
        }
        return .activity(id: id.lowercased())
      }
      return .tab(.home)
    case "programs":
      if let id = second, isID(id) { return .program(id: id.lowercased()) }
      return .tab(.discover)
    case "organizations":
      if let id = second, isID(id) { return .organization(id: id.lowercased()) }
      return .tab(.discover)
    case "users":
      if let handle = second, isHandleFormat(handle: handle.lowercased()) {
        return .profile(handle: handle.lowercased())
      }
      return .tab(.home)
    case "verify-affiliation":
      if let code = EmailLink.code(in: url.absoluteString) {
        // 웹에서 보낸 링크(웹 #253)와 앱이 보낸 링크 모두 `organizationId`를 싣는다
        let organization = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
          .first { $0.name == "organizationId" }?.value
        return .affiliationLink(
          code: code, organizationID: organization.flatMap { isID($0) ? $0.lowercased() : nil })
      }
      return .tab(.profile)
    case "discover": return .tab(.discover)
    case "qr", "cards": return .tab(.qr)
    case "contacts": return .tab(.contacts)
    case "profile", "me": return .tab(.profile)
    default: return .tab(.home)
    }
  }

  /// 서버의 id는 UUID다. 다른 모양은 화면을 열지 않는다
  private static func isID(_ text: String) -> Bool {
    UUID(uuidString: text) != nil
  }
}
