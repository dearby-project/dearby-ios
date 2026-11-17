import SwiftUI

/// 시안 14 "홈의 내 활동"의 구역 소제목: 17/600 제목과 13 보조 글이 한 줄(밑줄 맞춤). 오늘 · 지원 중 · 참가 중이 쓴다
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

/// 카드 머리(시안 14): 위에서부터 `종류 · 주최`(11, 보조) · 활동 이름(15) · 보조 줄(13)이 왼쪽에, 배지가 오른쪽 위에 온다
struct MyActivityCardHead<Trailing: View>: View {
  let kindLine: String?
  let title: String
  var meta: String?
  @ViewBuilder var trailing: Trailing

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(alignment: .leading, spacing: 1) {
        if let kindLine {
          Text(kindLine).dearbyText(.micro).foregroundStyle(Color(.textSecondary))
        }
        Text(title)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
          .multilineTextAlignment(.leading)
        if let meta {
          Text(meta)
            .dearbyText(.caption)
            .monospacedDigit()
            .foregroundStyle(Color(.textSecondary))
            .multilineTextAlignment(.leading)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      trailing.padding(.top, 2)
    }
  }
}

extension MyActivity {
  /// 카드 위 줄 `부트캠프 · 주최 이름`. 종류 · 주최 가운데 아는 것만 쓰고 둘 다 없으면 nil
  var kindHostLine: String? { MyActivity.kindHostLine(for: activity.program) }

  static func kindHostLine(for program: Program) -> String? {
    let parts = [ProgramKind.label(for: program.kind), program.hostName].compactMap {
      ActivityLabels.nonEmpty($0)
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}

/// 지원 중 카드(시안 14): 오른쪽 위 `D-3 · 발표` 배지, 선발 단계가 여럿이면 가로 막대(지난 단계 채움, 지금 단계 빗금, 남은 단계 옅게)와 아래 이름 줄,
/// 하나뿐이거나 앱 참여 승인 대기면 `승인 대기` 알약과 "결과가 나오면 알려 드려요."
struct ApplyingActivityCard: View {
  let item: MyActivity

  var body: some View {
    let badge = MyActivityCardLabels.applyingBadge(item)
    let progress = MyActivityCardLabels.progress(item)
    VStack(alignment: .leading, spacing: 12) {
      MyActivityCardHead(kindLine: item.kindHostLine, title: item.activity.name) {
        switch progress {
        case .stages:
          if let badge {
            DearbyBadge(badge.text).accessibilityLabel(badge.spoken)
          }
        case .pending:
          if item.approvalStatus == .pending {
            DearbyBadge("승인 대기", kind: .muted)
          } else if let badge {
            DearbyBadge(badge.text).accessibilityLabel(badge.spoken)
          }
        }
      }
      switch progress {
      case .stages(let cells):
        StageBar(cells: cells)
      case .pending:
        Text("결과가 나오면 알려 드려요.")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .padding(16)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
    .accessibilityElement(children: .combine)
  }
}

/// 선발 단계 가로 막대(높이 6, 칸 사이 4)와 아래 단계 이름 줄(11, 지금 단계는 굵게). 화면 읽기에는 `선발 3단계 중 2단계, 코딩테스트`
private struct StageBar: View {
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

/// 참가 중 카드(시안 14): 오른쪽 위 `D-4 · 과제` 배지(없으면 다음 일정의 `D-n · 이름`)와 아래 한 줄 "3주차 과제 4개 중 1개를 냈어요"(과제가 없으면 다음 일정)
struct ParticipatingActivityCard: View {
  let item: MyActivity
  let tasks: ActivityTasks?

  var body: some View {
    let badge = MyActivityCardLabels.participatingBadge(item, tasks: tasks)
    let line = MyActivityCardLabels.participatingLine(item, tasks: tasks)
    VStack(alignment: .leading, spacing: 12) {
      MyActivityCardHead(kindLine: item.kindHostLine, title: item.activity.name) {
        if let badge {
          DearbyBadge(badge.text).accessibilityLabel(badge.spoken)
        }
      }
      if let line {
        Text(line)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .padding(16)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
    .accessibilityElement(children: .combine)
  }
}
