import SwiftUI

/// 조직의 "주변 활동" 전체 목록으로 가는 값
nonisolated struct NearbyActivitiesDestination: Hashable, Sendable {
  let organizationID: String
  let organizationName: String
}

extension DiscoverFeedStore {
  /// 조직 위치 기준 주변 활동(`nearOrganizationId`, 가까운 순). 반경은 km
  static func nearOrganization(id: String, radius: Int, pageSize: Int) -> DiscoverFeedStore {
    DiscoverFeedStore(
      pageSize: pageSize, excludesPast: true,
      locationQuery: nearOrganizationQuery(id: id, radius: radius))
  }

  static func nearOrganizationQuery(id: String, radius: Int) -> [URLQueryItem] {
    [
      URLQueryItem(name: "nearOrganizationId", value: id),
      URLQueryItem(name: "radiusKm", value: String(radius)),
      URLQueryItem(name: "sort", value: "distance"),
    ]
  }
}

/// 조직 화면의 "주변 활동" 묶음(계약 02 "지역으로 찾기"): 조직 위치에서 반경 10km 안의 활동을 가까운 순으로 처음 몇 개 보이고 "모두"로 전체 목록을 연다.
/// 조직 위치를 모르거나(400 `ORGANIZATION_LOCATION_UNKNOWN`) 받지 못했거나 맞는 활동이 없으면 그리지 않는다
struct NearbyActivitiesSection: View {
  let organizationID: String
  let organizationName: String
  let feed: DiscoverFeedStore

  var body: some View {
    if feed.status == .loaded, !feed.lines.isEmpty {
      DearbySectionCard(title: "주변 활동") {
        Text("이 조직에서 10km 안, 가까운 순")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
        ForEach(Array(feed.lines.enumerated()), id: \.element.id) { index, line in
          if index > 0 { DearbyCardRowDivider() }
          NavigationLink(value: ActivityDestination(line.activity)) {
            ActivityRow(
              activity: line.activity, style: .countdown,
              distance: line.distanceKm.map(RegionLabels.distance))
          }
          .dearbyCardRowLink()
        }
        NavigationLink(
          value: NearbyActivitiesDestination(
            organizationID: organizationID, organizationName: organizationName)
        ) {
          Text("모두")
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(.mintForeground))
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .accessibilityLabel("주변 활동 모두 보기")
      }
    }
  }
}

/// 조직 주변 활동의 전체 목록: 반경 3 · 10 · 30km 칩(처음 10km)과 줄마다 거리, 가까운 순, 끝에서 이어 받기
struct NearbyActivitiesView: View {
  @Environment(SessionStore.self) private var session
  @State private var feed: DiscoverFeedStore
  @State private var radius = RegionLabels.defaultRadius
  @State private var toast: ToastMessage?
  private let organizationID: String
  private let organizationName: String

  init(destination: NearbyActivitiesDestination) {
    organizationID = destination.organizationID
    organizationName = destination.organizationName
    _feed = State(
      initialValue: .nearOrganization(
        id: destination.organizationID, radius: RegionLabels.defaultRadius, pageSize: 20))
  }

  var body: some View {
    List {
      Group {
        Section {
          RegionChipRow(
            label: "반경",
            items: RegionLabels.radii.map {
              .init(value: $0, title: "\($0)km", spoken: "반경 \($0)킬로미터")
            },
            selected: radius
          ) { next in
            radius = next
            Task {
              await feed.select(
                locationQuery: DiscoverFeedStore.nearOrganizationQuery(
                  id: organizationID, radius: next), using: session)
            }
          }
        }
        RegionLineSections(
          feed: feed, title: "주변 활동", sub: "반경 \(radius)km, 가까운 순",
          emptyHint: "반경을 넓혀 보세요",
          widenTitle: RegionLabels.widerRadius(than: radius).map { "반경 \($0)km로 넓히기" },
          onWiden: {
            guard let wider = RegionLabels.widerRadius(than: radius) else { return }
            radius = wider
            Task {
              await feed.select(
                locationQuery: DiscoverFeedStore.nearOrganizationQuery(
                  id: organizationID, radius: wider), using: session)
            }
          }, toast: $toast)
      }
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("\(organizationName) 주변 활동")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .refreshable { await feed.refresh(using: session) }
    .task { await feed.loadIfNeeded(using: session) }
  }
}
