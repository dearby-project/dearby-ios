import SwiftUI

/// 구역 소제목(시안 14): 17/600 제목과 13 보조 글이 한 줄(밑줄 맞춤). 오늘 · 지원 중 · 참가 중이 쓴다
struct HomeSectionHeader: View {
  let title: String
  var sub: String?

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(title)
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityAddTraits(.isHeader)
      if let sub {
        Text(sub)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }
}

extension View {
  /// 내 활동 카드의 면(시안 23, 2026-11-17 결정 "그림자 · 유리 없이 평평한 면 + 얇은 테두리"): 옅은 카드 면(라이트 `#F4F6F6` 테두리 없음, 다크는 가는 테두리), 모서리 16, 안쪽 14
  func homeActivityCard() -> some View {
    let shape = RoundedRectangle(cornerRadius: DearbyRadius.section, style: .continuous)
    return
      self
      .padding(14)
      .background(Color(.card), in: shape)
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 1) }
  }
}

extension MyActivity {
  /// 카드 왼쪽 위 종류 글(`부트캠프`). 모르는 종류면 nil
  var kindLabel: String? { ProgramKind.label(for: activity.program.kind) }
}

/// 카드의 두 열(시안 23): 왼쪽 64 폭 열(위 종류 11/600, 64×64 썸네일 모서리 12, 오늘 진행 중이면 아래 LIVE 알약 56×24)과
/// 오른쪽 글 열(16 조직 로고와 `조직 · 시리즈` 한 줄, 오른쪽 위 배지, 이름 15, 정보 줄). 진행 막대는 글 열 아래(왼쪽 76 들여쓰기)에 온다.
/// 썸네일은 프로그램 커버가 있으면 커버, 없거나 못 받으면 조직 로고 · 첫 글자(`ProgramThumbnail`). 프로그램을 모르면 이름 첫 글자 타일이다
struct MyActivityCardLayout<Trailing: View, Info: View>: View {
  let program: Program?
  let title: String
  var kindLabel: String?
  var isLive = false
  var cells: [MyActivityCardLabels.StageCell]?
  @ViewBuilder var trailing: Trailing
  @ViewBuilder var info: Info

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 12) {
        leftColumn
        VStack(alignment: .leading, spacing: 2) {
          HStack(alignment: .top, spacing: 8) {
            if let program {
              OrganizationLine(program: program)
            } else {
              Spacer(minLength: 0)
            }
            trailing
            // 다른 화면(활동 상세 · 시간표)으로 가는 카드라는 신호
            Image(systemName: "chevron.right")
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(Color(.textSecondary))
              .frame(height: 20)
              .accessibilityHidden(true)
          }
          Text(title)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .multilineTextAlignment(.leading)
          info
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      if let cells {
        StageBar(cells: cells).padding(.leading, 76)
      }
    }
  }

  private var leftColumn: some View {
    VStack(spacing: 6) {
      if let kindLabel {
        Text(kindLabel).dearbyText(.microSemibold).foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
      }
      CardThumbnail(program: program, name: title)
      if isLive { LivePill() }
    }
    .frame(width: 64)
  }
}

/// 64×64 썸네일 모서리 12
private struct CardThumbnail: View {
  let program: Program?
  let name: String

  var body: some View {
    Group {
      if let program {
        ZStack {
          ProgramThumbnail(program: program, size: 64)
          if let cover = URL.web(program.cover?.url) {
            AsyncImage(url: cover) { phase in
              if let image = phase.image {
                image.resizable().scaledToFill()
              }
            }
          }
        }
      } else {
        DearbyLogoTile(logoURL: nil, tint: nil, initial: String(name.prefix(1)), size: 64)
      }
    }
    .frame(width: 64, height: 64)
    .clipShape(.rect(cornerRadius: 12, style: .continuous))
    .accessibilityHidden(true)
  }
}

/// 16 조직 로고(모서리 6, 없으면 민트 면에 첫 글자)와 `조직 · 시리즈` 13 보조색 한 줄
private struct OrganizationLine: View {
  let program: Program

  var body: some View {
    HStack(spacing: 6) {
      AsyncImage(
        url: URL.web(program.organization?.logoUrl) ?? URL.web(program.host?.logoUrl)
      ) { phase in
        if let image = phase.image {
          image.resizable().scaledToFit().background(Color(.logoTile))
        } else {
          Text(initial)
            .dearbyText(.microBold)
            .foregroundStyle(Color(.mintForeground))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.tealSoft))
        }
      }
      .frame(width: 16, height: 16)
      .clipShape(.rect(cornerRadius: 6, style: .continuous))
      Text(ActivityLabels.hostLine(program))
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityHidden(true)
  }

  private var initial: String {
    program.organization?.initial ?? program.host?.initial
      ?? String((program.hostName ?? program.name).prefix(1))
  }
}

/// 진행 중 알약(시안 23): 청록 면 56×24, 흰 막대 셋 + `LIVE` 11/700
private struct LivePill: View {
  var body: some View {
    HStack(spacing: 5) {
      DearbyLiveBars()
      Text("LIVE").dearbyText(.microBold)
    }
    .foregroundStyle(.white)
    .frame(width: 56, height: 24)
    .background(Color(.tealFill), in: .capsule)
    .accessibilityLabel("진행 중")
  }
}

