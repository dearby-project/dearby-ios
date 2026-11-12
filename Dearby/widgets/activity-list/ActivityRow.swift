import SwiftUI

/// 활동 목록의 행 하나(시안 ① "행은 하나"): 왼쪽 열은 종류 라벨 → 64 썸네일, 글 열은 조직 · 프로그램 줄 → 활동 이름 →
/// 모집 줄 → 장소 줄 → 구분 줄(묶음마다 한 줄). 날짜는 소제목에 있어 모집 줄은 시각만 쓴다.
/// 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다. 화면 읽기에는 한 덩어리로 읽는다(제목 → 모집 → 장소 → 구분 → 조직 → 종류).
/// 내 활동 상태 라벨(서버 #104)이 생기면 왼쪽 열 썸네일 아래에 더한다
struct ActivityRow: View {
  /// 지난 활동 묶음의 행은 모집 줄 · 장소 줄 · 구분 줄 없이 `활동 종료` 줄만 둔다(시안 ⑥)
  enum Style {
    case recruiting
    /// 홈의 내 활동 행: 담은 활동은 모집이 끝났을 수 있고 날짜 소제목도 없어 모집 줄을 빼고 장소 · 구분 줄만 둔다
    case mine
    case past(today: CalendarDay)
  }

  let activity: ActivitySummary
  var style = Style.recruiting

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 6) {
        ProgramKindLabel(kind: activity.program.kind)
        ProgramThumbnail(program: activity.program, size: 64)
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 3) {
        Text(ActivityLabels.hostLine(activity.program))
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
        Text(activity.name)
          .font(.dearby(.headline))
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
          .padding(.bottom, 2)
        switch style {
        case .recruiting, .mine:
          if case .recruiting = style, let recruitment = ActivityLabels.rowRecruitment(activity) {
            DearbyMetaLine(systemImage: "calendar", value: recruitment)
          }
          if let place = ActivityLabels.rowPlace(activity) {
            DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
          }
          ForEach(ActivityLabels.rowTrackLines(activity)) { line in
            DearbyMetaLine(systemImage: line.symbol, label: line.name, value: line.values)
          }
        case .past(let today):
          if let end = ActivityLabels.pastEndLine(activity, today: today) {
            DearbyMetaLine(systemImage: "calendar", value: end)
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }
}

extension ActivityRow {
  fileprivate var spoken: String {
    switch style {
    case .recruiting: ActivityLabels.rowSpoken(activity)
    case .mine: ActivityLabels.mineRowSpoken(activity)
    case .past(let today): ActivityLabels.pastRowSpoken(activity, today: today)
    }
  }
}

/// 불러오는 동안의 자리 표시 행(`redacted`). 글은 모양만 잡는 틀이고 화면에는 가려져 보인다
struct ActivityRowPlaceholder: View {
  /// 불러오는 동안 화면 읽기에 한 번만 알린다(첫 행에만 켠다). 나머지 행은 읽지 않는다
  var announcesLoading = false

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 6) {
        Text("종류").font(.dearby(.micro)).frame(maxWidth: .infinity, alignment: .leading)
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(Color(.surface))
          .frame(width: 64, height: 64)
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 3) {
        Text("조직 · 프로그램 이름").font(.dearby(.caption))
        Text("활동 이름이 들어가는 자리").font(.dearby(.headline)).padding(.bottom, 2)
        Text("모집 00:00 마감").font(.dearby(.caption))
        Text("장소 서울 관악구").font(.dearby(.caption))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .redacted(reason: .placeholder)
    .accessibilityHidden(!announcesLoading)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(announcesLoading ? "불러오는 중" : "")
  }
}
