import SwiftUI

/// 만난 곳(활동) 고르기 시트. 내가 참가한 활동(내 프로필의 활동 섹션: 참여 중 → 지난 활동, `GET /v1/profiles/me/activities`)에서 고른다.
/// 받은 명함에는 참가한 활동만 붙일 수 있고(서버 400 `MET_ACTIVITY_NOT_PARTICIPATED`), 내 QR의 만난 곳도 같은 목록에서 고른다.
/// 맨 위 줄은 활동을 붙이지 않는 선택이다. 고르면 닫힌다
struct MetActivityPickerSheet: View {
  let selectedID: String?
  /// 활동을 붙이지 않는 줄의 글
  var noneTitle = "활동 없이 날짜만 남기기"
  let onPick: (MetActivity?) -> Void

  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @State private var store = MyActivitiesStore(query: .profile)

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 0) {
          DearbyGroupSection {
            row(title: noneTitle, detail: nil, isSelected: selectedID == nil) { onPick(nil) }
          }
          switch store.status {
          case .loaded:
            let participating = store.items.filter { $0.status != .ended }
            let past = store.items.filter { $0.status == .ended }
            if store.items.isEmpty {
              Text("참가한 활동이 생기면 여기서 고를 수 있어요")
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
                .padding(.top, 16)
            }
            section("참여 중", participating)
            section("지난 활동", past)
          case .failed:
            DearbyFailureRow(
              message: store.failureMessage ?? "", retryTitle: "다시 불러오기", centered: true
            ) {
              Task { await store.load(using: session) }
            }
            .padding(.top, 24)
          case .idle, .loading:
            ProgressView().padding(.top, 24)
          }
        }
        .buttonStyle(.dearbyPress)
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 24)
      }
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("만난 곳")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
        .sharedBackgroundVisibility(.hidden)
      }
    }
    .presentationDetents([.medium, .large])
    .task { await store.load(using: session) }
  }

  @ViewBuilder
  private func section(_ title: String, _ items: [MyActivity]) -> some View {
    if !items.isEmpty {
      DearbyGroupSection(title) {
        ForEach(items) { item in
          let activity = MetActivity(item.activity)
          row(
            title: activity.programName ?? activity.name,
            detail: activity.programName == nil ? nil : activity.name,
            isSelected: activity.id == selectedID
          ) { onPick(activity) }
        }
      }
    }
  }

  private func row(
    title: String, detail: String?, isSelected: Bool, action: @escaping () -> Void
  ) -> some View {
    Button {
      action()
      dismiss()
    } label: {
      DearbyGroupRow(minHeight: 52) {
        VStack(alignment: .leading, spacing: 1) {
          Text(title)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(2)
          if let detail, !detail.isEmpty {
            Text(detail)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(1)
          }
        }
        .padding(.vertical, 8)
      } trailing: {
        DearbyRadio(isSelected: isSelected)
      }
      .accessibilityElement(children: .combine)
    }
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}
