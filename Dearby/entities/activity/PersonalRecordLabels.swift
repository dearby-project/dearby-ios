import Foundation

/// 개인 기록 행의 글(서버 participation.md "지난 활동 추가"). 조직 · 종류 · 기간은 사용자가 적은 값 그대로 보인다
nonisolated enum PersonalRecordLabels {
  /// 조직 줄: 고른 조직의 지금 이름, 없으면 적은 이름
  static func organization(_ value: PersonalRecordValue) -> String? {
    ActivityLabels.nonEmpty(value.organization?.name)
      ?? ActivityLabels.nonEmpty(value.organizationName)
  }

  /// 기간: `2024년 3월 ~ 4월`(같은 해), `2023년 11월 ~ 2024년 2월`, 같은 달이면 `2024년 3월`, 끝이 없으면 `2024년 3월 ~ 진행 중`
  static func period(from: YearMonth?, to: YearMonth?) -> String? {
    guard let from else { return to?.label }
    guard let to else { return "\(from.label) ~ 진행 중" }
    if to == from { return from.label }
    if to.year == from.year { return "\(from.label) ~ \(to.month)월" }
    return "\(from.label) ~ \(to.label)"
  }

  static func period(_ value: PersonalRecordValue) -> String? {
    period(from: value.from, to: value.to)
  }

  /// 이름 아래 한 줄: `코드잇 · 해커톤 · 2024년 3월 ~ 4월`(없는 칸은 뺀다). 받은 명함의 활동 기록이 쓴다
  static func caption(_ value: PersonalRecordValue) -> String? {
    let parts = [organization(value), ProgramKind.label(for: value.kind), period(value)]
      .compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  /// 요청 상태 줄. 이어진 요청은 개인 기록이 아니라 활동의 참가 기록으로 나오므로 목록에는 쓰지 않는다
  static func requestStatus(_ status: PastRequestStatus?) -> String? {
    switch status {
    case .pending: "운영자가 확인 중이에요"
    case .rejected: "반려됐어요"
    case .linked, .unknown, nil: nil
    }
  }

  /// 화면 읽기: 이름 → 상태 → 기간 → 수료 → 조직 → 종류 → 본인이 기록함
  static func spoken(_ record: PersonalRecord) -> String {
    let value = record.value
    var parts = [value.name]
    switch record.status {
    case .participating: parts.append("참여 중")
    case .waiting: parts.append("대기 중")
    case .ended: parts.append("끝남")
    default: break
    }
    if let period = period(value) { parts.append("기간 \(period)") }
    if value.completed { parts.append("수료") }
    if let organization = organization(value) { parts.append(organization) }
    if let kind = ProgramKind.label(for: value.kind) { parts.append(kind) }
    if let status = requestStatus(value.requestStatus) { parts.append(status) }
    parts.append("본인이 기록함")
    return parts.joined(separator: ", ")
  }
}
