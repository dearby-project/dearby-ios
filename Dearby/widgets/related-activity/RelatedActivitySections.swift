import SwiftUI

/// 활동 상세의 `관련 활동`(계약 02 "관련 활동", 서버 activity.md): 이 활동이 고른 활동 하나, 또는 시리즈의 지금 회차 한 칸.
/// 누르면 그 활동으로(시리즈에 회차가 없으면 시리즈 화면으로) 간다. 같은 호스트가 아니면 이 활동이 회원이 연 활동이고
/// 그쪽 호스트가 운영하지 않는다는 것을 적는다. `List` 안에 놓는다
struct RelatedActivitySection: View {
  let related: RelatedActivity

  var body: some View {
    Section {
      if related.kind == .series, let series = related.series {
        Text(related.activity == nil ? "\(series.name) 시리즈" : "\(series.name) 시리즈 · 지금 회차")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .listRowSeparator(.hidden)
          .padding(.bottom, -6)
      }
      if let activity = related.activity {
        NavigationLink(value: ActivityDestination(activity)) {
          ActivityRow(activity: activity, style: .countdown)
        }
      } else if let series = related.series {
        NavigationLink(value: ProgramDestination(series)) {
          ActivityRowFrame(program: series, name: series.name) {
            Text("아직 열린 회차가 없어요")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
          .accessibilityElement(children: .combine)
        }
      }
      if !related.sameHost {
        MemberHostedNote(text: Self.notRunText(related))
          .listRowSeparator(.hidden)
      }
    } header: {
      RelatedSectionTitle("관련 활동")
    }
    .listRowInsets(.dearbyRow)
  }

  /// 배지 옆 글: `가나 재단 측이 운영하지 않는 활동이에요`
  private static func notRunText(_ related: RelatedActivity) -> String {
    let host = related.series.flatMap { $0.hostName ?? $0.name }
    return host.map { "\($0) 측이 운영하지 않는 활동이에요" } ?? "관련 활동의 호스트가 운영하지 않는 활동이에요"
  }
}

/// 이 활동 · 시리즈를 관련 활동으로 고른 활동들(활동 상세의 `이 활동과 관련된 활동`, 프로그램 화면의 `이 시리즈와 관련된 활동`).
/// 같은 호스트가 연 것은 표시 없이, 아니면 `회원이 연 활동` 배지를 단다. 비었으면 그리지 않는다
struct RelatingActivitiesSection: View {
  let title: String
  let items: [RelatingActivity]

  var body: some View {
    if !items.isEmpty {
      Section {
        ForEach(items) { item in
          NavigationLink(value: ActivityDestination(item.activity)) {
            VStack(alignment: .leading, spacing: 8) {
              ActivityRow(activity: item.activity, style: .countdown)
              if !item.sameHost {
                DearbyBadge("회원이 연 활동", kind: .muted)
                  .padding(.leading, 76)
                  .accessibilityLabel("회원이 연 활동. 이 페이지의 호스트가 운영하지 않아요")
              }
            }
          }
        }
      } header: {
        RelatedSectionTitle(title)
      }
      .listRowInsets(.dearbyRow)
    }
  }
}

/// `RelatingActivitiesSection`의 카드 판(프로그램 화면의 `이 시리즈와 관련된 활동`): `ScrollView` 안의 `DearbySectionCard`에 행을 담는다
struct RelatingActivitiesCard: View {
  let title: String
  let items: [RelatingActivity]

  var body: some View {
    if !items.isEmpty {
      DearbySectionCard(title: title) {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
          if index > 0 { DearbyCardRowDivider() }
          NavigationLink(value: ActivityDestination(item.activity)) {
            VStack(alignment: .leading, spacing: 8) {
              ActivityRow(activity: item.activity, style: .countdown)
              if !item.sameHost {
                DearbyBadge("회원이 연 활동", kind: .muted)
                  .padding(.leading, 76)
                  .accessibilityLabel("회원이 연 활동. 이 페이지의 호스트가 운영하지 않아요")
              }
            }
          }
          .dearbyCardRowLink()
        }
      }
    }
  }
}

/// 회원이 연 활동 안내 한 줄: 배지와 글
private struct MemberHostedNote: View {
  let text: String

  var body: some View {
    // 큰 글씨에서는 배지 아래로 글을 내린다(옆에 두면 글이 좁은 기둥이 된다)
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline, spacing: 8) { content }
      VStack(alignment: .leading, spacing: 6) { content }
    }
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var content: some View {
    DearbyBadge("회원이 연 활동", kind: .muted)
    Text(text)
      .dearbyText(.caption)
      .foregroundStyle(Color(.textSecondary))
      .fixedSize(horizontal: false, vertical: true)
  }
}

private struct RelatedSectionTitle: View {
  let title: String

  init(_ title: String) {
    self.title = title
  }

  var body: some View {
    Text(title)
      .dearbyText(.headline)
      .foregroundStyle(Color(.textPrimary))
      .textCase(nil)
  }
}
