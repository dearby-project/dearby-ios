import SwiftUI

/// 칩 한 줄(지역으로 찾기 · 반경 · 시 · 군 · 구). 고른 칩은 청록 채움이고 화면 읽기에는 "선택됨"으로 읽는다.
/// `List` 안에서는 한 줄로 놓이고 가로로 밀린다
struct RegionChipRow<Chip: Hashable>: View {
  struct Item: Identifiable {
    let value: Chip
    let title: String
    /// 화면 읽기 이름(없으면 `title`)
    var spoken: String?
    var id: Chip { value }
  }

  /// 줄 앞의 작은 라벨("시 · 군 · 구", "반경")
  var label: String?
  let items: [Item]
  let selected: Chip?
  let onSelect: (Chip) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let label {
        Text(label)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .padding(.horizontal, DearbyMetrics.screenHorizontal)
          .accessibilityAddTraits(.isHeader)
      }
      chips
    }
    .listRowInsets(EdgeInsets())
    .listRowSeparator(.hidden)
  }

  private var chips: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 8) {
        ForEach(items) { item in
          let isSelected = item.value == selected
          Button(item.title) { onSelect(item.value) }
            .buttonStyle(.dearby(isSelected ? .primary : .mint, size: .small))
            .accessibilityLabel(item.spoken ?? item.title)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
    }
    .scrollIndicators(.hidden)
  }
}

/// 위치 조건으로 거른 활동 줄들(지역으로 찾기 화면 · 조직의 주변 활동 "모두" 목록): 받는 중 · 실패 · 빈 상태 · 줄(거리 포함) · 이어 받기.
/// 줄은 발견의 다른 목록과 같고(`DiscoverLineRow`) 모집 예정이면 "열리면 알림", 지난 시리즈면 "시리즈 팔로우"가 붙는다
struct RegionLineSections: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin

  let feed: DiscoverFeedStore
  let title: String
  let sub: String
  /// 빈 상태의 보조 줄
  var emptyHint = "위에서 다른 조건을 골라 보세요"
  /// 반경을 넓히는 단추(빈 상태에서). 더 넓힐 수 없으면 nil
  var widenTitle: String?
  var onWiden: () -> Void = {}
  @Binding var toast: ToastMessage?
  @State private var changingAlert: String?

  var body: some View {
    switch feed.status {
    case .loaded where feed.lines.isEmpty:
      Section {
        DearbyEmptyLine(text: "이 조건에 맞는 활동이 아직 없어요", systemImage: "tray")
        Text(emptyHint)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: .infinity)
          .listRowSeparator(.hidden)
        if let widenTitle {
          Button(widenTitle, action: onWiden)
            .buttonStyle(.dearby(.mint, size: .small))
            .frame(maxWidth: .infinity)
            .listRowInsets(.dearbyRow)
            .listRowSeparator(.hidden)
        }
      }
    case .loaded:
      DearbySectionTitleRow(title: title, sub: sub)
      Section {
        ForEach(feed.lines) { line in
          let isUpcoming = line.activity.recruitmentStatus == .upcoming
          DiscoverLineRow(
            activity: line.activity,
            alert: isUpcoming ? line.recruitmentAlert ?? false : nil,
            isChangingAlert: changingAlert == line.id,
            distance: line.distanceKm.map(RegionLabels.distance),
            follow: PastSeriesFollow(
              isOn: feed.followedProgramIDs.contains(line.activity.program.id),
              isBusy: feed.busyFollowIDs.contains(line.activity.program.id)
            ) { toggleFollow(line.activity.program.id) }
          ) { toggleAlert(line.id, isOn: line.recruitmentAlert ?? false) }
          .listRowInsets(.dearbyRow)
          .onAppear {
            if line.id == feed.lines.last?.id {
              Task { await feed.loadMore(using: session) }
            }
          }
        }
      }
      DearbyMoreFooter(state: feed.moreState, centered: true) {
        Task { await feed.retryLoadMore(using: session) }
      }
    case .failed:
      Section {
        DearbyFailureRow(message: "활동을 불러오지 못했어요", centered: true) {
          Task { await feed.refresh(using: session) }
        }
      }
    case .idle, .loading:
      DearbySectionTitleRow(title: title, sub: sub)
      Section {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    }
  }

  /// 지난 시리즈의 "시리즈 팔로우"를 걸거나 푼다. 로그아웃 상태면 로그인 시트를 거쳐 이어서 건다
  private func toggleFollow(_ programID: String) {
    let feed = feed
    let session = session
    openLogin {
      Task { @MainActor in
        if let failure = await feed.toggleProgramFollow(programID: programID, using: session) {
          toast = .failure(failure)
        }
      }
    }
  }

  /// "열리면 알림"을 걸거나 푼다. 로그아웃 상태면 로그인 시트를 거쳐 이어서 건다
  private func toggleAlert(_ activityID: String, isOn: Bool) {
    let feed = feed
    let session = session
    openLogin {
      Task { @MainActor in
        changingAlert = activityID
        defer { changingAlert = nil }
        do {
          try await RecruitmentAlert.set(!isOn, activityID: activityID, using: session)
          feed.setAlert(!isOn, activityID: activityID)
          if !isOn { await PushCenter.shared.requestAuthorizationIfNeeded() }
        } catch SessionError.signedOut {
        } catch {
          toast = .failure(RecruitmentAlert.failureMessage(for: error))
        }
      }
    }
  }
}
