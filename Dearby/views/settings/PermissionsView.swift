import EventKit
import SwiftUI

/// 권한(시안 ㉗-e): 캘린더 접근의 지금 상태와 시스템 설정으로 가는 줄. 권한은 여기서 묻지 않는다(읽기만).
/// 사용 통계 · 광고 데이터 공유(Q13)와 차단한 사람(서버 S17)은 결정과 API가 생기면 더한다
struct PermissionsView: View {
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @State private var status = EKEventStore.authorizationStatus(for: .event)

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
          .buttonStyle(.plain)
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
      if phase == .active { status = EKEventStore.authorizationStatus(for: .event) }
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
