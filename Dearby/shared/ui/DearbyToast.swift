import SwiftUI

/// 화면 아래에 잠깐 떴다 사라지는 알림. iOS는 값을 복사해도 시스템 확인 표시가 없어서 "복사했어요"를 이것으로 알린다.
/// 같은 글을 연달아 보여도 새 알림으로 본다(`id`가 다르다)
struct ToastMessage: Equatable {
  let id = UUID()
  let text: String

  init(_ text: String) {
    self.text = text
  }
}

extension View {
  /// `message`에 값을 넣으면 `duration`(기본 2초) 동안 아래에 보이고 스스로 비운다. 화면 읽기에는 글을 바로 읽어 준다.
  /// 나타나고 사라질 때는 0.2초 페이드다
  func dearbyToast(_ message: Binding<ToastMessage?>, duration: Duration = .seconds(2)) -> some View
  {
    modifier(ToastModifier(message: message, duration: duration))
  }
}

private struct ToastModifier: ViewModifier {
  @Binding var message: ToastMessage?
  let duration: Duration

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .bottom) {
        if let message {
          // 웹 토스트와 같다: 라이트는 검정 85% 캡슐, 다크는 화면 바탕색 캡슐에 흰색 15% 1pt 선(색 asset이 모드를 나눈다)
          Text(message.text)
            .dearbyText(.controlLabel)
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(Color(.toastBackground), in: .capsule)
            .overlay { Capsule().strokeBorder(Color(.toastBorder), lineWidth: 1) }
            .padding(.bottom, 16)
            .transition(.opacity)
            .accessibilityHidden(true)
        }
      }
      // 목록 같은 본문의 배치 변화까지 움직이지 않게 토스트만 애니메이션한다
      .transaction(value: message) { $0.animation = .easeInOut(duration: 0.2) }
      .onChange(of: message) { _, message in
        if let message { AccessibilityNotification.Announcement(message.text).post() }
      }
      .task(id: message) {
        guard message != nil else { return }
        try? await Task.sleep(for: duration)
        if !Task.isCancelled { message = nil }
      }
  }
}
