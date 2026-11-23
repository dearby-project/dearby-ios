import SwiftUI

/// "지역으로 찾기" 목록 화면(계약 02 "지역으로 찾기", 서버 region-field.md "지역 색인"): 위에 필터 칩(내 주변 · 온라인 · 시 · 도, 하나만 고른다),
/// 시 · 도면 시 · 군 · 구 칩("전체" 포함), 내 주변이면 반경 3 · 10 · 30km 칩(처음 10km)이 있고, 아래에 조건에 맞는 활동이 줄마다 온다.
/// 내 주변이면 가까운 순이고 줄마다 거리를 보인다. 위치는 "내 주변"을 누를 때 처음 묻고(사용 중 권한) 한 번만 받아
/// 소수 셋째 자리로 줄여 보내며 저장하지 않는다(화면을 닫으면 사라진다). 고른 조건은 기억하지 않는다
struct RegionFilterView: View {
  /// 위치를 얻는 동안과 얻은 뒤
  private enum LocationState: Equatable {
    case idle
    case locating
    case ready(near: String)
    case denied
    case failed
  }

  @Environment(SessionStore.self) private var session
  @Environment(\.openURL) private var openURL

  let regions: RegionStore
  @State private var choice: RegionChoice
  /// 고른 시 · 군 · 구 코드. nil이면 "전체"
  @State private var city: String?
  @State private var radius = RegionLabels.defaultRadius
  @State private var location = LocationState.idle
  @State private var feed = DiscoverFeedStore()
  @State private var locator = OneShotLocation()
  @State private var toast: ToastMessage?

  init(initial: RegionChoice, regions: RegionStore) {
    self.regions = regions
    _choice = State(initialValue: initial)
  }

  var body: some View {
    List {
      Group {
        Section {
          RegionChipRow(items: filterItems, selected: choice) { select($0) }
        }
        if case .province(let code) = choice, let region = regions.region(code: code),
          !region.cities.isEmpty
        {
          Section {
            RegionChipRow(
              label: "시 · 군 · 구", items: cityItems(region), selected: city ?? Self.allCities
            ) {
              city = $0 == Self.allCities ? nil : $0
              reload()
            }
          }
        }
        if choice == .nearby, case .ready = location {
          Section {
            RegionChipRow(label: "반경", items: radiusItems, selected: radius) {
              radius = $0
              reload()
            }
          }
        }
        content
      }
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("지역으로 찾기")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .refreshable { await feed.refresh(using: session) }
    .task {
      await regions.loadIfNeeded(using: session)
      await start()
    }
  }

  // MARK: 내용

  @ViewBuilder
  private var content: some View {
    if choice == .nearby, !isReady {
      switch location {
      case .idle: gate
      case .locating:
        Section {
          ForEach(0..<3, id: \.self) { index in
            ActivityRowPlaceholder(announcesLoading: false).listRowInsets(.dearbyRow)
          }
          .accessibilityHidden(true)
          Text("내 위치를 확인하고 있어요")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)
        }
      default:
        unavailable
      }
    } else {
      RegionLineSections(
        feed: feed, title: listTitle, sub: listSub,
        emptyHint: "위에서 다른 조건을 골라 보세요",
        widenTitle: choice == .nearby
          ? RegionLabels.widerRadius(than: radius).map { "반경 \($0)km로 넓히기" } : nil,
        onWiden: {
          if let wider = RegionLabels.widerRadius(than: radius) {
            radius = wider
            reload()
          }
        },
        toast: $toast)
    }
  }

  private var listTitle: String {
    switch choice {
    case .nearby: "내 주변 활동"
    case .online: "온라인 활동"
    case .province(let code): "\(city ?? code) 활동"
    }
  }

  private var listSub: String {
    choice == .nearby ? "반경 \(radius)km, 가까운 순" : "모집 중, 모집 예정, 지난 시리즈 순"
  }

  private var isReady: Bool {
    if case .ready = location { true } else { false }
  }

