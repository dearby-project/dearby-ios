import SwiftUI

/// `내 캘린더와 겹치는지 보기` 줄(계약 02 "내 캘린더와 겹치는지 보기"). 활동 상세의 일정 카드와 활동 시간표 화면에 놓인다.
/// 지원하기 전에도 누를 수 있고, 누를 때만 캘린더 읽기 권한을 묻는다(`CalendarOverlapChecker`). 결과는 시트로 보이고 닫으면 사라진다.
/// `source`는 비교할 활동의 일정을 돌려준다: 상세는 이미 받은 것을 그대로, 시간표 화면은 눌렀을 때 받아 온다
struct CalendarOverlapRow: View {
  let source: @MainActor () async -> CalendarOverlap.Input?
  /// 트랙을 먼저 골라야 할 때 시트의 `트랙 고르기`가 부른다(없으면 안내만)
  var chooseTrack: (() -> Void)?
  @State private var isChecking = false
  @State private var presented: Presented?

  private struct Presented: Identifiable {
    let id = UUID()
    let outcome: CalendarOverlapChecker.Outcome
  }

  var body: some View {
    Button {
      Task { await check() }
    } label: {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(systemName: "calendar.badge.clock")
          .accessibilityHidden(true)
        Text(CalendarOverlapLabels.buttonTitle)
        if isChecking {
          ProgressView().controlSize(.small)
        }
      }
      .dearbyText(.controlLabel)
      .foregroundStyle(Color.accentColor)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress)
    .disabled(isChecking)
    .accessibilityHint("활동 일정이 내 캘린더 일정과 겹치는지 기기 안에서 비교해요")
    .sheet(item: $presented) { presented in
      CalendarOverlapSheet(outcome: presented.outcome, chooseTrack: chooseTrack)
    }
  }

  private func check() async {
    isChecking = true
    defer { isChecking = false }
    let outcome = await CalendarOverlapChecker.check(await source())
    presented = Presented(outcome: outcome)
  }
}
