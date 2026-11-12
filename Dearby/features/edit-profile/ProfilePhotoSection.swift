import PhotosUI
import SwiftUI

/// 프로필 수정 맨 위(시안 ㉗-b): 가운데 사진 원 아래 "사진 바꾸기". 고르고 지우는 일만 하고 올리고 저장하는 일은 부르는 쪽이 한다.
/// 사진이 있으면 누를 때 [앨범에서 고르기 / 사진 지우기] 확인 창을 띄우고(시안에는 없는 사용자 결정), 없으면 바로 앨범을 연다.
/// 사진 보관함은 시스템 선택기(`photosPicker`)가 따로 열어 앱이 접근 권한을 받지 않는다
struct ProfilePhotoSection: View {
  let name: String
  let imageURL: URL?
  /// 서버에 사진이 있다. 주소를 못 만들어 이니셜 원을 보이는 경우에도 지울 수는 있다
  let hasPhoto: Bool
  /// `false`면 사진 바꾸기를 숨긴다(이 서버에 파일 저장소가 없을 때)
  let canChange: Bool
  let onPick: (PhotosPickerItem) -> Void
  let onRemove: () -> Void

  @State private var selection: PhotosPickerItem?
  @State private var isChoosing = false
  @State private var isPicking = false

  var body: some View {
    Section {
      VStack(spacing: 10) {
        DearbyAvatar(name: name, imageURL: imageURL, diameter: 96, style: .section)
        if canChange {
          Button {
            if hasPhoto { isChoosing = true } else { isPicking = true }
          } label: {
            Text("사진 바꾸기").font(.dearby(.innerTitle))
          }
          .buttonStyle(.borderless)
        }
      }
      .frame(maxWidth: .infinity)
    }
    .listRowBackground(Color.clear)
    .confirmationDialog("프로필 사진", isPresented: $isChoosing, titleVisibility: .hidden) {
      Button("앨범에서 고르기") { isPicking = true }
      Button("사진 지우기", role: .destructive, action: onRemove)
    }
    .photosPicker(isPresented: $isPicking, selection: $selection, matching: .images)
    .onChange(of: selection) { _, item in
      guard let item else { return }
      selection = nil
      onPick(item)
    }
  }
}
