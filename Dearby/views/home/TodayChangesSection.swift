import SwiftUI

/// 홈의 "오늘의 변경"(계약 02 "Live 카드"의 "오늘의 변경", 웹 `ChangeNotes`와 같다): Live 카드 아래, 내 활동 줄 위에
/// 오늘 걸친 쉬는 날 줄들(눌리지 않음)과 오늘 취소된 회차 카드들(누르면 활동 상세)을 쌓는다. 둘 다 없으면 자리가 없다
struct TodayChangesSection: View {
  let holidays: [ScheduleChangesStore.HolidayMark]
  let cancelled: [TimetableBlock]

  var body: some View {
    if !holidays.isEmpty || !cancelled.isEmpty {
      let today = CalendarDay.today()
      Section {
        ForEach(holidays) { mark in
          HolidayNote(mark: mark, today: today)
            .listRowInsets(.dearbyRow)
            .listRowSeparator(.hidden)
        }
        ForEach(cancelled, id: \.cancelledKey) { block in
          NavigationLink(value: ActivityDestination(id: block.activityId)) {
            CancelledCard(block: block)
          }
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
        }
      }
    }
  }
}

extension TimetableBlock {
  fileprivate var cancelledKey: String { "\(activityId):\(scheduleId ?? "")" }
}

/// 쉬는 날 한 줄: `쉬는 날` 배지, 활동 이름(굵게), 날짜(여러 날이면 기간) · 이름
private struct HolidayNote: View {
  let mark: ScheduleChangesStore.HolidayMark
  let today: CalendarDay

  private var name: String { mark.activityName ?? "" }
  private var detail: String { ScheduleChangeLabels.holidayText(mark.holiday, today: today) }

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      DearbyBadge(ScheduleChangeLabels.holiday, kind: .muted)
      Text(
        "\(Text(name).fontWeight(.semibold).foregroundStyle(Color(.textPrimary))) \(Text(detail).foregroundStyle(Color(.textSecondary)))"
      )
      .dearbyText(.caption)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      [ScheduleChangeLabels.holiday, name, detail].filter { !$0.isEmpty }.joined(separator: ", "))
  }
}

/// 취소된 회차 카드: 줄 그은 `활동 이름 · 일정 제목`(흐린 색), 아래 `이 날 일정이 취소됐어요`, 오른쪽 빨간 `취소` 배지
private struct CancelledCard: View {
  let block: TimetableBlock

  private var title: String {
    ActivityTimelineLabels.join([block.activityName, ActivityLabels.nonEmpty(block.title)])
  }

  var body: some View {
    DearbySectionCard {
      HStack(alignment: .top, spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
          Text(title)
            .dearbyText(.innerTitle)
            .strikethrough()
            .foregroundStyle(Color(.textSecondary))
          Text("이 날 일정이 취소됐어요")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        DearbyBadge("취소", kind: .danger)
      }
    }
    .padding(.vertical, 6)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      ["취소", block.activityName, ActivityLabels.nonEmpty(block.title), "이 날 일정이 취소됐어요"]
        .compactMap { $0 }.joined(separator: ", ")
    )
    .accessibilityAddTraits(.isButton)
  }
}
