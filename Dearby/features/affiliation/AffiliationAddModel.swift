import Foundation
import Observation

/// 소속 추가의 단계(계약 02 "소속": 인증을 거쳐야 생긴다, 서버 affiliation.md "소속(기관 이메일 인증)"):
/// 조직 고르기 → 기관 이메일 → 메일을 보냄(링크를 이 기기에서 열거나 붙여 넣기) → 인증 중 → 끝.
/// 보낸 주소와 조직은 이 기기에 1시간 남겨(웹의 "보낸 주소 보관"과 같다) 시트를 닫았다 열어도, 메일의 링크로 앱이 열려도 이어 간다.
/// 다른 계정이 보낸 것은 쓰지 않는다
@Observable
final class AffiliationAddModel {
  enum Step: Equatable {
    case organization
    case email
    case sent
    case done
  }

  /// 이 기기에 남기는 보낸 상태
  struct Pending: Codable, Equatable {
    let userID: String
    let organizationID: String
    let organizationName: String
    let email: String
    let sentAt: Date
  }

  private(set) var step: Step = .organization
  private(set) var organizationID: String?
  private(set) var organizationName = ""
  var email = ""
  /// 붙여 넣은 링크
  var linkText = ""
  private(set) var failure: String?
  private(set) var isBusy = false
  private(set) var sentAt: Date?
  private(set) var verified: Affiliation?
  /// 메일의 링크로 받았지만 이 기기에 보낸 주소가 없을 때(웹에서 보낸 링크) 주소를 받아 쓸 코드
  private(set) var linkCode: String?
  private let userID: String

  static let storageKey = "dearby-affiliation-pending"
  static let pendingLifetime: TimeInterval = 3600
  static let resendDelay: TimeInterval = 60

  init(userID: String, now: Date = .now) {
    self.userID = userID
    if let pending = Self.pending(), pending.userID == userID,
      now.timeIntervalSince(pending.sentAt) < Self.pendingLifetime
    {
      organizationID = pending.organizationID
      organizationName = pending.organizationName
      email = pending.email
      sentAt = pending.sentAt
      step = .sent
    }
  }

