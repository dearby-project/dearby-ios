import DearbyCore
import SwiftUI

/// 활동 목록 행의 틀(시안 ① "행은 하나"): 왼쪽 열은 종류 라벨 → 64 썸네일 → (내 활동이면) 상태 글리프 줄(`DearbyStateGlyph`),
/// 글 열은 조직 · 프로그램 줄 → 활동 이름 → 부르는 쪽이 정하는 줄들. 누르는 동작과 화면 읽기는 부르는 쪽이 붙인다
struct ActivityRowFrame<Lines: View>: View {
  let program: Program
  let name: String
  var glyph: DearbyStateGlyph?
  /// 오늘 진행 중이면 글리프 아래에 `LIVE` 알약(시안 `livep`)
  var isLive = false
  /// `LIVE` 알약 자리에 토글을 얹을 때(`ActivityRowShell.liveSlot`)
  var liveSlot = false
  @ViewBuilder let lines: Lines
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    ActivityRowShell(
      kind: program.kind, name: name, glyph: glyph, isLive: isLive, liveSlot: liveSlot,
      thumbnail: { ProgramThumbnail(program: program, size: 64) },
      host: {
        HStack(spacing: 6) {
          RowHostLogo(program: program)
          Text(ActivityLabels.hostLine(program))
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
        }
      },
      lines: { lines })
  }
}

/// 행의 뼈대: 활동이 없는 행(개인 기록)도 같은 모양을 쓰도록 썸네일과 조직 줄을 받는다.
/// `host`는 조직 줄 전체(16 로고 + 13 보조색 한 줄 글)다
struct ActivityRowShell<Thumbnail: View, Host: View, Lines: View>: View {
  /// 종류 라벨(`BOOTCAMP` 같은 서버 열거 값)
  let kind: String
  let name: String
  var glyph: DearbyStateGlyph?
  var isLive = false
  /// `LIVE` 알약이 앉을 자리(알약과 같은 크기, 보이지 않음)를 두고 그 테두리를 `RowLiveSlotKey`로 올린다. 행을 감싼 링크 밖에서
  /// 따로 눌리는 토글(오늘 카드의 LIVE 알약)을 부르는 쪽이 그 자리에 얹는다. `isLive`의 알약 대신이다
  var liveSlot = false
  @ViewBuilder let thumbnail: Thumbnail
  @ViewBuilder let host: Host
  @ViewBuilder let lines: Lines

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    if typeSize.isAccessibilitySize {
      // 접근성 글자 크기(AX1~): 64 폭 왼쪽 열에는 종류 · 상태 · LIVE가 들어가지 않아 `…`로 잘린다. 썸네일만 왼쪽에 두고
      // 세 가지를 글 열 맨 위 메타 줄로 올린다(각각 한 줄씩, 말줄임 없이). 썸네일은 위에 맞춘다
      HStack(alignment: .top, spacing: 12) {
        thumbnail.frame(width: 64)
        VStack(alignment: .leading, spacing: 3) {
          VStack(alignment: .leading, spacing: 4) {
            ProgramKindLabel(kind: kind)
            if let glyph { glyph }
            if isLive { DearbyLivePill() }
            slot
          }
          .padding(.bottom, 2)
          textColumn
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .dearbyCompactRow()
    } else {
      // 썸네일의 세로 가운데를 글 열의 세로 가운데에 맞춘다(사용자 지시 2026-11-17). 종류 라벨 · 상태 글리프는 썸네일 위아래에 붙어 간다
      HStack(alignment: .dearbyRowThumbnail, spacing: 12) {
        VStack(spacing: 6) {
          ProgramKindLabel(kind: kind)
          thumbnail
            .alignmentGuide(.dearbyRowThumbnail) { $0[VerticalAlignment.center] }
          if let glyph { glyph }
          if isLive { DearbyLivePill().padding(.top, 2) }
          slot.padding(.top, 2)
        }
        .frame(width: 64)
        VStack(alignment: .leading, spacing: 3) { textColumn }
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .dearbyCompactRow()
    }
  }

  /// `LIVE` 알약 자리(`liveSlot`): 알약과 똑같이 그린 것을 숨겨 두어 큰 글씨에서도 알약과 같은 크기이고, 그 테두리를 올린다
  @ViewBuilder
  private var slot: some View {
    if liveSlot {
      DearbyLivePill()
        .hidden()
        .anchorPreference(key: RowLiveSlotKey.self, value: .bounds) { $0 }
    }
  }

  /// 글 열: 조직 · 프로그램 줄 → 활동 이름 → 부르는 쪽이 정하는 줄들
  @ViewBuilder
  private var textColumn: some View {
    host
    Text(name)
      .dearbyText(.headline)
      .foregroundStyle(Color(.textPrimary))
      .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
      .padding(.bottom, 2)
    lines
  }
}

/// 조직 줄 앞의 16 로고(시안 `.host img · .ini`, 모서리 6): 로고가 없거나 못 받으면 민트 면에 첫 글자(12/700)
private struct RowHostLogo: View {
  let program: Program

  var body: some View {
    AsyncImage(url: URL.web(program.organization?.logoUrl) ?? URL.web(program.host?.logoUrl)) {
      phase in
      if let image = phase.image {
        image.resizable().scaledToFit().background(Color(.logoTile))
      } else {
        Text(initial)
          .font(.dearby(.microBold))
          .foregroundStyle(Color(.mintForeground))
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color(.tealSoft))
      }
    }
    .frame(width: 16, height: 16)
    .clipShape(.rect(cornerRadius: DearbyRadius.mark, style: .continuous))
    .accessibilityHidden(true)
  }

  private var initial: String {
    program.organization?.initial ?? program.host?.initial
      ?? String((program.hostName ?? program.name).prefix(1))
  }
}

/// 행의 `LIVE` 알약 자리(`ActivityRowShell.liveSlot`)의 테두리. 부르는 쪽이 `overlayPreferenceValue`로 받아 토글을 얹는다
struct RowLiveSlotKey: PreferenceKey {
  static var defaultValue: Anchor<CGRect>? { nil }

