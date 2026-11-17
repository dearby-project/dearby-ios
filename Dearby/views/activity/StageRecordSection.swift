import SwiftUI

/// 선발 결과 기록(계약 02 "본인 기록", 서버 participation.md "단계 기록"): 지원함에 담은 외부(수집한) 활동에서
/// 결과를 묻는 선발 단계마다 `합격` · `불합격`을 본인이 남긴다. 남긴 단계에는 `본인이 기록함`, 고른 단추를 다시 누르면 지운다(대기로 되돌린다).
/// 남기면 서버가 돌려준 내 활동으로 상태(선발 중 · 대기 중 · 끝남)가 바로 바뀐다
struct StageRecordSection: View {
  let schedules: [MyActivitySchedule]
  let today: CalendarDay
  let isBusy: Bool
  /// 머리와 아래 안내(팀 화면의 "팀 기록 남기기"가 바꿔 쓴다)
  var title = "선발 결과"
  var note = "결과는 내가 남겨요. 주최 측이 확인한 것은 아니에요"
  /// 남긴 단계의 배지(팀 기록은 `팀 기록`)
  var recordedLabel = "본인이 기록함"
  /// 선택지 id를 남기거나(nil이면 지운다)
  let record: (_ scheduleID: String, _ optionID: String?) -> Void

  var body: some View {
    Section {
      ForEach(schedules) { schedule in
        row(schedule)
      }
      Text(note)
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .listRowSeparator(.hidden)
    } header: {
      Text(title)
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .textCase(nil)
        .accessibilityAddTraits(.isHeader)
    }
    .listRowInsets(.dearbyRow)
  }

  private func row(_ schedule: MyActivitySchedule) -> some View {
    let when =
      ActivityLabels.nonEmpty(schedule.dateLabel)
      ?? schedule.from.map { ActivityLabels.rangeText(from: $0, to: schedule.to, today: today) }
    return VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Text(schedule.title).dearbyText(.body).foregroundStyle(Color(.textPrimary))
          if let when {
            Text(when).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if let record = schedule.record {
          // 합격 · 불합격이 아닌 선택지(예비 합격 등)는 그 이름을 함께 적는다
          let other = record.kind != "PASSED" && record.kind != "FAILED"
          DearbyBadge(other ? "\(record.label) · \(recordedLabel)" : recordedLabel, kind: .muted)
        }
      }
      .accessibilityElement(children: .combine)
      HStack(spacing: 8) {
        choice("합격", kind: "PASSED", in: schedule)
        choice("불합격", kind: "FAILED", in: schedule)
      }
    }
    .padding(.vertical, 4)
  }

  @ViewBuilder
  private func choice(_ title: String, kind: String, in schedule: MyActivitySchedule) -> some View {
    if let option = schedule.statusOptions.first(where: { $0.kind == kind }) {
      let isOn = schedule.record?.statusOptionId == option.id
      Button(title) {
        record(schedule.id, isOn ? nil : option.id)
      }
      .buttonStyle(.dearby(isOn ? .primary : .outline, size: .small))
      .disabled(isBusy)
      .accessibilityLabel("\(schedule.title) \(title)")
      .accessibilityAddTraits(isOn ? .isSelected : [])
      .accessibilityHint(isOn ? "누르면 기록을 지워요" : "")
    }
  }
}

/// 수료(서버 participation.md "수료", 계약 02 "수료" · 본인 기록 "수료함"): 선발 결과 묶음과 같은 자리.
/// 수집한 활동의 참가자는 `수료로 기록`으로 본인이 남기고(`본인이 기록함`) 지울 수 있다. 주최 측이 표시한 수료는 보이기만 한다
struct CompletionSection: View {
  let completion: MyCompletion?
  let canRecord: Bool
  let isBusy: Bool
  let set: (Bool) -> Void

  var body: some View {
    Section {
      if let completion {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Label {
            Text(
              "\(CalendarDay.today(now: completion.completedAt).text(.parenthesized, today: .today())) 수료"
            )
            .dearbyText(.body)
            .foregroundStyle(Color(.textPrimary))
          } icon: {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.accentColor)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          DearbyBadge(completion.isSelfRecorded ? "본인이 기록함" : "주최 측이 표시함", kind: .muted)
        }
        .accessibilityElement(children: .combine)
        if completion.isSelfRecorded, canRecord {
          Button("수료 기록 지우기") { set(false) }
            .buttonStyle(.dearby(.outline, size: .small))
            .disabled(isBusy)
            .listRowSeparator(.hidden)
        }
      } else if canRecord {
        VStack(alignment: .leading, spacing: 10) {
          Text("프로그램을 끝까지 마쳤다면 수료로 남겨요. 본인이 남기는 기록이에요.")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
          Button("수료로 기록") { set(true) }
            .buttonStyle(.dearby(.mint, size: .small))
            .disabled(isBusy)
        }
      }
    } header: {
      Text("수료")
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .textCase(nil)
        .accessibilityAddTraits(.isHeader)
    }
    .listRowInsets(.dearbyRow)
  }
}
