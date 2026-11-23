import SwiftUI

/// 상세 화면 툴바의 `공유하기`: 기기의 공유 시트로 상세의 웹 주소(`DetailShareTarget`)를 `제목 · Dearby` 문구와 함께 보낸다.
/// 주소를 만들 수 없으면(핸들이 빈 프로필) 아무것도 그리지 않는다. 제목(이름)을 아직 모르는 동안은 부르는 화면이 단추를 두지 않는다.
/// `.toolbar { ToolbarItem(placement: .topBarTrailing) { DetailShareLink(…) } }`처럼 쓴다
struct DetailShareLink: View {
  let target: DetailShareTarget
  let title: String

  var body: some View {
    if let url = target.url() {
      ShareLink(
        item: url, message: Text(DetailShareTarget.message(title: title)),
        preview: SharePreview(title)
      ) {
        Image(systemName: "square.and.arrow.up")
      }
      .accessibilityLabel("공유하기")
    }
  }
}