  /// 기관 주소 모양(앞뒤 공백을 지운 `이름@도메인.점`)
  var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }

  var isEmailValid: Bool {
    let parts = trimmedEmail.split(separator: "@", omittingEmptySubsequences: false)
    return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".")
      && !parts[1].hasPrefix(".") && !parts[1].hasSuffix(".") && !trimmedEmail.contains(" ")
  }

  /// 다시 보내기까지 남은 초(0이면 보낼 수 있다)
  func resendWait(now: Date = .now) -> Int {
    guard let sentAt else { return 0 }
    return max(0, Int(ceil(Self.resendDelay - now.timeIntervalSince(sentAt))))
  }

  func pick(id: String, name: String) {
    organizationID = id
    organizationName = name
    failure = nil
    step = .email
  }

  /// 조직부터 다시 고른다
  func restart() {
    Self.clear()
    linkCode = nil
    organizationID = nil
    organizationName = ""
    linkText = ""
    sentAt = nil
    failure = nil
    step = .organization
  }

  /// 주소를 바꾼다(보낸 상태를 버리고 입력으로)
  func editEmail() {
    Self.clear()
    sentAt = nil
    linkText = ""
    failure = nil
    step = .email
  }

  /// 기관 주소로 링크를 보낸다
  func send() async {
    guard let organizationID, isEmailValid, !isBusy else { return }
    guard EmailLink.isAvailable else {
      failure = EmailLink.unavailable.message
      return
    }
    isBusy = true
    defer { isBusy = false }
    failure = nil
    do {
      try await EmailLink.send(to: trimmedEmail, organizationID: organizationID)
    } catch {
      failure = error.message
      return
    }
    let now = Date.now
    sentAt = now
    Self.save(
      Pending(
        userID: userID, organizationID: organizationID, organizationName: organizationName,
        email: trimmedEmail, sentAt: now))
    step = .sent
  }

  /// 메일의 링크로 앱이 열렸다. 링크에 조직이 있으면 그 조직으로 잇는다. 이 기기에 보낸 상태가 없으면(웹에서 보낸 링크)
  /// 링크를 받은 주소를 물어 그 주소로 마무리한다(Firebase는 링크를 받은 주소가 있어야 로그인한다)
  func receive(code: String, organizationID: String?, organizationName: String?) {
    if let organizationID {
      if organizationID != self.organizationID { self.organizationName = organizationName ?? "" }
      self.organizationID = organizationID
    }
    if let organizationName, !organizationName.isEmpty { self.organizationName = organizationName }
    guard step != .sent else {
      linkCode = code
      return
    }
    linkCode = code
    failure = nil
    // 링크에 조직이 없고 기억한 조직도 없으면 조직부터 고른다
    step = self.organizationID == nil ? .organization : .email
  }

  /// 웹에서 보낸 링크: 받은 주소로 마무리한다
  func completeWithReceivedLink(store: AffiliationStore, session: SessionStore) async {
    guard let linkCode, isEmailValid else { return }
    step = .sent
    await complete(code: linkCode, store: store, session: session)
    if step != .done { step = .email }
  }

  /// 붙여 넣은 링크로 마무리한다
  func completeWithPastedLink(store: AffiliationStore, session: SessionStore) async {
    guard let code = EmailLink.code(in: linkText) else {
      failure = "메일에 온 링크 전체를 붙여 넣어 주세요"
      return
    }
    await complete(code: code, store: store, session: session)
  }

  /// 링크의 코드로 Firebase에 로그인해 받은 토큰을 서버에 보낸다. 끝난 일(성공 · 다시 받아야 하는 오류)이면 Firebase 사용자를 지운다
  func complete(code: String, store: AffiliationStore, session: SessionStore) async {
    guard let organizationID, step == .sent, !isBusy else { return }
    isBusy = true
    defer { isBusy = false }
    failure = nil
    let idToken: String
    do {
      idToken = try await EmailLink.signIn(email: trimmedEmail, code: code)
    } catch {
      failure = error.message
      return
    }
    do {
      verified = try await store.verify(
        organizationID: organizationID, idToken: idToken, using: session)
      await EmailLink.deleteUser(idToken: idToken)
      Self.clear()
      step = .done
    } catch {
      // 조직 · 도메인이 맞지 않는 것처럼 다시 해야 하는 오류면 쓰인 링크와 Firebase 사용자를 정리한다
      if error.needsNewLink { await EmailLink.deleteUser(idToken: idToken) }
      failure = error.message
    }
  }

  // MARK: 보관

  static func pending() -> Pending? {
    guard let data = UserDefaults.standard.data(forKey: storageKey) else { return nil }
    return try? JSONDecoder().decode(Pending.self, from: data)
  }

  private static func save(_ pending: Pending) {
    if let data = try? JSONEncoder().encode(pending) {
      UserDefaults.standard.set(data, forKey: storageKey)
    }
  }

  #if DEBUG
    /// 가짜 상태: 메일을 보낸 뒤의 모습을 바로 보려고 보낸 상태를 남긴다
    static func seedForPreview(userID: String, organization: OrganizationSummary) {
      save(
        Pending(
          userID: userID, organizationID: organization.id, organizationName: organization.name,
          email: "doyun@testuniv.ac.kr", sentAt: .now))
    }
  #endif

  static func clear() {
    UserDefaults.standard.removeObject(forKey: storageKey)
  }
}

/// 메일의 링크로 앱이 열렸을 때 받은 1회용 코드(유니버설 링크 `/verify-affiliation?…oobCode=…`). 소속 추가 시트가 보이면 바로 쓰고,
/// 아니면 시트를 열 때 쓴다. 코드는 메모리에만 둔다
@Observable
final class AffiliationLinkInbox {
  static let shared = AffiliationLinkInbox()

  var code: String?
  /// 링크가 실어 온 조직(`?organizationId=`). 없으면 이 기기가 기억한 조직으로 잇는다
  var organizationID: String?
  /// 소속 추가 시트가 떠 있는지(떠 있으면 그 시트가 코드를 받는다)
  var isSheetOpen = false

  /// 보낸 상태가 이 기기에 남아 있는지(라우터가 설정 › 소속으로 안내할지 고른다)
  var hasPending: Bool { AffiliationAddModel.pending() != nil }
}
