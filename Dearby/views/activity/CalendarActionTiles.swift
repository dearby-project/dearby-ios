import QuickLook
import SwiftUI

/// 활동 상세 행동 줄의 "캘린더 구독" 칸(계약 02 "캘린더로 내보내기", 웹 · Android와 같은 문구). 누르면 캘린더 구독 화면으로 가고,
/// 로그인하지 않았으면 로그인 시트를 거친 뒤 그리로 간다. 화면 이동은 부르는 쪽이 `action`에서 한다
struct CalendarSubscribeTile: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      DearbyActionTile(title: "캘린더 구독", systemImage: "calendar.badge.plus")
    }
    .buttonStyle(.borderless)
    .accessibilityLabel("캘린더 구독")
    .accessibilityHint("캘린더 앱이 내 일정을 가져가는 구독 주소를 열어요")
  }
}

/// 활동 상세 행동 줄의 "파일로 받기" 칸(계약 02 "캘린더로 내보내기"의 "파일로 받기"). 캘린더 구독 칸 뒤에 놓인다.
/// 누르면 캘린더 파일(ics)을 받아 미리 보기로 연다: 시스템 미리 보기가 일정 목록과 `캘린더에 추가`를, 오른쪽 위 공유 단추가 공유 시트를 준다.
/// 승인이 필요한 활동은 참가가 확정되기 전에는 받지 않고 `참가가 확정되면 받을 수 있어요`를 토스트로 알린다(웹이 409 `NOT_CONFIRMED`를 토스트로 알리는 것과 같다.
/// 서버도 막는다). 받는 동안은 `받는 중…`이고 다시 누를 수 없다
struct CalendarFileTile: View {
  @Environment(SessionStore.self) private var session
  let activityID: String
  let activityName: String
  /// 토큰 없이 받을 때 넘길 고른 트랙
  let trackIDs: [String]
  /// 확정 전이라 받을 수 없다
  let locked: Bool
  /// 받지 못했을 때(화면이 토스트로 알린다)
  var onFailure: (String) -> Void = { _ in }
  @State private var isLoading = false
  @State private var file: URL?

  var body: some View {
    Button {
      guard !isLoading else { return }
      if locked {
        onFailure(CalendarFile.notConfirmedMessage)
      } else {
        Task { await download() }
      }
    } label: {
      DearbyActionTile(
        title: isLoading ? "받는 중…" : "파일로 받기", systemImage: "square.and.arrow.down")
    }
    .buttonStyle(.borderless)
    .accessibilityLabel("파일로 받기")
    .accessibilityHint(
      locked ? CalendarFile.notConfirmedMessage : "일정을 캘린더 파일로 받아 캘린더에 넣거나 공유해요"
    )
    .quickLookPreview($file)
    #if DEBUG
      // `DEARBY_FIXTURE_FILE=open`: 누르지 않고 받은 파일의 미리 보기를 연다
      .task {
        if DebugFixtures.value("FILE") == "open", !locked { await download() }
      }
    #endif
  }

  private func download() async {
    isLoading = true
    defer { isLoading = false }
    do {
      file = try await CalendarFile.download(
        activityID: activityID, name: activityName, trackIDs: trackIDs, using: session)
    } catch {
      onFailure(error.message)
    }
  }
}
