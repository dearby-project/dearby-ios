import Observation
import SwiftUI

/// 읽은 코드 하나(받는 요청이 가는 동안 카메라를 멈춘다)
struct ScannedCode: Identifiable, Equatable {
  let id = UUID()
  let code: String
}

/// 찍기의 상태와 받기 흐름(서버 card-exchange.md "찍기"): QR에서 코드를 읽으면 고르거나 확인하는 단계 없이 바로
/// `POST /v1/card-exchanges` `{code}`를 보내 QR을 띄운 사람의 명함을 받는다. 내 명함은 건네지지 않는다
/// (받은 명함의 페이지에서 "나도 명함 주기"로 건넨다). 기기 카메라로 찍어 앱이 열렸을 때(유니버설 링크)도 같은 길이다.
/// * 못 쓰는 코드(400)는 까닭을 가르지 않는다. 틀린 코드를 여러 번 넣으면 서버가 10분 동안 막으므로 실패한 코드는 다시 보내지 않는다
/// * 횟수 제한(429)에 걸리면 서버가 알려 준 시간(없으면 1분) 동안 읽지 않는다
@Observable
final class ScanModel {
  /// 읽어서 받는 중인 코드
  private(set) var pending: ScannedCode?
  private(set) var isReceiving = false
  /// 찍기 화면의 카메라 아래에 남는 실패 문구(다음에 읽으면 지운다)
  private(set) var errorMessage: String?
  var toast: ToastMessage?
  @ObservationIgnored private var lastRejected: (text: String, at: Date)?
  /// 이미 실패한 코드. 같은 QR이 화면에 계속 있어도 다시 보내지 않는다
  @ObservationIgnored private var failedCodes: Set<String> = []
  @ObservationIgnored private var blockedUntil: Date?
  /// 찍기의 카메라. 화면 행이 다시 만들어져도 세션이 하나로 남도록 모델이 든다
  let camera = QRCamera()

  /// 미리보기 · 가짜 데이터용
  init(errorMessage: String? = nil) {
    self.errorMessage = errorMessage
    camera.onScan = { [weak self] in self?.scanned($0) }
  }

  /// 카메라가 읽은 글. Dearby의 명함 QR이면 받기를 시작하고, 아니면 같은 글은 3초에 한 번만 알린다
  func scanned(_ text: String) {
    guard pending == nil else { return }
    if let blockedUntil, blockedUntil > .now { return }
    if let code = CardExchangeLink.code(from: text) {
      guard !failedCodes.contains(code) else { return }
      UINotificationFeedbackGenerator().notificationOccurred(.success)
      receive(code: code)
    } else {
      if let lastRejected, lastRejected.text == text, lastRejected.at.timeIntervalSinceNow > -3 {
        return
      }
      lastRejected = (text, .now)
      toast = ToastMessage("Dearby의 명함 QR이 아니에요")
    }
  }

  /// 받을 코드를 맡는다(카메라가 읽었거나 링크로 받았다). 부르는 화면이 `receive(using:)`로 이어 받는다
  func receive(code: String) {
    errorMessage = nil
    pending = ScannedCode(code: code)
  }

  /// 맡은 코드로 명함을 받는다. 성공하면 방금 받은 명함을 돌려주고, 실패하면 문구를 남긴다(토스트와 카메라 아래)
  func receive(using session: SessionStore) async -> ReceivedCard? {
    guard let pending, !isReceiving else { return nil }
    isReceiving = true
    defer {
      isReceiving = false
      self.pending = nil
    }
    do {
      return try await session.send(
        APIRequest(
          method: .post, path: "/v1/card-exchanges", body: CardExchangeBody(code: pending.code)))
    } catch is CancellationError {
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch {
      let api = error as? APIError
      if api?.status == 429 {
        blockedUntil = .now.addingTimeInterval(60)
      } else if api?.status == 400 || api?.code == "USER_BLOCKED" {
        // 못 쓰는 코드, 내가 차단한 사람의 코드(서버 block.md: 코드는 쓰이지 않은 채 남는다)는 같은 QR이 보여도 다시 보내지 않는다
        failedCodes.insert(pending.code)
      }
      let message = CardExchangeFailure.message(for: error)
      errorMessage = message
      toast = ToastMessage(message)
      return nil
    }
  }

  func reset() {
    pending = nil
    errorMessage = nil
    failedCodes = []
    blockedUntil = nil
  }
}
