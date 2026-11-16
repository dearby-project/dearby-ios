import SwiftUI

/// 바뀐 일정 · 취소된 일정 · 쉬는 날 한 줄(일정 카드 · 활동 시간표 · 내 시간표 · 홈의 오늘이 함께 쓴다).
/// 제목 옆에 배지(`바뀐 일정` 민트, `취소됨` · `쉬는 날` 선 배지)를 두고, 취소된 회차는 제목과 뒷줄에 줄을 긋고 흐리게 둔다
/// (선발 과정의 탈락 단계와 같은 줄 긋기. 색만으로 전하지 않게 배지 글자가 함께 간다)
struct ScheduleChangeLine: View {
  enum Kind {
    case changed
    case cancelled
    case holiday
  }

  let kind: Kind
  let title: String
  var detail: String?
  /// 어느 활동의 것인지(내 시간표 · 오늘처럼 여러 활동이 섞이는 곳)
  var activityName: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      if let activityName {
        Text(activityName)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(title)
          .dearbyText(.body)
          .foregroundStyle(Color(kind == .cancelled ? .textSecondary : .textPrimary))
          .strikethrough(kind == .cancelled)
          .frame(maxWidth: .infinity, alignment: .leading)
        DearbyBadge(badge, kind: kind == .changed ? .mint : .muted, systemImage: symbol)
      }
      if let detail, !detail.isEmpty {
        Text(detail)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .strikethrough(kind == .cancelled)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      ActivityTimelineLabels.join([activityName, title, badge, detail]))
  }

  private var badge: String {
    switch kind {
    case .changed: ScheduleChangeLabels.changed
    case .cancelled: ScheduleChangeLabels.cancelled
    case .holiday: ScheduleChangeLabels.holiday
    }
  }

  private var symbol: String {
    switch kind {
    case .changed: "arrow.triangle.2.circlepath"
    case .cancelled: "xmark"
    case .holiday: "moon.zzz"
    }
  }
}

extension ScheduleChangeLine {
  /// 반복 일정의 회차 예외 한 줄: `11월 18일 (수) 정규 수업` + 바꾼 시각 · 장소, 취소면 원래 시각에 줄을 긋는다
  init(
    exception: ScheduleException, schedule: ActivitySchedule, today: CalendarDay,
    name: String? = nil, activityName: String? = nil
  ) {
    self.init(
      kind: exception.cancelled ? .cancelled : .changed,
      title:
        "\(exception.date.text(.parenthesized, today: today)) \(ActivityLabels.nonEmpty(exception.title) ?? name ?? schedule.title)",
      detail: exception.cancelled
        ? ScheduleChangeLabels.timeText(nil, schedule: schedule)
        : ScheduleChangeLabels.changedDetail(exception, schedule: schedule),
      activityName: activityName)
  }

  /// 쉬는 날 한 줄: 날짜(기간) · 이름
  init(holiday: ActivityHoliday, today: CalendarDay, activityName: String? = nil) {
    self.init(
      kind: .holiday, title: ScheduleChangeLabels.holidayText(holiday, today: today),
      detail: "이날은 반복 일정이 없어요", activityName: activityName)
  }
}

/// 시간표 칸(내 시간표 · 오늘 카드)의 회차 예외 배지: 취소는 `취소됨`, 이 회차만 고쳤으면 `바뀐 일정`, 보강이면 `보강`
struct TimetableBlockBadges: View {
  let block: TimetableBlock

  var body: some View {
    if block.cancelled {
      DearbyBadge(ScheduleChangeLabels.cancelled, kind: .muted, systemImage: "xmark")
    } else if block.changed {
      DearbyBadge(
        ScheduleChangeLabels.changed, kind: .mint, systemImage: "arrow.triangle.2.circlepath")
    }
    if block.makeup {
      DearbyBadge(ScheduleChangeLabels.makeup, kind: .mint)
    }
  }
}
