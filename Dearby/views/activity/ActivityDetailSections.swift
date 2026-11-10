import SwiftUI

/// 활동 상세 응답이 오면 머리 아래에 붙는 묶음들(시안 ③ ④): 일정 → 자격 → 장소 → 주최 → 구분 → 참여비 · 혜택.
/// 서버에 칸이 없는 소개 글은 그리지 않는다. 값이 없는 묶음은 통째로 그리지 않는다.
/// 구분은 묶음과 항목 이름을 나열만 하고, 항목이 덮어쓰는 칸(장소 · 자격 · 참여비 · 혜택 · 활동 기간 · 대신당하는 기본 일정)은
/// 값 대신 `〈묶음〉을 선택하면 볼 수 있어요`를 보인다(서버 표시 규칙, `ActivityChoices`).
/// 덮어쓰기가 없는 칸은 기본값 그대로다. 고르기 · 해석 · 지도 · 캘린더 · 겹침 확인은 활동 상세 이슈 #19
struct ActivityDetailSections: View {
  let activity: Activity
  let today: CalendarDay

  var body: some View {
    scheduleSection
    let eligibilityPending = ActivityChoices.groupsChanging(activity, .eligibility)
    if !activity.eligibility.isEmpty || !eligibilityPending.isEmpty {
      Section {
        if eligibilityPending.isEmpty {
          ForEach(Array(activity.eligibility.enumerated()), id: \.offset) { _, line in
            Text(line).font(.dearby(.body)).foregroundStyle(Color(.textPrimary))
          }
        } else {
          pendingText(eligibilityPending)
        }
      } header: {
        sectionHeader("자격")
      }
      .listRowInsets(.dearbyRow)
    }
    placeSection
    hostSection
    if !activity.trackGroups.isEmpty {
      Section {
        ForEach(activity.trackGroups) { group in
          VStack(alignment: .leading, spacing: 2) {
            Text(group.name)
              .font(.dearby(.controlLabel))
              .foregroundStyle(Color(.textPrimary))
            Text(group.tracks.map(\.name).joined(separator: " · "))
              .font(.dearby(.body))
              .foregroundStyle(Color(.textSecondary))
          }
          .accessibilityElement(children: .combine)
        }
      } header: {
        sectionHeader("구분")
      }
      .listRowInsets(.dearbyRow)
    }
    costSection
  }

  // MARK: 일정

  private struct Point: Identifiable {
    let id: String
    let title: String
    let when: String?
  }

  /// 선발 과정: 모집 기간 점 → 선발 일정. 활동 일정: 활동 기간 점 → 활동 일정(서버 순서 그대로).
  /// 항목이 대신하는 기본 일정과 항목이 활동 기간을 덮어쓰면 날짜 대신 어떤 묶음을 골라야 보이는지 안내하고,
  /// 더하는 일정을 가진 항목이 있으면 카드 아래에 안내를 단다(기본 일정이 없으면 일정을 볼 수 있다는, 있으면 더 있다는 안내)
  @ViewBuilder
  private var scheduleSection: some View {
    let selection =
      recruitmentPoint
      + activity.schedules.filter { $0.phase == .selection }.map(point)
    let activityPoints =
      periodPoint
      + activity.schedules.filter { $0.phase != .selection }.map(point)
    let adding = ActivityChoices.groupsAdding(activity)
    if !selection.isEmpty || !activityPoints.isEmpty || !adding.isEmpty {
      Section {
        pointGroup("선발 과정", selection)
        pointGroup("활동 일정", activityPoints)
        if !adding.isEmpty {
          pendingText(
            adding,
            what: activity.schedules.isEmpty ? "일정을 볼 수 있어요" : "더 볼 수 있는 일정이 있어요")
        }
      } header: {
        sectionHeader("일정")
      }
      .listRowInsets(.dearbyRow)
    }
  }

  private var recruitmentPoint: [Point] {
    guard let point = ActivityLabels.recruitmentPoint(activity.recruitment, today: today) else {
      return []
    }
    return [Point(id: "recruitment", title: point.title, when: point.when)]
  }

  private var periodPoint: [Point] {
    let pending = ActivityChoices.groupsChanging(activity, .period)
    if !pending.isEmpty {
      return [Point(id: "period", title: "활동 기간", when: ActivityChoices.chooseText(pending))]
    }
    guard let when = ActivityLabels.headPeriod(activity.period, today: today) else { return [] }
    return [Point(id: "period", title: "활동 기간", when: when)]
  }

  private func point(_ schedule: ActivitySchedule) -> Point {
    let replacing = ActivityChoices.groupsReplacing(activity, scheduleID: schedule.id)
    return Point(
      id: schedule.id, title: schedule.title,
      when: replacing.isEmpty
        ? ActivityLabels.scheduleWhen(schedule, today: today)
        : ActivityChoices.chooseText(replacing, what: "볼 수 있는 일정이에요"))
  }

