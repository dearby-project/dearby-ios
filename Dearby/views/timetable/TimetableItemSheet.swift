import SwiftUI

/// 시간표 항목 하나(고르는 화면의 칸을 눌렀을 때): 제목 · 시각 · 대상 · 장소 · 접속 링크 · 소개 · 발표자 · 추천 대상 · 원문 보기.
/// 확정된 참가자는 골라 담는 항목을 `담기` · `빼기`로 담는다(담기는 신청이 아니고 언제든 뺀다). 확정되지 않았으면 그 안내
struct TimetableItemSheet: View {
  let item: TimetableItem
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  let canPick: Bool
  let isBusy: Bool
  let setPicked: (Bool) -> Void
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          VStack(alignment: .leading, spacing: 6) {
            if let target = TimetableLabels.targetText(item, groups: groups) {
              DearbyBadge(target, kind: .mint)
            }
            Text(item.title)
              .dearbyText(.section)
              .foregroundStyle(Color(.textPrimary))
            Text(when)
              .dearbyText(.body)
              .foregroundStyle(Color(.textSecondary))
            if item.picked { DearbyBadge("담음", systemImage: "checkmark") }
          }
          if let place = ActivityLabels.nonEmpty(item.place?.name) {
            labeled("장소", place)
          }
          if let target = item.place?.mapTarget {
            PlaceMapBlock(target: target)
          }
          if let url = URL.web(item.onlineUrl) {
            DearbyLinkRow(title: "온라인으로 참여하기", url: url)
          } else if item.online {
            labeled("온라인", "참가가 확정되면 링크가 보여요")
          }
          if let description = ActivityLabels.nonEmpty(item.description) {
            Text(description)
              .dearbyText(.body)
              .foregroundStyle(Color(.textPrimary))
          }
          if !item.speakers.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
              Text("발표자").dearbyText(.innerTitle).foregroundStyle(Color(.textPrimary))
              ForEach(Array(item.speakers.enumerated()), id: \.offset) { _, speaker in
                HStack(alignment: .top, spacing: 10) {
                  DearbyAvatar(
                    name: speaker.name, imageURL: URL.web(speaker.imageUrl), diameter: 36,
                    style: .innerTitle)
                  VStack(alignment: .leading, spacing: 2) {
                    Text(speaker.name).dearbyText(.innerTitle).foregroundStyle(
                      Color(.textPrimary))
                    if let detail = ActivityTimelineLabels.join([speaker.affiliation, speaker.bio])
                      .nilIfEmpty
                    {
                      Text(detail).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
                    }
                  }
                }
                .accessibilityElement(children: .combine)
              }
            }
          }
          if let audience = ActivityLabels.nonEmpty(item.audience) {
            labeled("이런 분께 추천해요", audience)
          }
          if !item.tags.isEmpty { DearbyTagChips(names: item.tags) }
          if let url = URL.web(item.sourceUrl) {
            DearbyLinkRow(title: "원문 보기", url: url)
          }
          if item.pickable, !canPick {
            Text("참가가 확정되면 이 항목을 내 일정에 담을 수 있어요")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 24)
      }
      .background(Color(.screenBackground))
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(role: .close) { dismiss() }
        }
      }
      .safeAreaInset(edge: .bottom) {
        if item.pickable, canPick {
          Button {
            setPicked(!item.picked)
          } label: {
            Label(
              item.picked ? "내 일정에서 빼기" : "내 일정에 담기",
              systemImage: item.picked ? "minus.circle" : "checkmark.circle")
          }
          .buttonStyle(.dearby(item.picked ? .outline : .primary, size: .large, fillsWidth: true))
          .disabled(isBusy)
          .padding(.horizontal, DearbyMetrics.screenHorizontal)
          .padding(.bottom, 8)
        }
      }
    }
    .presentationDetents([.medium, .large])
  }

  private var when: String {
    let time = TimetableLabels.timeRange(item.start, item.end)
    guard let day = item.startAt?.day else { return time }
    return "\(day.text(.parenthesized, today: .today())) \(time)"
  }

  private func labeled(_ label: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label).dearbyText(.controlLabel).foregroundStyle(Color(.textPrimary))
      Text(value).dearbyText(.body).foregroundStyle(Color(.textSecondary))
    }
    .accessibilityElement(children: .combine)
  }
}

extension String {
  nonisolated fileprivate var nilIfEmpty: String? { isEmpty ? nil : self }
}
