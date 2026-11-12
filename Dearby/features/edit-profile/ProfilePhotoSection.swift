import PhotosUI
import SwiftUI

/// 프로필 수정 맨 위(시안 ㉗-b): 가운데 사진 원 아래 "사진 바꾸기". 고르는 일만 하고 올리는 일은 부르는 쪽이 한다.
/// 사진 보관함은 시스템 선택기(`PhotosPicker`)가 따로 열어 앱이 접근 권한을 받지 않는다
struct ProfilePhotoSection: View {
  let name: String
  let imageURL: URL?
  /// `false`면 사진 바꾸기를 숨긴다(이 서버에 파일 저장소가 없을 때)
  let canChange: Bool
  let onPick: (PhotosPickerItem) -> Void

  @State private var selection: PhotosPickerItem?

  var body: some View {
    Section {
      VStack(spacing: 10) {
        DearbyAvatar(name: name, imageURL: imageURL, diameter: 96, style: .section)
        if canChange {
          PhotosPicker(selection: $selection, matching: .images) {
            Text("사진 바꾸기").font(.dearby(.innerTitle))
          }
          .buttonStyle(.borderless)
        }
      }
      .frame(maxWidth: .infinity)
    }
    .listRowBackground(Color.clear)
    .onChange(of: selection) { _, item in
      guard let item else { return }
      selection = nil
      onPick(item)
    }
  }
}
