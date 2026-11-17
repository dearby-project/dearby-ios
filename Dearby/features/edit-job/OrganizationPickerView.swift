import SwiftUI

/// 조직 고르기(시안 "조직 고르기"): 검색창 → 결과 묶음(로고 · 이름 · 위치, 오른쪽 라디오) → 검색어를 이름으로 넣는 줄 → 아래 `고르기`.
/// 하나를 골라 `고르기`를 누르면 `onPick`으로 돌려준다
struct OrganizationPickerView: View {
  @Environment(SessionStore.self) private var session
  @State private var model: OrganizationPickerModel
  let onPick: (CurrentJobDraft.Organization) -> Void
  /// 목록에 없는 이름으로 넣기를 둘지(소속 인증처럼 확인된 조직만 고르는 곳은 끈다)
  private let allowsNamed: Bool
  private let prompt: String

  init(
    current: CurrentJobDraft.Organization?, allowsNamed: Bool = true, prompt: String = "조직 검색",
    onPick: @escaping (CurrentJobDraft.Organization) -> Void
  ) {
    _model = State(initialValue: OrganizationPickerModel(current: current))
    self.allowsNamed = allowsNamed
    self.prompt = prompt
    self.onPick = onPick
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 12) {
        if !model.items.isEmpty {
          DearbyGroup {
            ForEach(model.items) { item in
              Button {
                model.select(item)
              } label: {
                OrganizationResultRow(item: item, isSelected: model.isSelected(item))
              }
              .buttonStyle(.dearbyPress)
              .accessibilityAddTraits(model.isSelected(item) ? .isSelected : [])
            }
          }
          // 목록 끝이 화면에 들어오면 다음 쪽을 받는다(줄마다 걸면 끝 줄이 바로 만들어져 모든 쪽을 한꺼번에 받는다)
          if model.hasMore {
            Color.clear
              .frame(height: 1)
              .onScrollVisibilityChange(threshold: 0.1) { isVisible in
                if isVisible { Task { await model.loadMore(using: session) } }
              }
          }
        }
        if allowsNamed, model.offersNamedRow {
          DearbyGroup {
            Button {
              model.selectNamed()
            } label: {
              DearbyGroupRow(minHeight: 48) {
                Label("'\(model.trimmedQuery)' 이름으로 넣기", systemImage: "plus.circle")
                  .dearbyText(.body)
                  .foregroundStyle(Color.accentColor)
                  .lineLimit(1)
              } trailing: {
                DearbyRadio(isSelected: model.isNamedSelected)
              }
            }
            .buttonStyle(.dearbyPress)
            .accessibilityAddTraits(model.isNamedSelected ? .isSelected : [])
          }
        }
        if case .failed(let message) = model.status {
          Text(message)
            .dearbyText(.body)
            .foregroundStyle(Color(.danger))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.top, 12)
    }
    .scrollDismissesKeyboard(.interactively)
    .background(Color(.screenBackground))
    .searchable(
      text: $model.query, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt
    )
    .overlay {
      if case .searching = model.status, model.items.isEmpty { ProgressView() }
    }
    .task(id: model.trimmedQuery) { await model.search(using: session) }
    .safeAreaInset(edge: .bottom) {
      DearbyBottomCTAButton(title: "고르기", isEnabled: model.canPick) {
        if let selection = model.selection { onPick(selection) }
      }
    }
    .dearbyLeadingTitle("조직")
  }
}

/// 조직 검색 결과 한 줄: 로고 타일 34 | 이름(기업집단이면 `그룹` 표시) + 위치 | 라디오
private struct OrganizationResultRow: View {
  let item: OrganizationSummary
  let isSelected: Bool

  var body: some View {
    DearbyGroupRow(minHeight: 52) {
      HStack(spacing: 12) {
        OrganizationThumbnail(organization: item, size: 34)
        VStack(alignment: .leading, spacing: 1) {
          HStack(spacing: 6) {
            Text(item.name)
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
              .lineLimit(1)
            if item.isBusinessGroup {
              Text("그룹")
                .font(.dearby(.micro))
                .foregroundStyle(Color(.textSecondary))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .overlay { Capsule().strokeBorder(Color(.divider), lineWidth: 1) }
                .fixedSize()
            }
          }
          if let subtitle = item.subtitle {
            Text(subtitle)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(1)
          }
        }
        .padding(.vertical, 8)
      }
    } trailing: {
      DearbyRadio(isSelected: isSelected)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      [item.name, item.isBusinessGroup ? "그룹" : nil, item.subtitle].compactMap { $0 }.joined(
        separator: ", "))
  }
}
