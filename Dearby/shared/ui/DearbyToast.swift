import SwiftUI

/// 화면 아래에 잠깐 떴다 사라지는 알림. iOS는 값을 복사해도 시스템 확인 표시가 없어서 "복사했어요"를 이것으로 알린다.
/// 같은 글을 연달아 보여도 새 알림으로 본다(`id`가 다르다)
struct ToastMessage: Equatable {
  /// 글 옆의 행동 단추(`되돌리기`). 누르면 `perform`을 하고 토스트를 닫는다
  struct Action {
    let label: String
    let perform: @MainActor () -> Void
  }

  let id = UUID()
  let text: String
  /// 행동 단추가 있으면 누를 시간이 있도록 5초 동안 떠 있다
  var action: Action?
  /// 실패 안내: 읽을 시간이 있도록 6초 동안 떠 있고(성공은 2초) 눌러서 바로 닫을 수 있다(2026-11-18 점검, WCAG 2.2.1)
  let isFailure: Bool

  init(_ text: String, isFailure: Bool = false, action: Action? = nil) {
    self.text = text
    self.isFailure = isFailure
    self.action = action
  }

  /// 알림마다 `id`가 다르므로 같은 알림인지는 `id`로 가른다(행동은 클로저라 값을 견주지 못한다)
  static func == (lhs: ToastMessage, rhs: ToastMessage) -> Bool { lhs.id == rhs.id }

  /// 실패 안내(`ToastMessage.failure("저장하지 못했어요")`). 서버 · 네트워크 오류 문구는 모두 이것으로 만든다
  static func failure(_ text: String) -> ToastMessage {
    ToastMessage(text, isFailure: true)
  }
}

extension View {
  /// `message`에 값을 넣으면 `duration`(기본 2초, 실패 안내는 6초, 행동 단추가 있으면 5초) 동안 아래에 보이고 스스로 비운다. 화면 읽기에는 글을 바로 읽어 준다.
  /// 실패 안내는 눌러서 닫을 수 있다(누르는 자리 44pt). 나타나고 사라질 때는 0.2초 페이드다
  func dearbyToast(_ message: Binding<ToastMessage?>, duration: Duration = .seconds(2)) -> some View
  {
    modifier(ToastModifier(message: message, duration: duration))
  }
}

private struct ToastModifier: ViewModifier {
  @Binding var message: ToastMessage?
  let duration: Duration

  /// 실패 안내는 성공보다 오래(6초), 행동 단추가 있는 알림은 5초 떠 있다
  private static let failureDuration = Duration.seconds(6)
  private static let actionDuration = Duration.seconds(5)

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .bottom) {
        if let message {
          // 웹 토스트와 같다: 라이트는 검정 85% 캡슐, 다크는 화면 바탕색 캡슐에 흰색 15% 1pt 선(색 asset이 모드를 나눈다)
          let capsule = Text(message.text)
            .dearbyText(.controlLabel)
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(Color(.toastBackground), in: .capsule)
            .overlay { Capsule().strokeBorder(Color(.toastBorder), lineWidth: 1) }
          Group {
            if let action = message.action {
              // 행동 단추가 있는 알림: 글 옆의 단추를 누르는 자리 44pt로 둔다. 화면 읽기가 단추에 닿도록 가리지 않는다
              HStack(spacing: 4) {
                Text(message.text)
                  .dearbyText(.controlLabel)
                  .foregroundStyle(.white)
                  .padding(.leading, 18)
                  .padding(.vertical, 11)
                Button {
                  action.perform()
                  self.message = nil
                } label: {
                  Text(action.label)
                    .dearbyText(.controlLabel)
                    .underline()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
              }
              .background(Color(.toastBackground), in: .capsule)
              .overlay { Capsule().strokeBorder(Color(.toastBorder), lineWidth: 1) }
              .padding(.horizontal, DearbyMetrics.screenHorizontal)
            } else if message.isFailure {
              // 실패 안내는 읽는 동안 가리고 있지 않게 눌러서 닫는다. 보이는 캡슐은 그대로 두고 누르는 자리만 44pt로 넓힌다
              Button {
                self.message = nil
              } label: {
                capsule.frame(minHeight: 44).contentShape(.rect)
              }
              .buttonStyle(.plain)
            } else {
              capsule.allowsHitTesting(false)
            }
          }
          .padding(.bottom, 16)
          .transition(.opacity)
          .accessibilityHidden(message.action == nil)
        }
      }
      // 목록 같은 본문의 배치 변화까지 움직이지 않게 토스트만 애니메이션한다
      .transaction(value: message) { $0.animation = .easeInOut(duration: 0.2) }
      .onChange(of: message) { _, message in
        if let message { AccessibilityNotification.Announcement(message.text).post() }
      }
      .task(id: message) {
        guard message != nil else { return }
        let shown =
          message?.isFailure == true
          ? max(duration, Self.failureDuration)
          : message?.action != nil ? max(duration, Self.actionDuration) : duration
        try? await Task.sleep(for: shown)
        if !Task.isCancelled { message = nil }
      }
  }
}
