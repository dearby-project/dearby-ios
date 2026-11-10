import SwiftUI

/// 관련 앱의 아이콘. App Store가 준 원격 그림이 있으면 그것을, 없거나 받지 못하면 이름 첫 글자를 청록 모서리 둥근 사각에 담는다(시안 ㉙-u0)
struct RelatedAppIcon: View {
  let app: RelatedApp
  let size: CGFloat

  var body: some View {
    AsyncImage(url: app.iconUrl.flatMap { URL.web($0) }) { phase in
      if let image = phase.image {
        image.resizable().scaledToFill()
      } else {
        // 받는 동안과 받지 못했을 때가 같은 모양이다
        Text(ProjectLabels.initial(of: app.name))
          .font(.dearby(.badge))
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color(.tealFill))
      }
    }
    .frame(width: size, height: size)
    .clipShape(.rect(cornerRadius: size * 0.27, style: .continuous))
    .accessibilityHidden(true)
  }
}