/// 정보 줄(시안 23): 아이콘 + 굵은 이름표(`과제`) + 값(보조색)
struct CardInfoLine: View {
  let systemImage: String
  let label: String
  let value: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 5) {
      Image(systemName: systemImage)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(Color(.textPrimary))
        .frame(width: 13)
        .accessibilityHidden(true)
      (Text(label).font(.dearby(.controlLabel)).foregroundStyle(Color(.textPrimary))
        + Text(" \(value)").font(.dearby(.caption)).foregroundStyle(Color(.textSecondary)))
        .monospacedDigit()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// 지원 중 카드: 오른쪽 위 `D-3 · 적성진단` 배지(다음 일정의 남은 시간과 일정 이름), 정보 줄 `적성진단 11월 21일 (토) · 온라인`, 선발 일정이 둘 이상이면 가로 막대(글 열 아래),
/// 하나뿐이거나 앱 참여 승인 대기면 `승인 대기` 알약과 "결과가 나오면 알려 드려요."
struct ApplyingActivityCard: View {
  let item: MyActivity

  var body: some View {
    let badge = MyActivityCardLabels.applyingBadge(item)
    let progress = MyActivityCardLabels.progress(item)
    let next = MyActivityCardLabels.nextInfo(item)
    MyActivityCardLayout(
      program: item.activity.program, title: item.activity.name, kindLabel: item.kindLabel,
      cells: { if case .stages(let cells) = progress { cells } else { nil } }()
    ) {
      if item.approvalStatus == .pending {
        DearbyBadge("승인 대기", kind: .muted)
      } else if let badge {
        DearbyBadge(badge.text).accessibilityLabel(badge.spoken)
      }
    } info: {
      switch progress {
      case .stages:
        if let next { CardInfoLine(systemImage: "calendar", label: next.label, value: next.value) }
      case .pending:
        Text("결과가 나오면 알려 드려요.")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .homeActivityCard()
    .accessibilityElement(children: .combine)
  }
}

/// 선발 단계 가로 막대(높이 6, 칸 사이 4)와 아래 단계 이름 줄(11, 지금 단계는 굵게). 화면 읽기에는 `선발 3단계 중 2단계, 코딩테스트`
struct StageBar: View {
  let cells: [MyActivityCardLabels.StageCell]

  var body: some View {
    VStack(spacing: 6) {
      HStack(spacing: 4) {
        ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
          segment(cell.state)
        }
      }
      HStack(spacing: 4) {
        ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
          Group {
            if cell.state == .current {
              Text(cell.name).dearbyText(.microBold)
            } else {
              Text(cell.name).dearbyText(.micro)
            }
          }
          .foregroundStyle(Color(cell.state == .upcoming ? .textSecondary : .textPrimary))
          .lineLimit(1)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(MyActivityCardLabels.stagesSpoken(cells))
  }

  @ViewBuilder
  private func segment(_ state: MyActivityCardLabels.StageCell.State) -> some View {
    switch state {
    case .past: Capsule().fill(Color(.tealFill)).frame(height: 6)
    case .current: HatchedCapsule().frame(height: 6)
    case .upcoming: Capsule().fill(Color(.tealSoft)).frame(height: 6)
    }
  }
}

/// 지금 단계의 빗금 칸(시안: 135도, 청록 4 · 옅은 면 4 번갈아)
private struct HatchedCapsule: View {
  var body: some View {
    Canvas { context, size in
      let stripe: CGFloat = 4
      var x: CGFloat = -size.height
      var odd = false
      while x < size.width + size.height {
        // 135도로 기운 띠: 위에서 오른쪽으로, 아래에서 왼쪽으로 눕는다
        var path = Path()
        path.move(to: CGPoint(x: x + size.height, y: 0))
        path.addLine(to: CGPoint(x: x + size.height + stripe * 1.414, y: 0))
        path.addLine(to: CGPoint(x: x + stripe * 1.414, y: size.height))
        path.addLine(to: CGPoint(x: x, y: size.height))
        path.closeSubpath()
        context.fill(path, with: .color(odd ? Color(.tealSoft) : Color(.tealFill)))
        x += stripe * 1.414
        odd.toggle()
      }
    }
    .background(Color(.tealSoft))
    .clipShape(Capsule())
  }
}

/// 참가 중 카드: 오른쪽 위 `D-4 · 과제` 배지(없으면 다음 일정의 `D-n · 이름`), 정보 줄 `과제 3주차 4개 중 1개를 냈어요` · `다음 일정 11월 21일 (토) 14:00`(과제가 없으면 과제 줄 없음),
/// 글 열 아래에 진행 막대(지원 · 선발 · 활동 일정 가운데 보이는 칸)
struct ParticipatingActivityCard: View {
  let item: MyActivity
  let tasks: ActivityTasks?

  var body: some View {
    let badge = MyActivityCardLabels.participatingBadge(item, tasks: tasks)
    let next = MyActivityCardLabels.nextInfo(item, genericSchedule: true)
    MyActivityCardLayout(
      program: item.activity.program, title: item.activity.name, kindLabel: item.kindLabel,
      cells: MyActivityCardLabels.participatingCells(item)
    ) {
      if let badge {
        DearbyBadge(badge.text).accessibilityLabel(badge.spoken)
      }
    } info: {
      if let tasks {
        CardInfoLine(
          systemImage: "checkmark.square", label: "과제",
          value: MyActivityCardLabels.taskValue(tasks))
      }
      if let next { CardInfoLine(systemImage: "calendar", label: next.label, value: next.value) }
    }
    .homeActivityCard()
    .accessibilityElement(children: .combine)
  }
}
