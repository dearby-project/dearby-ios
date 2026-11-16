import AVFoundation
import SwiftUI

/// 찍기(계약 02 "QR 교환"): 카메라로 상대의 QR을 읽으면 바로 그 사람의 명함을 받는다(고르거나 확인하는 단계가 없다).
/// 내 명함은 건네지지 않고, 받은 명함의 페이지에서 "나도 명함 주기"로 건넨다.
/// 카메라 권한은 이 화면에 처음 들어올 때 묻는다. 거부했으면 설정으로 가는 길을, 카메라가 없으면 안내만 보인다
struct ScanPanel: View {
  let model: ScanModel
  /// 이 화면이 보이고 있다(다른 탭이나 안쪽 화면에 있으면 카메라를 멈춘다)
  var isActive = true

  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @State private var authorization = AVCaptureDevice.authorizationStatus(for: .video)

  var body: some View {
    VStack(spacing: 16) {
      Text("상대의 QR을 찍으면 상대의 명함을 받아요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)

      content
    }
    .frame(maxWidth: .infinity)
    .task {
      scanLog("ScanPanel task authorization=\(authorization.rawValue)")
      if authorization == .notDetermined {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        authorization = AVCaptureDevice.authorizationStatus(for: .video)
      }
    }
    // 설정 앱에서 바꾸고 돌아오면 다시 읽는다
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { authorization = AVCaptureDevice.authorizationStatus(for: .video) }
    }
  }

  @ViewBuilder
  private var content: some View {
    switch authorization {
    case .authorized where AVCaptureDevice.default(for: .video) != nil:
      let _ = scanLog(
        "ScanPanel body active=\(isActive) pending=\(model.pending != nil) phase=\(scenePhase)")
      let shape = RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
      QRScannerView(
        camera: model.camera,
        isRunning: isActive && model.pending == nil && scenePhase == .active
      )
      .aspectRatio(1, contentMode: .fit)
      .frame(maxWidth: 320)
      .clipShape(shape)
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
      .overlay {
        if model.isReceiving {
          ProgressView().tint(.white)
        } else {
          cameraStatus
        }
      }
      .accessibilityLabel("카메라")
      .accessibilityHint("상대의 QR을 비추면 읽어요")
      Text(
        model.isReceiving
          ? "명함을 받고 있어요" : model.errorMessage ?? "상대의 QR을 네모 안에 비춰 주세요"
      )
      .dearbyText(.caption)
      .foregroundStyle(
        model.errorMessage == nil || model.isReceiving ? Color(.textSecondary) : Color(.danger)
      )
      .multilineTextAlignment(.center)
    case .authorized:
      notice(title: "이 기기에서는 카메라를 쓸 수 없어요", detail: "상대가 내 QR을 찍으면 내 명함을 줄 수 있어요")
    case .notDetermined:
      ProgressView()
        .frame(minHeight: 200)
        .accessibilityLabel("카메라 권한을 확인하는 중")
    case .restricted:
      notice(title: "이 기기에서는 카메라가 제한돼 있어요", detail: "상대가 내 QR을 찍으면 내 명함을 줄 수 있어요")
    default:
      notice(
        title: "카메라를 쓸 수 없어요",
        detail: "설정에서 카메라를 허용하면 상대의 QR을 찍어 명함을 받을 수 있어요")
      Button("설정 열기") {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
      .buttonStyle(.dearby(.outline))
      .accessibilityHint("시스템 설정을 엽니다")
    }
  }

  /// 카메라가 켜지지 않았거나 잠시 멈췄을 때 검은 면 위에 보인다
  @ViewBuilder
  private var cameraStatus: some View {
    switch model.camera.state {
    case .failed:
      VStack(spacing: 12) {
        Text("카메라를 켜지 못했어요")
          .dearbyText(.body)
          .foregroundStyle(.white)
        Button("다시 시도") { model.camera.retry() }
          .buttonStyle(.dearby(.outline))
      }
      .padding(16)
    case .interrupted:
      Text("카메라가 잠시 멈췄어요")
        .dearbyText(.body)
        .foregroundStyle(.white)
        .padding(16)
    case .idle, .starting, .running:
      EmptyView()
    }
  }

  private func notice(title: String, detail: String) -> some View {
    VStack(spacing: 0) {
      DearbyEmptyLine(text: title, systemImage: "camera")
      Text(detail)
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)
        .padding(.top, -12)
    }
  }
}
