import AVFoundation
import SwiftUI

/// 찍기(계약 02 "QR 교환"): 건넬 명함 칩 → 카메라. 상대의 QR을 읽으면 확인 시트(`ExchangeConfirmSheet`)가 뜬다.
/// 카메라 권한은 이 화면에 처음 들어올 때 묻는다. 거부했으면 설정으로 가는 길을, 카메라가 없으면 안내만 보인다
struct ScanPanel: View {
  let model: ScanModel
  /// 이 화면이 보이고 있다(다른 탭이나 안쪽 화면에 있으면 카메라를 멈춘다)
  var isActive = true
  let onPickCard: () -> Void

  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @State private var authorization = AVCaptureDevice.authorizationStatus(for: .video)

  var body: some View {
    VStack(spacing: 16) {
      Text("상대의 QR을 찍으면 서로의 명함이 교환돼요.")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)

      Button(action: onPickCard) {
        HStack(spacing: 4) {
          Text(model.card.map { "\($0.name) 명함" } ?? "명함 고르기")
          Image(systemName: "chevron.down")
            .font(.caption2.weight(.bold))
            .accessibilityHidden(true)
        }
      }
      .buttonStyle(.dearby(.mint, size: .small))
      .accessibilityLabel(model.card.map { "건넬 명함 \($0.name)" } ?? "건넬 명함 고르기")
      .accessibilityHint("다른 명함으로 바꿔요")

      content
    }
    .frame(maxWidth: .infinity)
    .task {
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
      let shape = RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
      QRScannerView(
        isRunning: isActive && model.pending == nil && scenePhase == .active,
        onScan: { model.scanned($0) }
      )
      .aspectRatio(1, contentMode: .fit)
      .frame(maxWidth: 320)
      .clipShape(shape)
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
      .accessibilityLabel("카메라")
      .accessibilityHint("상대의 QR을 비추면 읽어요")
      Text("상대의 QR을 네모 안에 비춰 주세요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
    case .authorized:
      notice(title: "이 기기에서는 카메라를 쓸 수 없어요", detail: "상대가 내 QR을 찍어도 교환돼요")
    case .notDetermined:
      ProgressView()
        .frame(minHeight: 200)
        .accessibilityLabel("카메라 권한을 확인하는 중")
    case .restricted:
      notice(title: "이 기기에서는 카메라가 제한돼 있어요", detail: "상대가 내 QR을 찍어도 교환돼요")
    default:
      notice(
        title: "카메라를 쓸 수 없어요",
        detail: "설정에서 카메라를 허용하면 상대의 QR을 찍을 수 있어요. 상대가 내 QR을 찍어도 교환돼요")
      Button("설정 열기") {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
      .buttonStyle(.dearby(.outline))
      .accessibilityHint("시스템 설정을 엽니다")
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

/// 찍은 뒤의 확인 시트: 건넬 명함이 골라진 채로 나오고 "교환" 한 번으로 끝난다. 명함을 바꾸고 싶을 때만 줄을 눌러 고른다.
/// 못 쓰는 코드였으면 아래 버튼이 "다시 찍기"로 바뀐다. 교환되면 받은 명함을 `onExchanged`로 넘기고 닫힌다
struct ExchangeConfirmSheet: View {
  let model: ScanModel
  let onExchanged: (ReceivedCard) -> Void

  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.dismiss) private var dismiss
  @State private var isPickingCard = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 0) {
          DearbyGroupSection("건넬 명함") {
            Button {
              isPickingCard = true
            } label: {
              if let card = model.card {
                CardSummaryRow(
                  card: card,
                  summary: CardItemCatalog.summary(
                    of: card, profile: profile.status.loadedProfile, projects: projects.projects)
                ) {
                  DearbyChevron()
                }
              } else {
                DearbyValueRow(title: "명함 고르기", value: nil)
              }
            }
            .buttonStyle(.plain)
            .disabled(model.isExchanging)
          }
          Text(model.errorMessage ?? "교환하면 서로의 명함이 바로 건네져요")
            .dearbyText(.caption)
            .foregroundStyle(model.errorMessage == nil ? Color(.textSecondary) : Color(.danger))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
      }
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("명함 교환")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("취소") { dismiss() }.disabled(model.isExchanging)
        }
      }
      .dearbyBottomCTA(model.needsRescan ? "다시 찍기" : "교환", isEnabled: !model.isExchanging) {
        if model.needsRescan {
          dismiss()
        } else {
          Task {
            if let card = await model.exchange(using: session) {
              dismiss()
              onExchanged(card)
            }
          }
        }
      }
    }
    .presentationDetents([.medium])
    .interactiveDismissDisabled(model.isExchanging)
    .sheet(isPresented: $isPickingCard) {
      CardPickerSheet(selectedID: model.card?.id, onPick: { model.choose($0) })
    }
    .onChange(of: model.errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }
}
