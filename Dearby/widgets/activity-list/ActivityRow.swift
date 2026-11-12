import SwiftUI

/// 활동 목록 행의 틀(시안 ① "행은 하나"): 왼쪽 열은 종류 라벨 → 64 썸네일 → (내 활동이면) 상태 글리프 줄,
/// 글 열은 조직 · 프로그램 줄 → 활동 이름 → 부르는 쪽이 정하는 줄들. 누르는 동작과 화면 읽기는 부르는 쪽이 붙인다
struct ActivityRowFrame<Lines: View>: View {
  let program: Program
  let name: String
  var glyph: MyActivityLabels.Glyph?
  @ViewBuilder let lines: Lines

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 6) {
        ProgramKindLabel(kind: program.kind)
        ProgramThumbnail(program: program, size: 64)
        if let glyph {
          DearbyStateGlyph(symbol: glyph.kind.symbol, tint: glyph.kind.tint, title: glyph.title)
        }
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 3) {
        Text(ActivityLabels.hostLine(program))
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
        Text(name)
          .font(.dearby(.headline))
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
          .padding(.bottom, 2)
        lines
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

extension MyActivityLabels.Glyph.Kind {
  /// 글리프 모양: 찜 빈 원 → 선발 중 반 찬 원 → 대기 중 고리 + 점 → 참여 중 · 끝남 꽉 찬 원
  fileprivate var symbol: String {
    switch self {
    case .bookmarked: "circle"
    case .selecting: "circle.lefthalf.filled"
    case .waiting: "circle.inset.filled"
    case .participating, .ended: "circle.fill"
    }
  }

  /// 찜 · 끝남은 회색, 선발 중은 호박색(결과를 기다리는 상태), 대기 중 · 참여 중은 청록(확정된 상태)
  fileprivate var tint: Color {
    switch self {
    case .bookmarked, .ended: Color(.textSecondary)
    case .selecting: Color(.amber)
    case .waiting, .participating: Color(.tealFill)
    }
  }
}

/// 활동 목록의 행 하나(공개 목록 · 프로그램 화면): 글 열은 모집 줄 → 장소 줄 → 구분 줄(묶음마다 한 줄). 날짜는 소제목에 있어 모집 줄은 시각만 쓴다.
/// 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다. 화면 읽기에는 한 덩어리로 읽는다(제목 → 모집 → 장소 → 구분 → 조직 → 종류).
/// 내 활동 행은 `MyActivityRow`가 맡는다
struct ActivityRow: View {
  /// 지난 활동 묶음의 행은 모집 줄 · 장소 줄 · 구분 줄 없이 `활동 종료` 줄만 둔다(시안 ⑥)
  enum Style {
    case recruiting
    case past(today: CalendarDay)
  }

  let activity: ActivitySummary
  var style = Style.recruiting

  var body: some View {
    ActivityRowFrame(program: activity.program, name: activity.name) {
      switch style {
      case .recruiting:
        if let recruitment = ActivityLabels.rowRecruitment(activity) {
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
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }
}

extension ActivityRow {
  fileprivate var spoken: String {
    switch style {
    case .recruiting: ActivityLabels.rowSpoken(activity)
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
