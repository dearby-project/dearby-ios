import Foundation

/// 프로그램 · 조직 화면의 글(시안 ⑤⑥⑦)
nonisolated enum ProgramLabels {
  /// 프로그램 화면의 개수 줄: `1 모집 중 · 0 모집 예정 · 0 지난 활동`. 개수를 모르면 줄이 없다
  static func programCounts(_ counts: ActivityCounts?) -> [DearbyCountLine.Item] {
    guard let counts else { return [] }
    return [
      .init(count: counts.open, label: "모집 중"),
      .init(count: counts.upcoming, label: "모집 예정"),
      .init(count: counts.closed, label: "지난 활동"),
    ]
  }

  /// 조직 화면의 개수 줄: `3 프로그램 · 0 모집 중 · 5 지난 활동`(서버 program.md: totalCount · activityCounts.open · closed)
  static func organizationCounts(totalCount: Int, _ counts: ActivityCounts) -> [DearbyCountLine
    .Item]
  {
    [
      .init(count: totalCount, label: "프로그램"),
      .init(count: counts.open, label: "모집 중"),
      .init(count: counts.closed, label: "지난 활동"),
    ]
  }

  /// 조직 화면 프로그램 행의 줄: `최근 활동 2026년 10월`. 서버의 `latestActivityDate`는 앞으로의 날짜일 수도 있어서
  /// 오늘이 속한 달 뒤의 날짜에는 `최근`이라 쓰지 않고 `활동 2027년 7월`이라고만 쓴다(없던 일을 지난 일처럼 말하지 않으려고)
  static func latestActivity(_ program: Program, today: CalendarDay) -> (
    label: String?, value: String
  )? {
    guard let text = program.latestActivityDate, let day = CalendarDay(isoDate: text) else {
      return nil
    }
    let month = YearMonth(year: day.year, month: day.month)
    let isFuture = month > YearMonth(year: today.year, month: today.month)
    return (isFuture ? nil : "최근 활동", isFuture ? "활동 \(month.label)" : month.label)
  }

  /// 프로그램 행 하나를 화면 읽기로 읽는 글: 이름 → 최근 활동 → 모집 중 n → 조직 → 종류
  static func programRowSpoken(_ program: Program, today: CalendarDay) -> String {
    var parts = [program.name]
    if let latest = latestActivity(program, today: today) {
      parts.append([latest.label, latest.value].compactMap { $0 }.joined(separator: " "))
    }
    if let open = program.activityCounts?.open, open > 0 { parts.append("모집 중 \(open)개") }
    if let hostName = program.hostName { parts.append(hostName) }
    if let kind = ProgramKind.label(for: program.kind) { parts.append(kind) }
    return parts.joined(separator: ", ")
  }

  /// 공유하는 웹 주소(`DEARBY_WEB_ORIGIN`의 `/programs/{id}` · `/organizations/{id}`).
  /// 웹에 이 두 라우트가 아직 없어 추천안으로 정했다
  static func webURL(path: String, id: String) -> URL {
    AppConfig.current.webOrigin.appending(path: "\(path)/\(id)")
  }
}
