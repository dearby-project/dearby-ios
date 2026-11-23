import SwiftUI

/// 활동 상세 응답이 오면 머리 아래에 붙는 묶음들(시안 ③ ④): 일정 → 자격 → 장소 → 주최 → 구분 → 참여비 · 혜택.
/// 서버에 칸이 없는 소개 글은 그리지 않는다. 값이 없는 묶음은 통째로 그리지 않는다.
/// 값은 고른 구분으로 해석한 것(`resolved`)이고, 남은 묶음이 있는 칸(장소 · 자격의 필수와 우대 · 참여비 · 혜택 · 활동 기간 · 대신당하는 기본 일정)은
/// 값 대신 `〈묶음〉을 선택하면 볼 수 있어요`와 `선택하기 ›`(구분 고르기 메뉴)를 보인다(서버 표시 규칙, `ActivityChoices`, 시안 ③-f ③-g ③-h).
/// 겹침 확인은 일정 카드의 `내 캘린더와 겹치는지 보기`(`CalendarOverlapRow`). 장소의 지도(`PlaceMapBlock`)는 장소 묶음 안에 붙는다. 캘린더는 활동 상세 이슈 #19의 다음 차례
struct ActivityDetailSections: View {
  let activity: Activity
  let resolved: ResolvedActivity
  let picker: ActivityTrackPicker
  let today: CalendarDay
  /// 타임라인(선발 과정 · 일정 카드)을 받지 못했을 때만 이 묶음의 일정을 그린다
  var showsSchedule = true
  /// 일정마다 다른 장소를 모으는 활동의 일정(고른 구분으로 해석한 활동 일정). 받지 못했으면 빈 목록
  var schedules: [ActivitySchedule] = []
  /// 장소 목록에서 누른 장소(그 장소의 일정 시트)
  @State private var openedGroup: SchedulePlaceGroup?

  var body: some View {
    if showsSchedule { scheduleSection }
    eligibilitySection
    placeSection
    hostSection
    trackSection
    costSection
  }

  private var chosen: Set<String> { picker.chosen }

  // MARK: 일정

  private struct Point: Identifiable {
    let id: String
    let title: String
    let when: String?
    /// 남은 묶음을 골라야 보이는 자리(`선택하기 ›`를 단다)
    var isPending = false
  }

  /// 선발 과정: 모집 기간 점 → 선발 일정. 활동 일정: 활동 기간 점 → 활동 일정(해석된 순서 그대로).
  /// 남은 묶음이 있는 기본 일정 자리와 활동 기간은 날짜 대신 어떤 묶음을 골라야 보이는지 안내하고,
  /// 더하는 일정을 가진 묶음을 고르지 않았으면 카드 아래에 안내를 단다. 일정이 하나도 없으면 모집 점만 남긴다(시안 ③-h)
  @ViewBuilder
  private var scheduleSection: some View {
    let rows = ActivityChoices.scheduleRows(activity, chosen: chosen)
    let adding = ActivityChoices.groupsAdding(activity, chosen: chosen)
    let onlyRecruitment = rows.isEmpty && !adding.isEmpty
    let selection =
      recruitmentPoint + rows.filter { $0.schedule.phase == .selection }.map(point)
    let activityPoints =
      onlyRecruitment
      ? [] : periodPoint + rows.filter { $0.schedule.phase != .selection }.map(point)
    if !selection.isEmpty || !activityPoints.isEmpty || !adding.isEmpty {
      DearbyListCard(title: "일정") {
        pointGroup("선발 과정", selection)
        pointGroup("활동 일정", activityPoints)
        if !adding.isEmpty {
          pendingRow(adding, what: rows.isEmpty ? "일정을 볼 수 있어요" : "더 볼 수 있는 일정이 있어요")
        }
      }
    }
  }

  private var recruitmentPoint: [Point] {
    guard let point = ActivityLabels.recruitmentPoint(activity.recruitment, today: today) else {
      return []
    }
    return [Point(id: "recruitment", title: point.title, when: point.when)]
  }

  private var periodPoint: [Point] {
    let pending = ActivityChoices.groupsChanging(activity, .period, chosen: chosen)
    if !pending.isEmpty {
      return [
        Point(
          id: "period", title: "활동 기간", when: ActivityChoices.chooseText(pending),
          isPending: true)
      ]
    }
    guard let when = ActivityLabels.headPeriod(resolved.period, today: today) else { return [] }
    return [Point(id: "period", title: "활동 기간", when: when)]
  }

  private func point(_ row: ActivityChoices.ScheduleRow) -> Point {
    switch row {
    case .pending(let schedule, let groups):
      return Point(
        id: schedule.id, title: schedule.title,
        when: ActivityChoices.chooseText(groups, what: "볼 수 있는 일정이에요"), isPending: true)
    case .shown(let schedule):
      let parts =
        [ActivityLabels.scheduleWhen(schedule, today: today)].compactMap(\.self)
        + ActivityLabels.schedulePlace(schedule)
      return Point(
        id: schedule.id, title: schedule.title,
        when: parts.isEmpty ? nil : parts.joined(separator: " · "))
    }
  }

