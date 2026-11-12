import Observation
import PhotosUI
import SwiftUI

/// 프로필 사진 바꾸기 흐름(시안 ㉗-b "사진 바꾸기", 서버 profile.md "사진"): 고른 사진을 정사각형 JPEG으로 만들고
/// → 올릴 주소를 받아 → 저장소에 올리고 → `PATCH /v1/profiles/me`의 `imageUploadId`로 붙인다.
/// 화면의 완료(이름 · 직업 · 소개 초안)와 따로 고르는 즉시 저장한다. 실패하면 다시 고르면 처음부터(새 업로드)다.
/// 저장소 설정이 없는 서버(503 `STORAGE_DISABLED`)에서는 사진 바꾸기를 숨긴다
@Observable
final class ProfilePhotoModel {
  /// 작업을 시작하는 함수가 Task를 띄우기 전에 켠다(Task가 돌기 전 또 눌리지 않게)
  private(set) var isWorking = false
  private(set) var isUnavailable = false
  var failure: String?

  func change(to item: PhotosPickerItem, session: SessionStore, profile: MyProfileStore) {
    isWorking = true
    failure = nil
    Task {
      defer { isWorking = false }
      do {
        guard let data = try await item.loadTransferable(type: Data.self),
          let jpeg = await SquareJPEG.make(from: data)
        else {
          failure = "사진을 불러오지 못했어요"
          return
        }
        let ticket: UploadTicket = try await session.send(
          UploadTicket.request(purpose: .profileImage, contentType: "image/jpeg", size: jpeg.count)
        )
        try await ticket.put(jpeg)
        try await profile.update { _ in ProfilePatch(imageUploadId: ticket.id) }
      } catch SessionError.signedOut {
        // 세션이 끝나면 화면이 스스로 닫는다
      } catch {
        if case let error as APIError = error, error.status == 503,
          error.code == "STORAGE_DISABLED"
        {
          isUnavailable = true
          failure = "지금은 올릴 수 없습니다"
        } else {
          failure = ProfileSaveFailure.message(for: error)
        }
      }
    }
  }
}
