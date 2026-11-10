import SwiftUI

extension View {
  /// 한 `NavigationStack`의 루트 콘텐츠에 한 번 붙이는 상세 도착지 셋: 활동 상세 · 프로그램 화면 · 조직 화면.
  /// 화면 사이 이동(활동 ↔ 프로그램 ↔ 조직 ↔ 하위 조직)이 값(`NavigationLink(value:)`)으로 이어진다.
  /// `zoomSource`를 주면 `zooms`가 켜진 활동(홈 행)은 줌 전환으로 열고, 나머지는 기본 push다
  func dearbyDetailDestinations(zoomSource: Namespace.ID? = nil) -> some View {
    navigationDestination(for: ActivityDestination.self) { destination in
      if destination.zooms, let zoomSource {
        ActivityDetailView(destination: destination)
          .navigationTransition(.zoom(sourceID: destination.id, in: zoomSource))
      } else {
        ActivityDetailView(destination: destination)
      }
    }
    .navigationDestination(for: ProgramDestination.self) { ProgramDetailView(destination: $0) }
    .navigationDestination(for: OrganizationDestination.self) {
      OrganizationDetailView(destination: $0)
    }
  }
}