  @ViewBuilder
  private func pointGroup(_ title: String, _ points: [Point]) -> some View {
    if !points.isEmpty {
      subtitle(title)
      ForEach(points) { point in
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Circle()
            .fill(Color.accentColor)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 2) {
            Text(point.title).dearbyText(.body).foregroundStyle(Color(.textPrimary))
            if let when = point.when {
              HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(when).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
                if point.isPending { ActivityTrackChooseButton(picker: picker) }
              }
            }
          }
        }
        .accessibilityElement(children: point.isPending ? .contain : .combine)
      }
    }
  }

  // MARK: 자격

  /// 필수와 우대를 나눠 보인다(서버 "자격: 필수와 우대", 시안에 우대 표현이 없어 추천안): 우대가 있을 때만 `필수` · `우대` 소제목을 달고,
  /// 한쪽이 비면 그쪽은 소제목째 뺀다. 둘 다 비면 카드가 없다. 남은 묶음은 둘을 따로 센다
  @ViewBuilder
  private var eligibilitySection: some View {
    let requiredPending = ActivityChoices.groupsChanging(activity, .eligibility, chosen: chosen)
    let preferredPending = ActivityChoices.groupsChanging(
      activity, .preferredEligibility, chosen: chosen)
    let showsRequired = !resolved.eligibility.isEmpty || !requiredPending.isEmpty
    let showsPreferred = !resolved.preferredEligibility.isEmpty || !preferredPending.isEmpty
    if showsRequired || showsPreferred {
      DearbyListCard(title: "자격") {
        if showsRequired {
          if showsPreferred { subtitle("필수") }
          lines(resolved.eligibility, pending: requiredPending)
        }
        if showsPreferred {
          subtitle("우대")
          lines(resolved.preferredEligibility, pending: preferredPending)
        }
      }
    }
  }

  @ViewBuilder
  private func lines(_ lines: [String], pending: [String]) -> some View {
    if pending.isEmpty {
      ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
        Text(line).dearbyText(.body).foregroundStyle(Color(.textPrimary))
      }
    } else {
      pendingRow(pending)
    }
  }

  // MARK: 장소 · 주최

  @ViewBuilder
  private var placeSection: some View {
    let name = ActivityLabels.nonEmpty(resolved.place?.name)
    let address = ActivityLabels.nonEmpty(resolved.place?.address)
    let short = ActivityLabels.nonEmpty(resolved.place?.short)
    let pending = ActivityChoices.groupsChanging(activity, .place, chosen: chosen)
    // 장소를 덮어쓰는 구분을 아직 고르지 않았으면 일정이 물려받을 활동 장소를 몰라 일정별 장소는 보이지 않는다
    let groups =
      pending.isEmpty
      ? SchedulePlaces.groups(schedules, activityPlace: resolved.place, today: today) : []
    let varies = groups.count >= 2
    if name != nil || address != nil || short != nil || !pending.isEmpty || varies {
      DearbyListCard(title: "장소") {
        if pending.isEmpty {
          if name != nil || address != nil || short != nil {
            VStack(alignment: .leading, spacing: 2) {
              Text(name ?? address ?? short ?? "")
                .dearbyText(.innerTitle)
                .foregroundStyle(Color(.textPrimary))
              if name != nil, let detail = address ?? short {
                Text(detail).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
              }
            }
            .accessibilityElement(children: .combine)
            if let target = resolved.place?.mapTarget {
              PlaceMapBlock(target: target)
            }
          }
          if varies { variesList(groups) }
        } else {
          pendingRow(pending, what: "장소를 볼 수 있어요")
        }
      }
      .sheet(item: $openedGroup) { PlaceSchedulesSheet(group: $0) }
    }
  }

  /// 일정마다 장소가 다를 때: `일정마다 장소가 달라요`와 장소 목록(이름 · 그 장소의 일정 수). 장소를 누르면 그 장소의 시트
  private func variesList(_ groups: [SchedulePlaceGroup]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("일정마다 장소가 달라요")
        .dearbyText(.controlLabel)
        .foregroundStyle(Color(.textPrimary))
        .padding(.top, 4)
        .accessibilityAddTraits(.isHeader)
      ForEach(groups) { group in
        let name = SchedulePlaces.name(group.place) ?? ""
        Button {
          openedGroup = group
        } label: {
          HStack(spacing: 8) {
            Text(name)
              .dearbyText(.body)
              .foregroundStyle(Color(.textPrimary))
              .multilineTextAlignment(.leading)
              .frame(maxWidth: .infinity, alignment: .leading)
            Text("일정 \(group.count)개")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
            DearbyChevron()
          }
          .frame(minHeight: 44)
          .contentShape(.rect)
        }
        .buttonStyle(.dearbyPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), 일정 \(group.count)개")
        .accessibilityAddTraits(.isButton)
      }
    }
  }

  /// 주최: 프로그램과 조직(누르면 프로그램 화면), 공식 안내 링크(활동의 공식 안내, 없으면 프로그램의 공식 사이트)
  private var hostSection: some View {
    DearbyListCard(title: "주최") {
      NavigationLink(value: ProgramDestination(activity.program)) {
        HStack(spacing: 12) {
          ProgramThumbnail(program: activity.program, size: 44)
          VStack(alignment: .leading, spacing: 2) {
            Text(activity.program.name)
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
            if let hostName = activity.program.hostName {
              Text(hostName)
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
            }
          }
        }
        .accessibilityElement(children: .combine)
      }
      .accessibilityHint("프로그램 화면 열기")
      if let url = URL.web(activity.officialUrl) ?? URL.web(activity.program.websiteUrl) {
        DearbyLinkRow(title: "공식 안내 보기", url: url)
      }
    }
  }

  // MARK: 구분

  /// 구분 카드(시안 ③ ③-c ③-g): 묶음이 하나면 그 이름이 카드 제목, 둘 이상이면 `구분` 아래 묶음마다 소제목.
  /// 고르지 않은 묶음은 항목 칩, 고른 묶음은 고른 값 한 줄(카드에서 다시 고르지 않는다).
  /// 정원을 둔 트랙은 이름 뒤에 `· 정원 30명`(서버 activity.md "트랙 설정")
  @ViewBuilder
  private var trackSection: some View {
    let groups = activity.trackGroups
    if !groups.isEmpty {
      DearbyListCard(title: groups.count == 1 ? groups[0].name : "구분") {
        ForEach(groups) { group in
          let picked = group.tracks.first { chosen.contains($0.id) }
          if let picked {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
              if groups.count > 1 { groupLabel(group) }
              Text(Self.trackName(picked)).dearbyText(.body).foregroundStyle(Color(.textPrimary))
            }
            .accessibilityElement(children: .combine)
          } else {
            VStack(alignment: .leading, spacing: 8) {
              if groups.count > 1 { groupLabel(group) }
              DearbyTagChips(names: group.tracks.map(Self.trackName))
            }
            .accessibilityElement(children: .combine)
          }
        }
      }
    }
  }

  private static func trackName(_ track: ActivityTrack) -> String {
    ActivityTimelineLabels.capacityText(track.capacity).map { "\(track.name) · \($0)" }
      ?? track.name
  }

  private func groupLabel(_ group: ActivityTrackGroup<ActivityTrack>) -> some View {
    Label(group.name, systemImage: ActivityLabels.trackSymbol(group.icon))
      .dearbyText(.controlLabel)
      .foregroundStyle(Color(.textPrimary))
  }

  // MARK: 참여비 · 혜택

  @ViewBuilder
  private var costSection: some View {
    let fee = ActivityLabels.nonEmpty(resolved.fee)
    let feePending = ActivityChoices.groupsChanging(activity, .fee, chosen: chosen)
    let benefitsPending = ActivityChoices.groupsChanging(activity, .benefits, chosen: chosen)
    let showsFee = fee != nil || !feePending.isEmpty
    let showsBenefits = !resolved.benefits.isEmpty || !benefitsPending.isEmpty
    if showsFee || showsBenefits {
      DearbyListCard(title: "참여비 · 혜택") {
        if showsFee {
          labeled("참여비", fee ?? "", pending: feePending)
        }
        if showsBenefits {
          labeled("혜택", resolved.benefits.joined(separator: " · "), pending: benefitsPending)
        }
      }
    }
  }

  /// 이름 + 값. 남은 묶음이 있는 칸이면 값 대신 고르기 안내
  private func labeled(_ label: String, _ value: String, pending: [String]) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label)
        .dearbyText(.controlLabel)
        .foregroundStyle(Color(.textPrimary))
      if pending.isEmpty {
        Text(value)
          .dearbyText(.body)
          .foregroundStyle(Color(.textSecondary))
      } else {
        pendingRow(pending)
      }
    }
    .accessibilityElement(children: pending.isEmpty ? .combine : .contain)
  }

  // MARK: 공통

  /// 고르기 전의 안내 한 줄과 `선택하기 ›`
  private func pendingRow(_ names: [String], what: String = "볼 수 있어요") -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Text(ActivityChoices.chooseText(names, what: what))
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      ActivityTrackChooseButton(picker: picker)
    }
  }

  /// 카드 안 소제목(선발 과정 · 활동 일정 · 필수 · 우대)
  private func subtitle(_ title: String) -> some View {
    Text(title)
      .dearbyText(.innerTitle)
      .foregroundStyle(Color(.textPrimary))
      .accessibilityAddTraits(.isHeader)
      .listRowSeparator(.hidden, edges: .bottom)
  }

  private func sectionHeader(_ title: String) -> some View {
    Text(title)
      .dearbyText(.headline)
      .foregroundStyle(Color(.textPrimary))
      .textCase(nil)
  }
}
