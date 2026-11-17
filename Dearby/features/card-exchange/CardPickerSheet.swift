import SwiftUI

/// 건넬 명함 고르기 시트(내 QR의 명함 칩, 찍기의 건넬 명함). 내 명함을 기본 명함부터 보이고 고르면 닫힌다.
/// 맨 아래 "내 명함 관리"는 시트를 닫고 부르는 화면이 관리 화면으로 보낸다
struct CardPickerSheet: View {
  let selectedID: String?
  let onPick: (ProfileCard) -> Void
  var onManage: (() -> Void)?
  /// 시트 제목. 내 QR은 `건넬 명함`, 받은 명함의 나도 명함 주기는 `줄 명함`
  var title = "건넬 명함"

  @Environment(CardsStore.self) private var cards
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 0) {
          switch cards.status {
          case .loaded(let list):
            DearbyGroupSection {
              ForEach(list) { card in
                Button {
                  onPick(card)
                  dismiss()
                } label: {
                  CardSummaryRow(
                    card: card,
                    summary: CardItemCatalog.summary(
                      of: card, profile: profile.status.loadedProfile, projects: projects.projects)
                  ) {
                    DearbyRadio(isSelected: card.id == selectedID)
                  }
                }
                .accessibilityAddTraits(card.id == selectedID ? .isSelected : [])
              }
            }
            if let onManage {
              DearbyGroupSection {
                Button {
                  dismiss()
                  onManage()
                } label: {
                  DearbyValueRow(title: "내 명함 관리", value: nil)
                }
              }
            }
          case .failed:
            DearbyFailureRow(message: "명함을 불러오지 못했어요", retryTitle: "다시 불러오기", centered: true) {
              Task { await cards.load() }
            }
            .padding(.top, 40)
          case .unknown, .loading:
            ProgressView().padding(.top, 40)
          }
        }
        .buttonStyle(.dearbyPress)
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 24)
      }
      .background(Color(.screenBackground))
      .dearbyLeadingTitle(title)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
        .sharedBackgroundVisibility(.hidden)
      }
    }
    .presentationDetents([.medium, .large])
    .task {
      // 요약 줄의 프로젝트 이름에 쓴다
      if case .loaded = projects.status {} else { await projects.load() }
    }
    .task { await cards.load() }
  }
}

/// 명함 한 줄: 이름(+ `기본` 배지)과 담은 항목 요약, 오른쪽은 부르는 쪽이 정한다(라디오 · 꺾쇠)
struct CardSummaryRow<Trailing: View>: View {
  let card: ProfileCard
  let summary: String
  @ViewBuilder let trailing: Trailing

  var body: some View {
    DearbyGroupRow(minHeight: 56) {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 6) {
          Text(card.name)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(1)
          if card.isDefault { DearbyBadge("기본", kind: .mint) }
        }
        Text(summary)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(2)
      }
      .padding(.vertical, 8)
    } trailing: {
      trailing
    }
    .accessibilityElement(children: .combine)
  }
}
