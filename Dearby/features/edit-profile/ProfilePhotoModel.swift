import Observation
import PhotosUI
import SwiftUI

/// 프로필 사진 바꾸기 흐름(시안 ㉗-b "사진 바꾸기", 서버 profile.md "사진", 웹 `useChangePhoto`와 같은 흐름): 고른 사진을
/// 정사각형 JPEG으로 만들고 → 올릴 주소를 받아 → 저장소에 올리고 → `PATCH /v1/profiles/me`의 `imageUploadId`로 붙인다.
/// 화면의 완료(이름 · 직업 · 소개 초안)와 따로 고르는 즉시 저장하고 "사진을 바꿨어요"를 알린다(취소해도 사진은 되돌아가지 않는다).
/// 실패하면 실패한 단계부터 다시 시도한다: 저장(PATCH)이 연결 실패나 5xx면 같은 업로드 id로 저장만, 그 밖에는 같은 사진으로 올릴 주소부터 새로.
/// 저장소 설정이 없는 서버(503 `STORAGE_DISABLED`)에서는 사진 바꾸기를 숨긴다.
/// 사진 지우기는 올리는 것 없이 `imageUploadId: null`만 보낸다
@Observable
final class ProfilePhotoModel {
  /// 줄인 사진과, 올렸으면 그 업로드 id. 다시 시도할 때 쓴다
  private struct Prepared {
    let jpeg: Data
    var uploadID: String?
  }

  /// 작업을 시작하는 함수가 Task를 띄우기 전에 켠다(Task가 돌기 전 또 눌리지 않게)
  private(set) var isWorking = false
  private(set) var isUnavailable = false
  var failure: String?
  var toast: ToastMessage?
  @ObservationIgnored private var retryable: Prepared?

  /// 다시 시도할 수 있는 실패다(사진을 열지 못했으면 다시 고를 수밖에 없다)
  var canRetry: Bool { failure != nil && retryable != nil }

  func change(to item: PhotosPickerItem, session: SessionStore, profile: MyProfileStore) {
    isWorking = true
    failure = nil
    retryable = nil
    Task {
      defer { isWorking = false }
      guard let data = try? await item.loadTransferable(type: Data.self),
        let jpeg = await SquareJPEG.make(from: data)
      else {
        failure = "이 사진은 쓸 수 없어요. 다른 사진을 골라 주세요"
        return
      }
      await upload(Prepared(jpeg: jpeg), session: session, profile: profile)
    }
  }

  func remove(profile: MyProfileStore) {
    isWorking = true
    failure = nil
    retryable = nil
    Task {
      defer { isWorking = false }
      do {
        try await profile.update { _ in ProfilePatch(imageUploadId: .some(nil)) }
        toast = ToastMessage("사진을 지웠어요")
      } catch SessionError.signedOut {
        // 세션이 끝나면 화면이 스스로 닫는다
      } catch {
        failure = ProfileSaveFailure.message(for: error)
      }
    }
  }

  func retry(session: SessionStore, profile: MyProfileStore) {
    guard let photo = retryable else { return }
    isWorking = true
    failure = nil
    Task {
      defer { isWorking = false }
      await upload(photo, session: session, profile: profile)
    }
  }

  private func upload(_ photo: Prepared, session: SessionStore, profile: MyProfileStore) async {
    var photo = photo
    var putFailed = false
    do {
      let uploadID: String
      if let id = photo.uploadID {
        uploadID = id
      } else {
        let ticket: UploadTicket = try await session.send(
          UploadTicket.request(
            purpose: .profileImage, contentType: "image/jpeg", size: photo.jpeg.count))
        do {
          try await ticket.put(photo.jpeg)
        } catch {
          putFailed = true
          throw error
        }
        uploadID = ticket.id
        photo.uploadID = uploadID
      }
      try await profile.update { _ in ProfilePatch(imageUploadId: uploadID) }
      retryable = nil
      toast = ToastMessage("사진을 바꿨어요")
    } catch SessionError.signedOut {
      // 세션이 끝나면 화면이 스스로 닫는다
    } catch {
      if case let error as APIError = error, error.code == "STORAGE_DISABLED" {
        isUnavailable = true
        retryable = nil
        failure = "지금은 사진을 바꿀 수 없어요"
        return
      }
      if !Self.canReuseUploadID(after: error) { photo.uploadID = nil }
      retryable = photo
      failure = Self.message(for: error, putFailed: putFailed)
    }
  }

  /// 저장(PATCH)이 연결 실패나 서버 오류로 끝났을 때만 올린 파일이 그대로 붙을 수 있다
  private static func canReuseUploadID(after error: Error) -> Bool {
    guard case let error as APIError = error else { return false }
    switch error {
    case .transport: return true
    case .http(let status, _): return status >= 500
    default: return false
    }
  }

  private static func message(for error: Error, putFailed: Bool) -> String {
    if putFailed { return "사진을 올리지 못했어요. 연결을 확인하고 다시 시도해 주세요" }
    guard case let error as APIError = error else { return "사진을 바꾸지 못했어요. 다시 시도해 주세요" }
    switch error.code {
    case "UPLOAD_RATE_LIMITED":
      return error.detail ?? "사진을 너무 자주 올렸어요. 잠시 뒤 다시 시도해 주세요"
    case "UPLOAD_NOT_FOUND", "UPLOAD_MISMATCH":
      return "올린 사진을 찾지 못했어요. 다시 시도하면 새로 올려요"
    default:
      return ProfileSaveFailure.message(for: error)
    }
  }
}
