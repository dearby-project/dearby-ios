import SwiftUI

/// 버튼 · 메뉴에서 같은 스택에 push할 때 `navigationDestination(item:)`에 넣는 값. 도착지 타입을 그대로 쓰면 루트의
/// `navigationDestination(for:)`와 같은 타입이 겹쳐 선언되어 SwiftUI가 안쪽 선언을 무시하므로 감싸서 다른 타입으로 만든다
struct PushedProgram: Hashable {
  let destination: ProgramDestination
}

struct PushedOrganization: Hashable {
  let destination: OrganizationDestination
}

struct PushedActivity: Hashable {
  let destination: ActivityDestination
}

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
    .navigationDestination(for: NearbyActivitiesDestination.self) {
      NearbyActivitiesView(destination: $0)
    }
    .navigationDestination(for: ProgramDestination.self) { ProgramDetailView(destination: $0) }
    .navigationDestination(for: OrganizationDestination.self) {
      OrganizationDetailView(destination: $0)
    }
    // 시간표(활동 상세 · 홈의 오늘 카드 · 내 시간표에서)
    .navigationDestination(for: ActivityTimetableDestination.self) {
      ActivityTimetableView(destination: $0)
    }
    .navigationDestination(for: MyTimetableDestination.self) { _ in MyTimetableView() }
    // 참가자 목록(활동 상세의 `참가자` 줄)
    .navigationDestination(for: ParticipantListDestination.self) {
      ParticipantListView(destination: $0)
    }
  }
}
