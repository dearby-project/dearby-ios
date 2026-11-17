import Foundation
import Observation

/// 열려는 프로필 하나(`sheet(item:)`이 같은 핸들을 같은 시트로 보도록 핸들이 곧 `id`다)
struct ProfileTarget: Identifiable, Equatable {
  let handle: String

  var id: String { handle }
}

/// 링크로 연 상세 화면 하나(활동 · 프로그램 · 조직). 루트가 시트로 띄운다
enum LinkedDetail: Identifiable, Equatable {
  case activity(String)
  /// 활동의 오늘 "내 일정"(잠금 화면의 진행 중 표시를 눌렀을 때)
  case timetable(String)
  /// 활동 상세와 그 위의 과제 시트(과제 알림)
  case assignment(activityID: String, assignmentID: String)
  case program(String)
  case organization(String)

  var id: String {
    switch self {
    case .activity(let id): "activity-\(id)"
    case .timetable(let id): "timetable-\(id)"
    case .assignment(let id, let assignmentID): "assignment-\(id)-\(assignmentID)"
    case .program(let id): "program-\(id)"
    case .organization(let id): "organization-\(id)"
    }
  }
}

/// 앱 전체의 이동 상태: 고른 탭, 루트에 하나씩 있는 시트, 링크로 받은 것
@Observable
final class AppRouter {
  #if DEBUG
    var selectedTab: AppTab =
      switch DebugFixtures.value("TAB") {
      case "qr", "cards": .qr
      case "contacts": .contacts
      case "profile": .profile
      case "discover": .discover
      default: .home
      }
  #else
    var selectedTab: AppTab = .home
  #endif

  /// 로그인 시트. 아래 화면은 환경 값 `openLogin`으로 연다
  var isLoginSheetPresented = false
  /// 로그아웃 상태에서 로그인이 필요한 일(탭 · 담기 등)을 눌러 로그인 시트를 올렸을 때, 로그인한 채 시트가 닫히면 이어 할 동작
  @ObservationIgnored var afterLogin: (@MainActor @Sendable () -> Void)?
  /// 프로필 만들기 시트. 아래 화면은 환경 값 `openCreateProfile`로 연다
  var isCreateProfileSheetPresented = false

  /// 다른 사람 프로필 시트(교환 전). 아래 화면은 `openProfile(handle:)`로 연다
  var presentedProfile: ProfileTarget?
  /// 소속 인증 메일의 링크로 앱이 열렸는데 소속 추가 시트가 없으면 루트가 그 시트를 연다
  var presentsAffiliationAdd = false
  /// 설정 › 소속을 시트로 연다(동아리 등록 요청 결과 알림)
  var presentsAffiliations = false
  /// 지난 활동 추가를 시트로 연다(지난 활동 등록 요청 반려 알림)
  var presentsPastActivityAdd = false

  /// QR 교환을 열 때마다 올린다. QR 탭이 이 값이 바뀐 것을 보고 탭의 첫 화면 · 내 QR로 돌아간다
  var qrExchangeRequest = 0
  /// 연락처 탭에서 열 받은 명함(QR 탭에서 받았거나 "받은 명함 보기"를 눌렀다). 연락처 탭이 읽고 비운다
  var receivedRequest: ReceivedCardRequest?

  /// 링크로 연 상세 화면(시트)
  var presentedDetail: LinkedDetail?
  /// 링크(`/x#<코드>`)로 받은 명함 교환 코드. QR 탭이 받아 바로 받고 비운다.
  /// 로그아웃 상태면 로그인한 뒤, 프로필이 없으면 프로필을 만든 뒤에 QR 탭이 읽는다
  var incomingExchange: IncomingExchange?
  /// 링크(`/claim#<코드>`)로 받은 게스트 이관 코드. 메모리에만 둔다(로그 · 주소 · 저장소에 남기지 않는다).
  /// 루트가 로그인과 프로필 만들기를 거친 뒤 `POST /v1/guest/claims`로 옮기고 비운다
  var incomingClaim: IncomingClaim?
  /// 옮기기의 진행과 결과. 연락처 탭이 토스트로 보이고 받은 명함 목록을 새로 읽는다
  var claimNotice: ClaimNotice?

