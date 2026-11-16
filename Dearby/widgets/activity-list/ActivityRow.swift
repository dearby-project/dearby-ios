import SwiftUI

/// 활동 목록 행의 틀(시안 ① "행은 하나"): 왼쪽 열은 종류 라벨 → 64 썸네일 → (내 활동이면) 상태 글리프 줄(`DearbyStateGlyph`),
/// 글 열은 조직 · 프로그램 줄 → 활동 이름 → 부르는 쪽이 정하는 줄들. 누르는 동작과 화면 읽기는 부르는 쪽이 붙인다
struct ActivityRowFrame<Lines: View>: View {
  let program: Program
  let name: String
  var glyph: DearbyStateGlyph?
  @ViewBuilder let lines: Lines

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 6) {
        ProgramKindLabel(kind: program.kind)
        ProgramThumbnail(program: program, size: 64)
        if let glyph { glyph }
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 3) {
        Text(ActivityLabels.hostLine(program))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
        Text(name)
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
          .padding(.bottom, 2)
        lines
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// 활동 목록의 행 하나(공개 목록 · 프로그램 화면): 글 열은 모집 줄 → 장소 줄 → 구분 줄(묶음마다 한 줄). 날짜는 소제목에 있어 모집 줄은 시각만 쓴다.
/// 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다. 화면 읽기에는 한 덩어리로 읽는다(제목 → 모집 → 장소 → 구분 → 조직 → 종류).
/// 내 활동 행은 `MyActivityRow`가 맡는다
struct ActivityRow: View {
  /// 지난 활동 묶음의 행은 모집 줄 · 장소 줄 · 구분 줄 없이 `활동 종료` 줄만 둔다(시안 ⑥)
  enum Style {
    case recruiting
    /// 날짜 소제목이 없는 목록(홈 · 발견 · 전체 목록 · 검색 결과): 모집 줄 대신 남은 날을 쓴다(`모집 마감 D-3`, `모집 시작 12월 1일 (화) D-15`).
    /// 모집이 끝난 활동은 지난 활동 모양이 된다
    case countdown(now: Date)
    case past(today: CalendarDay)
  }

  let activity: ActivitySummary
  var style = Style.recruiting

  var body: some View {
    ActivityRowFrame(program: activity.program, name: activity.name) {
      switch style {
      case .recruiting:
        if let recruitment = ActivityLabels.rowRecruitment(activity) {
          DearbyMetaLine(systemImage: "calendar", value: recruitment)
        }
        placeAndTracks
      case .countdown(let now):
        if let schedule = ActivityLabels.rowSchedule(activity, now: now) {
          DearbyMetaLine(
            systemImage: "calendar", label: schedule.label, value: schedule.date ?? "",
            accent: schedule.remaining)
          placeAndTracks
        } else if let end = ActivityLabels.pastEndLine(
          activity, today: CalendarDay.today(now: now))
        {
          DearbyMetaLine(systemImage: "calendar", value: end)
        }
      case .past(let today):
        if let end = ActivityLabels.pastEndLine(activity, today: today) {
          DearbyMetaLine(systemImage: "calendar", value: end)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }
}

extension ActivityRow {
  @ViewBuilder
  fileprivate var placeAndTracks: some View {
    if let place = ActivityLabels.rowPlace(activity) {
      DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
    }
    ForEach(ActivityLabels.rowTrackLines(activity)) { line in
      DearbyMetaLine(systemImage: line.symbol, label: line.name, value: line.values)
    }
  }

  fileprivate var spoken: String {
    switch style {
    case .recruiting: ActivityLabels.rowSpoken(activity)
    case .countdown(let now):
      if let schedule = ActivityLabels.rowSchedule(activity, now: now) {
        ActivityLabels.rowSpoken(activity, schedule: schedule)
      } else {
        ActivityLabels.pastRowSpoken(activity, today: CalendarDay.today(now: now))
      }
    case .past(let today): ActivityLabels.pastRowSpoken(activity, today: today)
    }
  }
}

/// 불러오는 동안의 자리 표시 행: 행 모양대로 옅은 청록(`TealSoft`) 막대를 놓는다(시스템 `redacted`의 회색 막대를 쓰지 않는다)
struct ActivityRowPlaceholder: View {
  /// 불러오는 동안 화면 읽기에 한 번만 알린다(첫 행에만 켠다). 나머지 행은 읽지 않는다
  var announcesLoading = false

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(alignment: .leading, spacing: 6) {
        bar(width: 28, height: 11)
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(Color(.tealSoft))
          .frame(width: 64, height: 64)
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 9) {
        bar(width: 130, height: 13)
        bar(width: 200, height: 17)
        bar(width: 120, height: 13)
        bar(width: 96, height: 13)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityHidden(!announcesLoading)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(announcesLoading ? "불러오는 중" : "")
  }

  private func bar(width: CGFloat, height: CGFloat) -> some View {
    RoundedRectangle(cornerRadius: 4, style: .continuous)
      .fill(Color(.tealSoft))
      .frame(width: width, height: height)
  }
}
