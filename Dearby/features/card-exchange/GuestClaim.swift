import Foundation

/// 웹에서 게스트로 받아 둔 명함을 로그인한 계정으로 옮긴다(서버 card-exchange.md "가입한 뒤 옮기기(이관)"):
/// `POST /v1/guest/claims` `{code}` → `{receivedCardIds}`. 코드는 이 요청의 본문에만 싣는다
nonisolated enum GuestClaim {
  enum Outcome: Equatable, Sendable {
    /// 옮긴(합친 것 포함) 받은 명함의 수
    case moved(Int)
    /// 프로필이 없다(세션과 코드는 그대로 남는다. 프로필을 만든 뒤 다시 부른다)
    case needsProfile
    /// 코드를 쓸 수 없다(모름 · 지남 · 이미 씀)거나 옮기지 못했다
    case failed
    /// 로그아웃됐다
    case signedOut
  }

  static let moving = "받아 둔 명함을 연락처함으로 옮기고 있어요"
  static let failure = "받아 둔 명함을 옮기지 못했어요. 웹의 받은 명함 화면에서 다시 눌러 주세요"

  static func moved(_ count: Int) -> String { "받아 둔 명함 \(count)장을 연락처함으로 옮겼어요" }

  private struct Body: Encodable, Sendable {
    let code: String
  }

  private struct Response: Decodable, Sendable {
    let receivedCardIds: [String]
  }

  static func claim(code: String, using session: SessionStore) async -> Outcome {
    #if DEBUG
      // 가짜 상태: `fail`로 시작하는 코드는 쓸 수 없는 코드, 그 밖은 두 장을 옮긴 것으로 본다
      if DebugFixtures.isOn {
        try? await Task.sleep(for: .seconds(1.5))
        return code.hasPrefix("fail") ? .failed : .moved(code.hasPrefix("none") ? 0 : 2)
      }
    #endif
    do {
      let response: Response = try await session.send(
        APIRequest(method: .post, path: "/v1/guest/claims", body: Body(code: code)))
      return .moved(response.receivedCardIds.count)
    } catch SessionError.signedOut {
      return .signedOut
    } catch let error as APIError where error.code == "PROFILE_NOT_FOUND" {
      return .needsProfile
    } catch {
      return .failed
    }
  }
}

/// 링크로 받은 이관 코드를 로그인 → (프로필이 없으면) 프로필 만들기 → 옮기기 순으로 처리한다. 루트가 하나 가진다.
/// 로그인 시트를 로그인하지 않고 닫으면 코드를 버린다. 프로필 만들기를 "나중에"로 닫으면 실패로 알리고 버린다(웹에서 다시 누르면 된다)
@MainActor
final class GuestClaimCoordinator {
  private let router: AppRouter
  private let session: SessionStore
  private let profile: MyProfileStore
  /// 이 코드로 프로필 만들기를 이미 열었다(다시 열지 않는다)
  private var askedProfileFor: UUID?
  private var isClaiming = false

  init(router: AppRouter, session: SessionStore, profile: MyProfileStore) {
    self.router = router
    self.session = session
    self.profile = profile
  }

  /// 새 코드를 받았다. 로그인했으면 바로, 아니면 로그인 시트를 거쳐 이어 한다
  func start(openLogin: LoginAction) {
    guard router.incomingClaim != nil else { return }
    openLogin { [weak self] in
      Task { await self?.claim() }
    }
  }

  private func claim() async {
    guard let incoming = router.incomingClaim, !isClaiming else { return }
    if profile.status == .unknown || profile.status == .loading { await profile.load() }
    if profile.status == .missing {
      guard askedProfileFor != incoming.id else {
        finish(GuestClaim.failure)
        return
      }
      askedProfileFor = incoming.id
      // 만들기 시트가 닫히면(만들었든 아니든) 이어서 다시 본다
      router.afterLogin = { [weak self] in
        Task { await self?.claim() }
      }
      router.isCreateProfileSheetPresented = true
      return
    }
    guard profile.status.isLoaded else {
      finish(GuestClaim.failure)
      return
    }
    isClaiming = true
    defer { isClaiming = false }
    router.presentedDetail = nil
    router.presentedProfile = nil
    router.selectedTab = .contacts
    router.claimNotice = ClaimNotice(text: GuestClaim.moving, isFinished: false)
    switch await GuestClaim.claim(code: incoming.code, using: session) {
    case .moved(let count): finish(count > 0 ? GuestClaim.moved(count) : nil)
    case .needsProfile:
      // 프로필을 그 사이 지웠다: 다시 묻고 한 번만 더 해 본다
      await profile.load()
      if askedProfileFor == incoming.id {
        finish(GuestClaim.failure)
      } else {
        isClaiming = false
        await claim()
      }
    case .failed: finish(GuestClaim.failure)
    case .signedOut: router.incomingClaim = nil
    }
  }

  private func finish(_ text: String?) {
    router.incomingClaim = nil
    router.claimNotice = ClaimNotice(text: text, isFinished: true)
  }
}