  /// 고르기 전의 안내 한 줄
  private func pendingText(_ names: [String], what: String = "볼 수 있어요") -> some View {
    Text(ActivityChoices.chooseText(names, what: what))
      .font(.dearby(.caption))
      .foregroundStyle(Color(.textSecondary))
  }

  @ViewBuilder
  private func pointGroup(_ title: String, _ points: [Point]) -> some View {
    if !points.isEmpty {
      Text(title)
        .font(.dearby(.innerTitle))
        .foregroundStyle(Color(.textPrimary))
        .accessibilityAddTraits(.isHeader)
        .listRowSeparator(.hidden, edges: .bottom)
      ForEach(points) { point in
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Circle()
            .fill(Color.accentColor)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 2) {
            Text(point.title).font(.dearby(.body)).foregroundStyle(Color(.textPrimary))
            if let when = point.when {
              Text(when).font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
            }
          }
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  // MARK: 장소 · 주최 · 참여비

  @ViewBuilder
  private var placeSection: some View {
    let name = ActivityLabels.nonEmpty(activity.place?.name)
    let address = ActivityLabels.nonEmpty(activity.place?.address)
    let short = ActivityLabels.nonEmpty(activity.place?.short)
    let pending = ActivityChoices.groupsChanging(activity, .place)
    if name != nil || address != nil || short != nil || !pending.isEmpty {
      Section {
        if pending.isEmpty {
          VStack(alignment: .leading, spacing: 2) {
            Text(name ?? address ?? short ?? "")
              .font(.dearby(.innerTitle))
              .foregroundStyle(Color(.textPrimary))
            if name != nil, let address {
              Text(address).font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
            }
          }
          .accessibilityElement(children: .combine)
        } else {
          pendingText(pending)
        }
      } header: {
        sectionHeader("장소")
      }
      .listRowInsets(.dearbyRow)
    }
  }

  /// 주최: 프로그램과 조직, 공식 안내 링크(활동의 공식 안내, 없으면 프로그램의 공식 사이트)
  private var hostSection: some View {
    Section {
      HStack(spacing: 12) {
        ProgramThumbnail(program: activity.program, size: 44)
        VStack(alignment: .leading, spacing: 2) {
          Text(activity.program.name)
            .font(.dearby(.innerTitle))
            .foregroundStyle(Color(.textPrimary))
          Text(activity.program.organization.name)
            .font(.dearby(.caption))
            .foregroundStyle(Color(.textSecondary))
        }
      }
      .accessibilityElement(children: .combine)
      if let url = URL.web(activity.officialUrl) ?? URL.web(activity.program.websiteUrl) {
        Link(destination: url) {
          HStack {
            Text("공식 안내 보기").font(.dearby(.controlLabel))
            Text(Self.displayHost(url))
              .font(.dearby(.caption))
              .foregroundStyle(Color(.textSecondary))
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
              .font(.footnote.weight(.semibold))
              .foregroundStyle(Color(.textSecondary))
              .accessibilityHidden(true)
          }
          .contentShape(.rect)
          .accessibilityElement(children: .combine)
        }
        .foregroundStyle(Color(.textPrimary))
      }
    } header: {
      sectionHeader("주최")
    }
    .listRowInsets(.dearbyRow)
  }

  /// 링크 줄에 보이는 호스트(앞의 `www.`만 뗀다)
  private static func displayHost(_ url: URL) -> String {
    let host = url.host() ?? ""
    return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
  }

  @ViewBuilder
  private var costSection: some View {
    let fee = ActivityLabels.nonEmpty(activity.fee)
    let feePending = ActivityChoices.groupsChanging(activity, .fee)
    let benefitsPending = ActivityChoices.groupsChanging(activity, .benefits)
    let showsFee = fee != nil || !feePending.isEmpty
    let showsBenefits = !activity.benefits.isEmpty || !benefitsPending.isEmpty
    if showsFee || showsBenefits {
      Section {
        if showsFee {
          labeled("참여비", fee ?? "", pending: feePending)
        }
        if showsBenefits {
          labeled("혜택", activity.benefits.joined(separator: " · "), pending: benefitsPending)
        }
      } header: {
        sectionHeader("참여비 · 혜택")
      }
      .listRowInsets(.dearbyRow)
    }
  }

  /// 이름 + 값. 구분이 바꾸는 칸이면 값 대신 고르기 안내
  private func labeled(_ label: String, _ value: String, pending: [String]) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label)
        .font(.dearby(.controlLabel))
        .foregroundStyle(Color(.textPrimary))
      if pending.isEmpty {
        Text(value)
          .font(.dearby(.body))
          .foregroundStyle(Color(.textSecondary))
      } else {
        pendingText(pending)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func sectionHeader(_ title: String) -> some View {
    Text(title)
      .font(.dearby(.headline))
      .foregroundStyle(Color(.textPrimary))
      .textCase(nil)
  }
}
