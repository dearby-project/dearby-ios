import AVFoundation
import SwiftUI

/// 카메라로 QR을 읽는 뷰(뒤 카메라 미리보기 + QR 인식). 읽은 글을 `onScan`으로 넘기고 같은 QR이 화면에 있는 동안 계속 부르므로
/// 거르는 것은 부르는 쪽이 한다. `isRunning`이 꺼지면 카메라를 멈춘다(확인 시트가 떠 있는 동안, 화면을 떠날 때).
/// 카메라 권한은 부르는 쪽이 먼저 받는다. 카메라가 없는 기기(시뮬레이터)에서는 검은 면만 보인다
struct QRScannerView: UIViewRepresentable {
  var isRunning: Bool
  let onScan: (String) -> Void

  func makeCoordinator() -> QRScannerCoordinator { QRScannerCoordinator() }

  func makeUIView(context: Context) -> QRScannerPreview {
    let view = QRScannerPreview()
    view.backgroundColor = .black
    view.previewLayer?.videoGravity = .resizeAspectFill
    view.previewLayer?.session = context.coordinator.configuredSession()
    return view
  }

  func updateUIView(_ view: QRScannerPreview, context: Context) {
    context.coordinator.onScan = onScan
    context.coordinator.setRunning(isRunning)
  }

  static func dismantleUIView(_ view: QRScannerPreview, coordinator: QRScannerCoordinator) {
    coordinator.setRunning(false)
  }
}

/// 미리보기 층을 바탕 층으로 쓰는 뷰. 기기를 돌리면 미리보기도 따라 돌린다
final class QRScannerPreview: UIView {
  override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

  var previewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }

  override func layoutSubviews() {
    super.layoutSubviews()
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

/// 캡처 세션의 입력 · 출력을 한 번 꾸리고 인식한 QR의 글을 넘긴다. 인식 결과는 메인 큐로 받는다
final class QRScannerCoordinator: NSObject, @preconcurrency AVCaptureMetadataOutputObjectsDelegate {
  var onScan: ((String) -> Void)?
  private let capture = CaptureSession()
  private var isConfigured = false
  private var isRunning = false

  func configuredSession() -> AVCaptureSession {
    let session = capture.session
    guard !isConfigured else { return session }
    isConfigured = true
    guard let device = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
    else { return session }
    session.beginConfiguration()
    session.addInput(input)
    let output = AVCaptureMetadataOutput()
    if session.canAddOutput(output) {
      session.addOutput(output)
      output.setMetadataObjectsDelegate(self, queue: .main)
      // 종류는 출력을 세션에 더한 뒤에만 고를 수 있다
      if output.availableMetadataObjectTypes.contains(.qr) { output.metadataObjectTypes = [.qr] }
    }
    session.commitConfiguration()
    return session
  }

  func setRunning(_ running: Bool) {
    guard running != isRunning else { return }
    isRunning = running
    capture.setRunning(running)
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    guard isRunning,
      let text = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue
    else { return }
    onScan?(text)
  }
}

/// 캡처 세션과 그것을 켜고 끄는 큐. `startRunning`은 오래 걸려 메인 스레드에서 부르지 않는다.
/// 세션은 이 큐와 꾸리는 한 번(메인, 켜기 전)에서만 만진다
nonisolated private final class CaptureSession: @unchecked Sendable {
  let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "io.wid.dearby.qr-scanner")

  func setRunning(_ running: Bool) {
    queue.async { [self] in
      if running {
        if !session.isRunning { session.startRunning() }
      } else if session.isRunning {
        session.stopRunning()
      }
    }
  }
}
