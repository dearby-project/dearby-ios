import CoreImage.CIFilterBuiltins
import SwiftUI

/// QR 그림. 화면 모드와 상관없이 흰 바탕에 검은 점으로 그린다(다크 모드에서 뒤집으면 읽지 못하는 카메라가 있다).
/// 둘레의 흰 여백(조용한 영역)까지 한 면이고 모서리는 썸네일과 같은 12, 경계는 카드와 같은 그림자다
struct DearbyQRCode: View {
  let image: UIImage?

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: DearbyRadius.control, style: .continuous)
    ZStack {
      Color.white
      if let image {
        Image(uiImage: image)
          .interpolation(.none)
          .resizable()
          .scaledToFit()
          .padding(12)
      }
    }
    .aspectRatio(1, contentMode: .fit)
    .clipShape(shape)
    // 선 대신 카드와 같은 옅은 그림자와 0.5pt 선으로 경계를 낸다(웹 `shadow-control`)
    .background { shape.fill(.white).shadow(color: Color(.cardShadow), radius: 7, y: 2) }
    .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
  }

  /// 글을 QR 그림으로 만든다(오류 정정 M). 점 하나가 1픽셀이라 그릴 때 보간 없이 키운다
  static func image(for text: String) -> UIImage? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    filter.correctionLevel = "M"
    guard let output = filter.outputImage,
      let rendered = CIContext().createCGImage(output, from: output.extent)
    else { return nil }
    return UIImage(cgImage: rendered)
  }
}

#Preview {
  DearbyQRCode(image: DearbyQRCode.image(for: "https://dearby.wid.io.kr/x#preview"))
    .frame(width: 220)
    .padding()
    .background(Color(.screenBackground))
}
