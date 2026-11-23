import SwiftUI

/// 겹침 결과 시트(계약 02 "내 캘린더와 겹치는지 보기"): `일정 120개 중 3개가 겹쳐요`와 겹치는 날짜별로 그날 겹친 회차와 겹친 개인 일정의 제목 · 시간.
/// 없으면 `겹치는 일정이 없어요`. 권한을 못 얻었으면 설정에서 켜는 방법과 `설정 열기`. 기존 시트 · 목록 모양(`ScheduleChangesSheet`)을 따른다
struct CalendarOverlapSheet: View {
  let outcome: CalendarOverlapChecker.Outcome
  var chooseTrack: (() -> Void)?
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL

  var body: some View {
    NavigationStack {
      content
        .background(Color(.screenBackground))
        .navigationTitle("내 캘린더와 겹치는지")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button {
              dismiss()
            } label: {
              DearbyToolbarLabel("닫기")
            }
          }
        }
    }
    .presentationDetents([.medium, .large])
  }

  @ViewBuilder
  private var content: some View {
    switch outcome {
    case .report(let report):
      reportList(report)
    case .blocked(let reason):
      ContentUnavailableView {
        Label("캘린더 접근이 꺼져 있어요", systemImage: "calendar.badge.exclamationmark")
      } description: {
        Text(Self.guide(reason))
      } actions: {
        Button("설정 열기") {
          if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
        .buttonStyle(.dearby())
      }
    case .datesHidden:
      ContentUnavailableView {
        Label("트랙을 먼저 골라 주세요", systemImage: "calendar")
      } description: {
        Text("트랙을 고르면 그 트랙의 일정과 내 캘린더를 비교해요.")
      } actions: {
        if let chooseTrack {
          Button("트랙 고르기") {
            dismiss()
            chooseTrack()
          }
          .buttonStyle(.dearby())
        }
      }
    case .loadFailed:
      ContentUnavailableView {
        Label("일정을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
      } description: {
        Text("잠시 뒤에 다시 눌러 주세요.")
      }
    }
  }

  private static func guide(_ reason: CalendarOverlapChecker.Blocked) -> String {
    switch reason {
    case .denied:
      "설정 › Dearby › 캘린더에서 ‘전체 접근’을 켜면 겹치는지 볼 수 있어요. 일정은 기기 안에서만 비교해요."
    case .writeOnly:
      "지금은 일정 추가만 허용되어 있어 읽을 수 없어요. 설정 › Dearby › 캘린더에서 ‘전체 접근’으로 바꿔 주세요."
    case .restricted:
      "이 기기에서는 캘린더 접근이 제한되어 있어요. 설정 › Dearby › 캘린더에서 켤 수 있는지 확인해 주세요(스크린 타임 제한이 걸려 있을 수 있어요)."
    }
  }

  private func reportList(_ report: CalendarOverlap.Report) -> some View {
    let today = CalendarDay.today()
    return List {
      Group {
        Section {
          VStack(alignment: .leading, spacing: 4) {
            Text(CalendarOverlapLabels.headline(report))
              .dearbyText(.headline)
              .foregroundStyle(Color(.textPrimary))
            if let subline = CalendarOverlapLabels.subline(report) {
              Text(subline)
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
            }
          }
          .listRowSeparator(.hidden)
        }
        ForEach(report.days, id: \.self) { day in
          Section {
            ForEach(report.matches.filter { CalendarDay.today(now: $0.slot.start) == day }) {
              match in
              MatchRow(match: match)
            }
          } header: {
            DearbyListCaption(CalendarOverlapLabels.dayHeading(day, today: today))
          }
        }
        Section {
          Text(CalendarOverlapLabels.privacyNote)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .listRowSeparator(.hidden)
        }
      }
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
  }
}

/// 겹친 회차 하나: 회차 제목 · 시간, 그 아래 겹친 개인 일정의 제목 · 시간
private struct MatchRow: View {
  let match: CalendarOverlap.Match

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      VStack(alignment: .leading, spacing: 2) {
        Text(match.slot.title)
          .dearbyText(.bodyLarge)
          .foregroundStyle(Color(.textPrimary))
        Text(CalendarOverlapLabels.time(match.slot))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      ForEach(match.events) { event in
        Label {
          Text(
            ActivityTimelineLabels.join([
              CalendarOverlapLabels.eventTitle(event), CalendarOverlapLabels.time(event),
            ])
          )
        } icon: {
          Image(systemName: "calendar")
        }
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      }
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .combine)
  }
}
