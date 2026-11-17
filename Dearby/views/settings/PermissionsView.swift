import AVFoundation
import EventKit
import SwiftUI

/// 권한(시안 ㉗-e): 캘린더 · 카메라 접근의 지금 상태와 시스템 설정으로 가는 줄. 권한은 여기서 묻지 않는다(읽기만).
/// 사용 통계 · 광고 데이터 공유(Q13)는 결정이 나면 더한다. 차단한 사람은 설정의 첫 묶음에 있다(`BlockedUsersView`)
struct PermissionsView: View {
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @State private var status = EKEventStore.authorizationStatus(for: .event)
  @State private var camera = AVCaptureDevice.authorizationStatus(for: .video)

  var body: some View {
    ScrollView {
      DearbyGroupSection {
        if status == .notDetermined {
          // 앱이 아직 묻지 않아 시스템 설정에 이 앱의 캘린더 항목이 없다
          SettingsRow(title: "캘린더 접근", systemImage: "calendar", value: statusText)
        } else {
          Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
          } label: {
            SettingsRow(
              title: "캘린더 접근", systemImage: "calendar", value: statusText, isExternal: true)
          }
          .buttonStyle(.dearbyPress)
          .accessibilityHint("시스템 설정을 엽니다")
        }
        // 카메라는 명함 탭의 찍기에서 처음 묻는다
        if camera == .notDetermined {
          SettingsRow(title: "카메라 접근", systemImage: "camera", value: cameraText)
        } else {
          Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
          } label: {
            SettingsRow(
              title: "카메라 접근", systemImage: "camera", value: cameraText, isExternal: true)
          }
          .buttonStyle(.dearbyPress)
          .accessibilityHint("시스템 설정을 엽니다")
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("권한")
    .toolbarVisibility(.hidden, for: .tabBar)
    // 설정 앱에서 바꾸고 돌아오면 다시 읽는다
    .onChange(of: scenePhase) { _, phase in
      if phase == .active {
        status = EKEventStore.authorizationStatus(for: .event)
        camera = AVCaptureDevice.authorizationStatus(for: .video)
      }
    }
  }

  private var cameraText: String {
    switch camera {
    case .authorized: "허용됨"
    case .denied: "허용 안 됨"
    case .restricted: "제한됨"
    case .notDetermined: "아직 묻지 않음"
    @unknown default: "알 수 없음"
    }
  }

  private var statusText: String {
    switch status {
    case .fullAccess: "허용됨"
    case .writeOnly: "추가만 허용됨"
    case .denied: "허용 안 됨"
    case .restricted: "제한됨"
    case .notDetermined: "아직 묻지 않음"
    default: "알 수 없음"
    }
  }
}
