import SwiftUI

/// 개인 기록 행(서버 participation.md "지난 활동 추가"): 목록에 없는 활동을 사용자가 직접 적은 기록이다. 활동이 없어 활동 상세로 가지 않고,
/// 누르는 동작(고치기 시트)은 부르는 쪽이 `Button`으로 감싼다. 모양은 내 활동 행(`MyActivityRow`)과 같다:
/// 종류 → 첫 글자 썸네일 → 상태 글리프, 글 열은 조직 → 이름 → 기간 → `본인이 기록함` → (요청 상태)
struct PersonalRecordRow: View {
  let record: PersonalRecord
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let value = record.value
    ActivityRowShell(
      kind: value.kind, name: value.name,
      glyph: MyActivityLabels.glyph(record).map {
        DearbyStateGlyph(symbol: $0.kind.symbol, tint: $0.kind.tint, title: $0.title)
      },
      thumbnail: {
        DearbyLogoTile(
          logoURL: nil, tint: nil,
          initial: String((PersonalRecordLabels.organization(value) ?? value.name).prefix(1)),
          size: 64)
      },
      host: {
        if let organization = PersonalRecordLabels.organization(value) {
          Text(organization)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
        }
      },
      lines: {
        if let period = PersonalRecordLabels.period(value) {
          DearbyMetaLine(systemImage: "calendar", label: "기간", value: period)
        }
        DearbyMetaLine(
          systemImage: value.completed ? "checkmark.seal" : "person.fill.checkmark",
          label: value.completed ? "수료" : "참여", value: "본인이 기록함")
        if let status = PersonalRecordLabels.requestStatus(value.requestStatus) {
          DearbyMetaLine(
            systemImage: value.requestStatus == .rejected ? "exclamationmark.circle" : "hourglass",
            label: "등록 요청", value: status)
        }
      }
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(PersonalRecordLabels.spoken(record))
    .accessibilityHint("눌러서 고치거나 지워요")
  }
}
