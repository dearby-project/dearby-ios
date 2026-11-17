import QuickLook
import SwiftUI

/// 일정 카드의 `파일로 받기` 줄(계약 02 "캘린더로 내보내기"의 "파일로 받기"). 캘린더 구독 줄과 같은 자리 · 같은 계층에 놓인다.
/// 누르면 캘린더 파일(ics)을 받아 미리 보기로 연다: 시스템 미리 보기가 일정 목록과 `캘린더에 추가`를, 오른쪽 위 공유 단추가 공유 시트를 준다.
/// 승인이 필요한 활동은 참가가 확정되기 전에는 누를 수 없고 `참가가 확정되면 받을 수 있어요`를 적는다(서버도 409 `NOT_CONFIRMED`)
struct CalendarFileRow: View {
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
      guard !locked else { return }
      Task { await download() }
    } label: {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(systemName: "square.and.arrow.down")
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text("파일로 받기")
          if locked {
            // 꺼진 단추처럼 흐리게 하지 않고 까닭을 읽히는 보조 글로 둔다
            Text(CalendarFile.notConfirmedMessage)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
        }
        if isLoading {
          ProgressView().controlSize(.small)
        }
      }
      .dearbyText(.controlLabel)
      .foregroundStyle(locked ? Color(.textSecondary) : Color.accentColor)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress)
    .disabled(isLoading)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(locked ? .isStaticText : [])
    .accessibilityHint(locked ? "" : "일정을 캘린더 파일로 받아 캘린더에 넣거나 공유해요")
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