  /// 위치를 묻기 전: 누르면 그때 권한을 묻는다
  private var gate: some View {
    Section {
      DearbyEmptyLine(text: "내 주변 활동을 찾아 드려요", systemImage: "location")
      Text("찾는 동안만 기기의 위치를 쓰고, 저장하지 않아요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
      Button("내 위치로 찾기") { Task { await locate() } }
        .buttonStyle(.dearby(.primary, size: .small))
        .frame(maxWidth: .infinity)
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
    }
  }

  /// 위치를 쓸 수 없을 때: 오류로 막지 않고 설정으로 가는 길과 시 · 도 칩으로 찾는 길을 안내한다
  private var unavailable: some View {
    Section {
      DearbyEmptyLine(text: "위치를 쓸 수 없어요", systemImage: "location.slash")
      Text(
        location == .denied
          ? "설정에서 위치를 허용하면 내 주변 활동을 볼 수 있어요. 위의 시 · 도 칩으로도 찾을 수 있어요"
          : "지금은 위치를 가져오지 못했어요. 다시 시도하거나 위의 시 · 도 칩으로 찾아 보세요"
      )
      .dearbyText(.caption)
      .foregroundStyle(Color(.textSecondary))
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity)
      .listRowSeparator(.hidden)
      HStack(spacing: 8) {
        if location == .denied {
          Button("설정 열기") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
          }
          .buttonStyle(.dearby(.primary, size: .small))
        } else {
          Button("다시 시도") { Task { await locate() } }
            .buttonStyle(.dearby(.primary, size: .small))
        }
      }
      .frame(maxWidth: .infinity)
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden)
    }
  }

  // MARK: 칩

  private static let allCities = ""

  private var filterItems: [RegionChipRow<RegionChoice>.Item] {
    var items: [RegionChipRow<RegionChoice>.Item] = [
      .init(value: .nearby, title: "내 주변"),
      .init(value: .online, title: "온라인"),
    ]
    items += regions.provinces.map {
      .init(
        value: .province($0.code), title: $0.code, spoken: "\($0.code), 활동 \($0.activityCount)개")
    }
    return items
  }

  private func cityItems(_ region: Region) -> [RegionChipRow<String>.Item] {
    [.init(value: Self.allCities, title: "전체", spoken: "\(region.code) 전체")]
      + region.cities.map {
        .init(value: $0.code, title: $0.name, spoken: "\($0.name), 활동 \($0.activityCount)개")
      }
  }

  private var radiusItems: [RegionChipRow<Int>.Item] {
    RegionLabels.radii.map {
      .init(value: $0, title: "\($0)km", spoken: "반경 \($0)킬로미터")
    }
  }

  // MARK: 동작

  private func select(_ next: RegionChoice) {
    guard next != choice else { return }
    choice = next
    city = nil
    Task { await start() }
  }

  private func reload() {
    Task { await apply() }
  }

  /// 고른 조건으로 처음 받는다. 내 주변이면 위치부터 얻는다
  private func start() async {
    // 내 주변은 위치를 묻기 전 안내(`gate`)에서 단추를 눌러야 권한을 묻는다
    if choice != .nearby || isReady { await apply() }
  }

  private func locate() async {
    guard location != .locating else { return }
    location = .locating
    switch await locator.request() {
    case .located(let near): location = .ready(near: near)
    case .denied: location = .denied
    case .failed: location = .failed
    }
    // 위치를 기다리는 사이 다른 조건을 골랐으면 그 조건대로 둔다
    if choice == .nearby { await apply() }
  }

  private func apply() async {
    var query: [URLQueryItem] = []
    switch choice {
    case .nearby:
      guard case .ready(let near) = location else { return }
      query = [
        URLQueryItem(name: "near", value: near),
        URLQueryItem(name: "radiusKm", value: String(radius)),
        URLQueryItem(name: "sort", value: "distance"),
      ]
    case .online:
      query = [URLQueryItem(name: "online", value: "true")]
    case .province(let code):
      query = [URLQueryItem(name: "region", value: city ?? code)]
    }
    await feed.select(locationQuery: query, using: session)
  }
}
