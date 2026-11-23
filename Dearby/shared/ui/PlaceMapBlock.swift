import MapKit
import SwiftUI

/// 장소의 지도(읽기 전용): 핀 하나와 `지도 앱에서 열기`. 지도를 누르거나 `지도 앱에서 열기`를 누르면
/// 깔린 지도 앱 가운데 고르는 창이 뜨고, 고른 앱이 길찾기를 시작한다(Apple 지도뿐이면 바로 연다).
/// 지도 그림은 장식이라 보조 기술에서는 숨기고, 이름은 `지도 앱에서 열기` 단추가 가진다.
/// 배경 출처는 MapKit이 지도 구석에 직접 그린다
struct PlaceMapBlock: View {
  let target: PlaceMapTarget
  var height: CGFloat = 160

  @Environment(\.openURL) private var openURL
  @State private var choices: [MapApp] = []
  @State private var isChoosing = false

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Button(action: choose) {
        PlaceMapPreview(target: target)
          .frame(height: height)
          .clipShape(.rect(cornerRadius: DearbyRadius.control, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: DearbyRadius.control, style: .continuous)
              .strokeBorder(Color(.cardBorder), lineWidth: 0.5)
          }
          .contentShape(.rect)
      }
      .buttonStyle(.borderless)
      .accessibilityHidden(true)

      Button(action: choose) {
        HStack(spacing: 6) {
          Image(systemName: "map")
            .font(.system(size: 14, weight: .semibold))
            .accessibilityHidden(true)
          Text("지도 앱에서 열기").dearbyText(.controlLabel)
          Spacer(minLength: 0)
        }
        .foregroundStyle(Color.accentColor)
        .frame(minHeight: 44)
        .contentShape(.rect)
      }
      .buttonStyle(.borderless)
      .accessibilityLabel("\(target.name) 지도 앱에서 열기")
    }
    .confirmationDialog("지도 앱 고르기", isPresented: $isChoosing, titleVisibility: .visible) {
      ForEach(choices) { app in
        Button(app.title) { app.open(target) { openURL($0) } }
      }
      Button("취소", role: .cancel) {}
    }
  }

  private func choose() {
    let apps = MapApp.installed { UIApplication.shared.canOpenURL($0) }
    if apps.count == 1, let only = apps.first {
      only.open(target) { openURL($0) }
    } else {
      choices = apps
      isChoosing = true
    }
  }
}

/// 핀 하나만 보이는 지도 그림. 끌기 · 확대는 막는다(누르면 지도 앱으로 넘어간다)
private struct PlaceMapPreview: View {
  let target: PlaceMapTarget

  var body: some View {
    Map(
      initialPosition: .region(
        MKCoordinateRegion(
          center: target.coordinate,
          span: MKCoordinateSpan(latitudeDelta: 0.006, longitudeDelta: 0.006))),
      interactionModes: []
    ) {
      Marker(target.name, coordinate: target.coordinate)
        .tint(Color.accentColor)
    }
    .mapControlVisibility(.hidden)
    .allowsHitTesting(false)
  }
}
