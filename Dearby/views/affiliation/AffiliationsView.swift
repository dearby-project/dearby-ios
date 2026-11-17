import SwiftUI

/// 설정 › 소속(계약 02 "조직"의 "소속" · "동아리", 서버 affiliation.md): 기관 이메일로 인증한 소속(도메인 · 기한, 지난 것은 `기한 지남`),
/// 참가 기록으로 생긴 동아리 소속(본인 기록이면 `본인이 기록함`), 내 동아리 등록 요청과 그 상태.
/// 소속 줄의 `…` 메뉴에서 다시 인증 · 지우기(묻고), 아래 `소속 추가`가 인증 시트, `동아리 등록 요청`이 요청 시트를 연다
struct AffiliationsView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = AffiliationStore()
  @State private var adding: AddTarget?
  @State private var isRequestingClub = false
  @State private var removing: Affiliation?
  @State private var toast: ToastMessage?

  /// 소속 추가 시트를 여는 값. 다시 인증이면 그 조직
  private struct AddTarget: Identifiable {
    let organization: OrganizationSummary?
    var id: String { organization?.id ?? "new" }
  }

  var body: some View {
    content
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("소속")
      .toolbarVisibility(.hidden, for: .tabBar)
      .dearbyToast($toast)
      .task(id: session.userID) { await store.load(using: session) }
      .refreshable { await store.load(using: session) }
      .sheet(item: $adding) { target in
        if let userID = session.userID {
          AffiliationAddSheet(userID: userID, store: store, organization: target.organization) {
            toast = ToastMessage("\($0.organization.name) 소속을 인증했어요")
          }
        }
      }
      .sheet(isPresented: $isRequestingClub) {
        ClubRequestSheet(store: store) { toast = ToastMessage("동아리 등록을 요청했어요") }
      }
      .confirmationDialog(
        "소속을 지울까요?", isPresented: removingBinding, titleVisibility: .visible,
        presenting: removing
      ) { (affiliation: Affiliation) in
        Button("지우기", role: .destructive) {
          Task {
            do {
              try await store.remove(affiliation, using: session)
              toast = ToastMessage("소속을 지웠어요")
            } catch {
              toast = ToastMessage((error as? AffiliationFailure)?.message ?? "지우지 못했어요")
            }
          }
        }
      } message: { (affiliation: Affiliation) in
        Text("\(affiliation.organization.name) 소속이 사라져요. 다시 인증하면 돌아와요")
      }
      #if DEBUG
        .task {
          await store.load(using: session)
          switch DebugFixtures.value("AFFILIATION") {
          case "add": adding = AddTarget(organization: nil)
          case "email":
            AffiliationAddModel.clear()
            adding = AddTarget(organization: store.mine.verified.first?.organization)
          case "sent":
            if let organization = store.mine.verified.first?.organization {
              AffiliationAddModel.seedForPreview(
                userID: DebugFixtures.userID, organization: organization)
            }
            adding = AddTarget(organization: nil)
          case "club": isRequestingClub = true
          default: break
          }
        }
      #endif
  }

  private var removingBinding: Binding<Bool> {
    Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
  }

  @ViewBuilder
  private var content: some View {
    switch store.status {
    case .loading:
      ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
    case .failed(let message):
      ContentUnavailableView {
        Label("소속을 불러오지 못했어요", systemImage: "building.2")
      } description: {
        Text(message)
      } actions: {
        Button("다시 시도") { Task { await store.load(using: session) } }
          .buttonStyle(.dearby())
      }
    case .loaded:
      ScrollView {
        VStack(spacing: 0) {
          Text("소속은 학교 · 회사 같은 조직의 이메일로 인증해요. 인증한 소속은 1년 동안 이어지고, 그 뒤에는 다시 인증해요.")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
          verifiedSection
          if !store.mine.clubs.isEmpty { clubSection }
          clubRequestSection
        }
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 24)
      }
    }
  }

  // MARK: 인증한 소속

  private var verifiedSection: some View {
    DearbyGroupSection("이메일로 인증한 소속") {
      ForEach(store.mine.verified) { affiliation in
        DearbyGroupRow(minHeight: 60) {
          VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
              Text(affiliation.organization.name)
                .dearbyText(.innerTitle)
                .foregroundStyle(Color(.textPrimary))
              if affiliation.expired {
                DearbyBadge("기한 지남", kind: .muted)
              } else if AffiliationLabels.expiresSoon(affiliation) {
                DearbyBadge("곧 기한", kind: .mint)
              }
            }
            if let path = affiliation.organization.subtitle {
              Text(path).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
            }
            Text(AffiliationLabels.detail(affiliation))
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
          .padding(.vertical, 8)
          .accessibilityElement(children: .combine)
        } trailing: {
          Menu {
            Button("다시 인증", systemImage: "arrow.clockwise") {
              adding = AddTarget(organization: affiliation.organization)
            }
            Button("지우기", systemImage: "trash", role: .destructive) { removing = affiliation }
          } label: {
            Image(systemName: "ellipsis")
              .foregroundStyle(Color(.textSecondary))
              .frame(width: 44, height: 44)
              .contentShape(.rect)
          }
          .accessibilityLabel("\(affiliation.organization.name) 소속 메뉴")
        }
      }
      Button {
        adding = AddTarget(organization: nil)
      } label: {
        DearbyAddRow(title: "소속 추가")
      }
      .buttonStyle(.dearbyPress)
    }
  }

  // MARK: 동아리

  private var clubSection: some View {
    VStack(spacing: 0) {
      DearbyGroupSection("동아리") {
        ForEach(store.mine.clubs, id: \.activity.id) { club in
          DearbyGroupRow(minHeight: 56) {
            VStack(alignment: .leading, spacing: 2) {
              HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(club.organization.name)
                  .dearbyText(.innerTitle)
                  .foregroundStyle(Color(.textPrimary))
                if club.selfRecorded { DearbyBadge("본인이 기록함", kind: .muted) }
              }
              Text(club.activity.name)
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
            }
            .padding(.vertical, 8)
            .accessibilityElement(children: .combine)
          } trailing: {
            EmptyView()
          }
        }
      }
      Text("동아리는 인증 대신 그 동아리 활동에 참가하거나 수료한 기록으로 소속이 생겨요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }
  }

  // MARK: 동아리 등록 요청

  private var clubRequestSection: some View {
    DearbyGroupSection("동아리 등록 요청") {
      ForEach(store.clubRequests) { request in
        DearbyGroupRow(minHeight: 56) {
          VStack(alignment: .leading, spacing: 2) {
            Text(request.name)
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
            if request.status == .rejected, let reason = ActivityLabels.nonEmpty(request.reason) {
              Text(reason).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
            }
          }
          .padding(.vertical, 8)
        } trailing: {
          DearbyBadge(
            AffiliationLabels.statusText(request),
            kind: request.status == .approved ? .mint : .muted)
        }
        .accessibilityElement(children: .combine)
      }
      Button {
        isRequestingClub = true
      } label: {
        DearbyAddRow(title: "동아리 등록 요청")
      }
      .buttonStyle(.dearbyPress)
    }
  }
}