  /// 방금 연 주소(같은 주소가 `onOpenURL`과 장면 대리자 두 길로 함께 오면 한 번만 연다)
  @ObservationIgnored private var lastOpened: (url: URL, at: Date)?

  /// 그 핸들의 프로필(교환 전, 공개 항목만)을 시트로 연다. 핸들은 `@` 없이, 대소문자는 가리지 않는다.
  /// 로그인 시트나 프로필 만들기 시트가 떠 있는 동안에는 겹쳐 뜨지 않으니 부르는 쪽이 피한다.
  /// 참여자 목록처럼 한 탭 안에서 들어가는 화면은 `PublicProfileView(handle:)`를 `NavigationStack`에 push한다
  func openProfile(handle: String) {
    presentedProfile = ProfileTarget(handle: handle.lowercased())
  }

  /// 받은 주소(유니버설 링크 · `dearby://`)를 연다. 앱이 받는 주소가 아니면 아무것도 하지 않는다
  func open(_ url: URL) {
    if let lastOpened, lastOpened.url == url, lastOpened.at.timeIntervalSinceNow > -1 { return }
    lastOpened = (url, .now)
    guard let link = DeepLink(url: url) else { return }
    // 떠 있던 링크 시트는 닫고 새 것을 연다
    presentedDetail = nil
    presentedProfile = nil
    switch link {
    case .tab(let tab): selectedTab = tab
    case .exchange(let code):
      incomingExchange = IncomingExchange(code: code)
      selectedTab = .qr
    case .claim(let code): incomingClaim = IncomingClaim(code: code)
    case .activity(let id): presentedDetail = .activity(id)
    case .activityTimetable(let id): presentedDetail = .timetable(id)
    case .program(let id): presentedDetail = .program(id)
    case .organization(let id): presentedDetail = .organization(id)
    case .profile(let handle): openProfile(handle: handle)
    case .affiliationLink(let code, let organizationID):
      // 소속 추가 시트가 떠 있으면 그 시트가 받아 잇고, 아니면 루트가 시트를 연다
      AffiliationLinkInbox.shared.organizationID = organizationID
      AffiliationLinkInbox.shared.code = code
      selectedTab = .profile
      if !AffiliationLinkInbox.shared.isSheetOpen { presentsAffiliationAdd = true }
    }
  }

  /// 받은 명함 상세를 연락처 탭에서 연다. `card`는 방금 받은 명함이다(상세가 받는 동안 먼저 보이고 받았다고 알린다)
  func openReceived(id: String, card: ReceivedCard? = nil) {
    receivedRequest = ReceivedCardRequest(cardID: id, exchanged: card)
    selectedTab = .contacts
  }
}

/// 연락처 탭에서 열 받은 명함 하나(같은 명함을 다시 열어도 새 것으로 본다)
struct ReceivedCardRequest: Identifiable, Equatable {
  let id = UUID()
  let cardID: String
  let exchanged: ReceivedCard?
}

/// 링크로 받은 게스트 이관 코드 하나(같은 코드를 다시 받아도 새 것으로 본다)
struct IncomingClaim: Identifiable, Equatable {
  let id = UUID()
  let code: String
}

/// 받아 둔 명함 옮기기의 진행과 결과(연락처 탭이 읽는다)
struct ClaimNotice: Identifiable, Equatable {
  let id = UUID()
  /// 토스트 글. nil이면 토스트 없이 목록만 새로 읽는다(옮길 것이 0장)
  let text: String?
  /// 끝났다: 받은 명함 목록을 새로 읽는다
  let isFinished: Bool
}