  static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
    value = value ?? nextValue()
  }
}

extension VerticalAlignment {
  private enum DearbyRowThumbnail: AlignmentID {
    static func defaultValue(in context: ViewDimensions) -> CGFloat {
      context[VerticalAlignment.center]
    }
  }

  /// 목록 행의 썸네일 가운데. 썸네일에만 따로 걸고, 글 열은 기본값(자기 가운데)을 쓴다
  static let dearbyRowThumbnail = VerticalAlignment(DearbyRowThumbnail.self)
}

/// 활동 목록의 행 하나(공개 목록 · 프로그램 화면): 글 열은 모집 줄 → 장소 줄 → 구분 줄(묶음마다 한 줄). 날짜는 소제목에 있어 모집 줄은 시각만 쓴다.
/// 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다. 화면 읽기에는 한 덩어리로 읽는다(제목 → 모집 → 장소 → 구분 → 조직 → 종류).
/// 내 활동 행은 `MyActivityRow`가 맡는다
struct ActivityRow: View {
  /// 일정 줄의 꼴. 글자는 공용 코어가 정하고 이 행은 `label` · `value` · `remaining`을 받은 그대로 놓는다
  enum Style {
    /// 날짜 소제목 아래 목록(홈 · 전체 목록 · 프로그램 화면): `모집` · `17:00 마감`. 모집이 끝난 활동은 `활동 종료`나 `모집 마감`
    case recruiting
    /// 날짜 소제목이 없는 목록(발견 · 검색 결과): `모집 마감` · `D-3`, `모집 시작` · `12월 1일 (화)` · `D-15`
    case countdown
    /// 발견의 시리즈 목록: `countdown`과 같되 대표 회차가 모집 마감인 지난 시리즈는 마감일 대신 `지난 기수` · 기수의 활동 기간
    case series
  }

