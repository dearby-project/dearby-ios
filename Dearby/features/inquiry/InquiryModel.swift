import Observation
import SwiftUI

/// `InquirySheet`의 입력 · 보내기 흐름. 미리 채울 이메일은 프로필에서 오므로 판정마다 `prefill`로 받는다.
/// 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class InquiryModel {
  private static let emailLimit = 254
  private static let contentLimit = 2000
  private static let failure = "문의를 보내지 못했어요. 다시 시도해 주세요"

  /// nil이면 이메일 칸을 아직 건드리지 않아 미리 채운 값을 보인다
  private var typedEmail: String?
  var content = ""
  private(set) var isSending = false
  private(set) var errorMessage: String?

  func shownEmail(prefill: String) -> String { typedEmail ?? prefill }

  func setEmail(_ value: String) {
    typedEmail = String(value.prefix(Self.emailLimit))
    errorMessage = nil
  }

  func fixContent() {
    var fixed = content
    while fixed.unicodeScalars.count > Self.contentLimit { fixed.removeLast() }
    if fixed != content { content = fixed }
    errorMessage = nil
  }

  private func email(prefill: String) -> String {
    shownEmail(prefill: prefill).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var trimmedContent: String {
    content.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// 미리 채운 이메일만 있는 것은 입력으로 치지 않는다
  func hasInput(prefill: String) -> Bool {
    !trimmedContent.isEmpty
      || email(prefill: prefill) != prefill.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func canSend(prefill: String) -> Bool {
    !email(prefill: prefill).isEmpty && !trimmedContent.isEmpty && !isSending
  }

  func send(
    prefill: String, using session: SessionStore, dismiss: () -> Void, onSent: () -> Void
  ) async {
    let address = email(prefill: prefill)
    guard address.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@]+/) != nil else {
      errorMessage = "답장 받을 이메일 주소를 확인해 주세요"
      return
    }
    isSending = true
    errorMessage = nil
    defer { isSending = false }
    do {
      try await session.send(
        APIRequest(
          method: .post, path: "/v1/inquiries",
          body: Payload(email: address, content: trimmedContent)))
      dismiss()
      onSent()
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (429, _): errorMessage = "지금은 문의를 받지 못해요. 잠시 뒤 다시 시도해 주세요"
      case (400, _): errorMessage = error.detail ?? Self.failure
      default: errorMessage = Self.failure
      }
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      errorMessage = Self.failure
    }
  }

  private nonisolated struct Payload: Encodable, Sendable {
    let email: String
    let content: String
  }
}
