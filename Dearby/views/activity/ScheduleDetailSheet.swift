import SwiftUI

/// 일정 상세(시트): 제목 · 날짜 · 시각 · 그 일정의 장소(이름 · 주소) · 지도(좌표가 있으면 핀 하나) · `지도 앱에서 열기`.
/// 반복 일정의 한 회차는 그 회차의 장소(바뀐 장소가 있으면 그것)다. 온라인으로만 열리면 장소 대신 `온라인`이고,
/// 접속 링크는 서버가 볼 수 있는 사람에게만 실어 주므로 있을 때만 링크 줄을 보인다(일정 카드와 같은 조건).
/// 시간표 항목 시트(`TimetableItemSheet`)와 같은 모양이다
struct ScheduleDetailSheet: View {
  let stop: ScheduleStop
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          VStack(alignment: .leading, spacing: 6) {
            Text(stop.title)
              .dearbyText(.section)
              .foregroundStyle(Color(.textPrimary))
              .accessibilityAddTraits(.isHeader)
            if let when = stop.when {
              Text(when)
                .dearbyText(.body)
                .foregroundStyle(Color(.textSecondary))
            }
          }
          if let place = stop.place {
            PlaceTextBlock(place: place)
            if let target = place.mapTarget {
              PlaceMapBlock(target: target)
            }
          }
          if stop.isOnline {
            if stop.place == nil {
              Text("온라인").dearbyText(.innerTitle).foregroundStyle(Color(.textPrimary))
            }
            if let url = URL.web(stop.onlineUrl) {
              DearbyLinkRow(title: "온라인으로 참여하기", url: url)
            }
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
    }
    .presentationDetents([.medium, .large])
  }
}

/// 장소(시트): 이름 · 주소 · 지도 · `지도 앱에서 열기`와 그 장소에서 열리는 일정 목록(제목 · 날짜 · 시각 줄)
struct PlaceSchedulesSheet: View {
  let group: SchedulePlaceGroup
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          PlaceTextBlock(place: group.place, isTitle: true)
          if let target = group.place.mapTarget {
            PlaceMapBlock(target: target)
          }
          VStack(alignment: .leading, spacing: 10) {
            Text("이 장소의 일정")
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
              .accessibilityAddTraits(.isHeader)
            ForEach(group.stops) { stop in
              VStack(alignment: .leading, spacing: 2) {
                Text(stop.title).dearbyText(.body).foregroundStyle(Color(.textPrimary))
                if let when = stop.when {
                  Text(when).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .accessibilityElement(children: .combine)
            }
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
    }
    .presentationDetents([.medium, .large])
  }
}

/// 장소의 이름과 주소(주소가 이름과 다를 때만 둘째 줄). 지도는 장식이라 주소 글이 정보를 맡는다
private struct PlaceTextBlock: View {
  let place: ActivityPlace
  var isTitle = false

  var body: some View {
    let name = SchedulePlaces.name(place) ?? ""
    let detail = ActivityLabels.nonEmpty(place.address) ?? ActivityLabels.nonEmpty(place.short)
    VStack(alignment: .leading, spacing: 2) {
      Text(name)
        .dearbyText(isTitle ? .section : .innerTitle)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityAddTraits(isTitle ? .isHeader : [])
      if let detail, detail != name {
        Text(detail).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
