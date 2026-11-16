import SwiftUI

/// ⋯ 메뉴 안의 `차단하기` · `차단 풀기` 한 줄(공개 프로필 · 받은 명함 상세 · 참가자 목록 줄이 함께 쓴다).
/// 차단은 확인을 거치므로 고른 사람만 넘기고(`onBlock`), 풀기는 되돌리기 쉬워 바로 푼다(`onUnblock`)
struct BlockMenuButton: View {
  let target: BlockTarget
  let isBlocked: Bool
  let onBlock: (BlockTarget) -> Void
  let onUnblock: (BlockTarget) -> Void

  var body: some View {
    if isBlocked {
      Button("차단 풀기", systemImage: "person.crop.circle.badge.checkmark") { onUnblock(target) }
    } else {
      Button("차단하기", systemImage: "nosign", role: .destructive) { onBlock(target) }
    }
  }
}

extension View {
  /// 차단하기 확인 알림창(무엇이 바뀌는지 알리고 파괴적 역할로 묻는다)과 요청 · 결과 토스트를 단다. `target`을 넣으면 묻는다.
  /// 차단하면 `onBlocked`를 부른다(참가자 목록은 그 줄을 뺀다)
  func blockConfirmation(
    _ target: Binding<BlockTarget?>, toast: Binding<ToastMessage?>,
    onBlocked: @escaping (BlockTarget) -> Void = { _ in }
  ) -> some View {
    modifier(BlockConfirmation(target: target, toast: toast, onBlocked: onBlocked))
  }
}

private struct BlockConfirmation: ViewModifier {
  @Binding var target: BlockTarget?
  @Binding var toast: ToastMessage?
  let onBlocked: (BlockTarget) -> Void

  @Environment(SessionStore.self) private var session
  @Environment(BlocksStore.self) private var blocks

  func body(content: Content) -> some View {
    content
      // 확인 대화상자는 iOS 26에서 붙인 뷰(목록 전체)의 가운데를 가리키는 말풍선이 되어, 세 화면 모두 가운데 알림창으로 묻는다
      .alert(
        target.map { BlockText.confirmTitle(name: $0.name) } ?? "",
        isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }),
        presenting: target
      ) { target in
        Button("취소", role: .cancel) {}
        Button("차단하기", role: .destructive) {
          Task {
            if let message = await blocks.block(target, using: session) {
              toast = ToastMessage(message)
            } else {
              toast = ToastMessage("\(target.name)님을 차단했어요")
              onBlocked(target)
            }
          }
        }
      } message: { _ in
        Text(BlockText.confirmMessage)
      }
      .task { await blocks.loadIfNeeded(using: session) }
  }
}

extension BlocksStore {
  /// 메뉴의 `차단 풀기`: 바로 풀고 토스트로 알린다
  func unblock(_ target: BlockTarget, using session: SessionStore, toast: Binding<ToastMessage?>) {
    Task {
      if let message = await unblock(target.handle, using: session) {
        toast.wrappedValue = ToastMessage(message)
      } else {
        toast.wrappedValue = ToastMessage("\(target.name)님의 차단을 풀었어요")
      }
    }
  }
}
