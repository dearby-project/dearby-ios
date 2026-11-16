import AVFoundation
import SwiftUI

/// 찍기 카메라(`QRCamera`)의 미리보기. 세션은 카메라가 하나만 들고 있어 이 뷰가 다시 만들어져도 세션을 새로 꾸리지 않는다.
/// `isRunning`과 이 뷰가 화면에 붙어 있는지로 카메라를 켜고 끈다(받는 중, 화면을 떠날 때 끈다)
struct QRScannerView: UIViewRepresentable {
  let camera: QRCamera
  var isRunning: Bool

  func makeUIView(context: Context) -> QRScannerPreview {
    let view = QRScannerPreview()
    view.backgroundColor = .black
    view.previewLayer?.videoGravity = .resizeAspectFill
    view.previewLayer?.session = camera.session
    // 카메라의 상태(`state`)는 화면이 읽는 값이라 뷰를 그리는 도중에 바꾸지 않고 바로 다음 차례로 미룬다.
    // 메인 큐는 들어온 순서대로 돌아 붙기 · 바람 · 떨어지기의 순서가 그대로다
    let camera = camera
    DispatchQueue.main.async { camera.attach() }
    return view
  }

  func updateUIView(_ view: QRScannerPreview, context: Context) {
    let camera = camera
    let isRunning = isRunning
    DispatchQueue.main.async { camera.setRequested(isRunning) }
  }

  func makeCoordinator() -> QRCamera { camera }

  static func dismantleUIView(_ view: QRScannerPreview, coordinator camera: QRCamera) {
    DispatchQueue.main.async { camera.detach() }
  }
}

/// 미리보기 층을 바탕 층으로 쓰는 뷰. 기기를 돌리면 미리보기도 따라 돌린다
final class QRScannerPreview: UIView {
  override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

  var previewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }

  override func layoutSubviews() {
    super.layoutSubviews()
    scanLog("preview bounds=\(bounds.size) window=\(window != nil)")
    guard let connection = previewLayer?.connection else { return }
    let angle: CGFloat =
      switch window?.windowScene?.effectiveGeometry.interfaceOrientation {
      case .landscapeRight: 0
      case .landscapeLeft: 180
      case .portraitUpsideDown: 270
      default: 90
      }
    if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
  }
}