  let activity: ActivitySummary
  var style = Style.recruiting
  /// 기준점에서의 거리(`1.2km`). 지역으로 찾기와 조직의 주변 활동 목록만 준다
  var distance: String?

  var body: some View {
    // 남은 시간은 지금에 따라 바뀌므로 화면에 떠 있는 동안 1분마다 다시 계산한다
    TimelineView(.everyMinute) { context in
      let line = line(now: context.date)
      let past = isPastSeries ? ActivityLabels.pastSeriesLine(activity) : nil
      ActivityRowFrame(program: activity.program, name: activity.name) {
        if let past {
          DearbyMetaLine(systemImage: "calendar", label: "지난 기수", value: past.value)
        } else if let line {
          // D-n · 무엇(DayCount): `D-2 · 모집 시작 11월 20일 (금)`. 14일을 넘게 남으면 앞이 날짜가 되는데
          // 값에 이미 같은 날짜가 있으면 한 번만 쓴다
          let lead = line.remaining.map { DayCount.limited($0) }
          DearbyMetaLine(
            systemImage: "calendar", label: line.label,
            value: lead == line.value ? "" : (line.value ?? ""), lead: lead)
        }
        if ActivityLabels.showsPlace(with: line) {
          if let place = ActivityLabels.rowPlace(activity) {
            DearbyMetaLine(
              systemImage: "mappin", label: "장소",
              value: distance.map { "\(place) · \($0)" } ?? place)
          } else if let distance {
            DearbyMetaLine(systemImage: "mappin", label: "거리", value: distance)
          }
          ForEach(ActivityLabels.rowTrackLines(activity)) { line in
            DearbyMetaLine(systemImage: line.symbol, label: line.name, value: line.values)
          }
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(
        ActivityLabels.rowSpoken(activity, line: line, pastSeries: past?.spoken)
          + (distance.map { ", 거리 \($0)" } ?? "")
      )
    }
  }

  private func line(now: Date) -> ScheduleLine? {
    switch style {
    case .recruiting: ActivityLabels.rowFeedLine(activity, now: now)
    case .countdown: ActivityLabels.rowDiscoverLine(activity, now: now)
    case .series: isPastSeries ? nil : ActivityLabels.rowDiscoverLine(activity, now: now)
    }
  }

  private var isPastSeries: Bool { style == .series && activity.recruitmentStatus == .closed }
}

/// 불러오는 동안의 자리 표시 행: 행 모양대로 옅은 청록(`TealSoft`) 막대를 놓는다(시스템 `redacted`의 회색 막대를 쓰지 않는다)
struct ActivityRowPlaceholder: View {
  /// 불러오는 동안 화면 읽기에 한 번만 알린다(첫 행에만 켠다). 나머지 행은 읽지 않는다
  var announcesLoading = false

  var body: some View {
    // 왼쪽 열(종류 라벨 · 썸네일)은 글 열과 세로 가운데로 맞춘다(사용자 지시 2026-11-17)
    HStack(alignment: .dearbyRowThumbnail, spacing: 12) {
      VStack(alignment: .leading, spacing: 6) {
        bar(width: 28, height: 11)
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(Color(.tealSoft))
          .frame(width: 64, height: 64)
          .alignmentGuide(.dearbyRowThumbnail) { $0[VerticalAlignment.center] }
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 9) {
        bar(width: 130, height: 13)
        bar(width: 200, height: 17)
        bar(width: 120, height: 13)
        bar(width: 96, height: 13)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityHidden(!announcesLoading)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(announcesLoading ? "불러오는 중" : "")
  }

  private func bar(width: CGFloat, height: CGFloat) -> some View {
    RoundedRectangle(cornerRadius: 4, style: .continuous)
      .fill(Color(.tealSoft))
      .frame(width: width, height: height)
  }
}
