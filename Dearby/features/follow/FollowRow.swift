import SwiftUI

/// 조직 · 시리즈 화면 머리의 팔로우 줄(계약 02 "팔로우" · 서버 follow.md): 왼쪽 `팔로워 n명`, 오른쪽 `팔로우` · `팔로잉` 단추.
/// 누르면 바로 바뀌고 실패하면 되돌린 뒤 토스트로 알린다. 로그아웃 상태면 로그인 시트를 올린다
/// (로그인하면 부르는 화면이 페이지를 다시 받아 내 팔로우 상태를 채운다). 누가 팔로우했는지는 어디에도 보이지 않는다.
/// 페이지를 받기 전(`isLoaded` 아님)에는 그리지 않는다
struct FollowRow: View {
  let store: FollowStore
  @Binding var toast: ToastMessage?
  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin

  var body: some View {
    if let count = store.followerCount {
      // 큰 글씨에서는 단추가 글자 아래로 내려온다
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 12) {
          followerText(count)
          Spacer(minLength: 0)
          button
        }
        VStack(alignment: .leading, spacing: 8) {
          followerText(count)
          button
        }
      }
    }
  }

  private func followerText(_ count: Int) -> some View {
    Text(FollowLabels.followerCount(count))
      .dearbyText(.body)
      .foregroundStyle(Color(.textSecondary))
      .fixedSize(horizontal: false, vertical: true)
      .contentTransition(.numericText())
      .animation(.default, value: count)
  }

  private var button: some View {
    Button(action: tap) {
      HStack(spacing: 4) {
        Image(systemName: store.isFollowing ? "checkmark" : "plus")
          .accessibilityHidden(true)
        Text(store.isFollowing ? "팔로잉" : "팔로우")
      }
    }
    .buttonStyle(.dearby(store.isFollowing ? .outline : .primary, size: .small))
    .accessibilityLabel(store.isFollowing ? "팔로잉" : "팔로우")
    .accessibilityHint(
      store.isFollowing ? "누르면 팔로우를 취소해요" : "새 모집이 시작되면 알림을 받아요")
  }

  private func tap() {
    guard session.userID != nil else {
      openLogin()
      return
    }
    Task {
      let failure = await store.toggle(using: session)
      if let failure { toast = ToastMessage(failure) }
    }
  }
}
