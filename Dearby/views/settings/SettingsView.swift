import SwiftUI

/// 설정(시안 ㉗-h, 내 프로필 탭 우상단 톱니로 push): 사진 · 이름 카드 → 계정 설정 · 소속 · 팔로우한 곳 · 차단한 사람 → 환경설정(알림 · 권한 · 화면 모드) → 리소스(스토어 리뷰 · 지원팀 문의하기)
/// → 로그아웃 → 바닥 줄(버전 · 이용약관 · 개인정보 처리방침 · 오픈소스 라이선스).
/// 맨 위 사진 · 이름 카드는 프로필 수정으로 간다. 환경설정의 첫 줄이 알림이다. 프로필이 없어도 열린다
struct SettingsView: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.openURL) private var openURL
  @Environment(\.dismiss) private var dismiss
  @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.system
  @State private var isInquiryPresented = false
  @State private var isConfirmingSignOut = false
  @State private var toast: ToastMessage?

  private let config = AppConfig.current

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        profileCard

        DearbyGroupSection {
          NavigationLink {
            AccountSettingsView()
          } label: {
            SettingsRow(title: "계정 설정", systemImage: "person.crop.circle", showsChevron: true)
          }
          NavigationLink {
            AffiliationsView()
          } label: {
            SettingsRow(title: "소속", systemImage: "building.2", showsChevron: true)
          }
          NavigationLink {
            FollowedPlacesView()
          } label: {
            SettingsRow(title: "팔로우한 곳", systemImage: "plus.circle", showsChevron: true)
          }
          NavigationLink {
            BlockedUsersView()
          } label: {
            SettingsRow(title: "차단한 사람", systemImage: "nosign", showsChevron: true)
          }
        }

        DearbyGroupSection("환경설정") {
          NavigationLink {
            NotificationSettingsView()
          } label: {
            SettingsRow(title: "알림", systemImage: "bell", showsChevron: true)
          }
          NavigationLink {
            CalendarSubscriptionView()
          } label: {
            SettingsRow(title: "캘린더 구독", systemImage: "calendar", showsChevron: true)
          }
          NavigationLink {
            PermissionsView()
          } label: {
            SettingsRow(title: "권한", systemImage: "hand.raised", showsChevron: true)
          }
          NavigationLink {
            ThemeModeView()
          } label: {
            SettingsRow(
              title: "화면 모드", systemImage: "moon", value: themeMode.label, showsChevron: true)
          }
        }

        DearbyGroupSection("리소스") {
          if let reviewURL {
            Button {
              openURL(reviewURL)
            } label: {
              SettingsRow(title: "스토어 리뷰하러 가기", systemImage: "star", isExternal: true)
            }
          }
          Button {
            isInquiryPresented = true
          } label: {
            SettingsRow(title: "지원팀 문의하기", systemImage: "bubble.left", showsChevron: true)
          }
        }

        DearbyGroupSection {
          Button {
            isConfirmingSignOut = true
          } label: {
            DearbyGroupRow {
              Text("로그아웃")
                .dearbyText(.bodyLarge)
                .foregroundStyle(Color(.textPrimary))
                .frame(maxWidth: .infinity)
            } trailing: {
            }
          }
        }

        footer
          .frame(maxWidth: .infinity)
          .padding(.top, 28)
      }
      // 줄의 누름 표시는 묶음의 다른 화면과 같게 `Button` · `NavigationLink`의 기본 흐림이다
      .buttonStyle(.dearbyPress)
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 40)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("설정")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    // 로그아웃 · 탈퇴로 세션이 끝나면 푸시 링크가 사라지길 기대하지 않고 스스로 닫는다
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
    .sheet(isPresented: $isInquiryPresented) {
      InquirySheet { toast = ToastMessage("문의를 보냈어요. 이메일로 답변드릴게요") }
    }
    .confirmationDialog("로그아웃", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
      Button("로그아웃") {
        // 이 기기로 가던 푸시를 먼저 끊는다(토큰이 있어야 지울 수 있다)
        Task {
          await PushCenter.shared.unregister(using: session)
          session.signOut()
        }
      }
    } message: {
      Text("이 기기에서 로그아웃해요")
    }
  }

  /// 사진 · 이름 카드(시안 ㉗-h): 누르면 프로필 수정. 프로필을 불러온 뒤에만 보인다
  @ViewBuilder private var profileCard: some View {
    if case .loaded(let me) = profile.status {
      DearbyGroupSection {
        NavigationLink {
          ProfileEditView()
        } label: {
          DearbyGroupRow(minHeight: 80) {
            HStack(spacing: 16) {
              DearbyAvatar(
                name: me.name, imageURL: URL.web(me.imageUrl), diameter: 56, style: .section)
              VStack(alignment: .leading, spacing: 2) {
                Text(me.name)
                  .dearbyText(.headline)
                  .foregroundStyle(Color(.textPrimary))
                Text("프로필 수정")
                  .dearbyText(.caption)
                  .foregroundStyle(Color(.textSecondary))
              }
            }
          } trailing: {
            DearbyChevron()
          }
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  /// 바닥 줄: 버전과 약관 링크. 약관 페이지는 웹에 생기기 전이라 웹 주소만 열어 둔다
  private var footer: some View {
    VStack(spacing: 6) {
      Text("Dearby \(Self.version)")
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) { policyLinks }
        VStack(spacing: 6) { policyLinks }
      }
    }
    .dearbyText(.caption)
    .foregroundStyle(Color(.textSecondary))
    .tint(Color(.textSecondary))
  }

  private var policyLinks: some View {
    ForEach(Array(Self.policies.enumerated()), id: \.offset) { index, policy in
      if index > 0 { Text("·").accessibilityHidden(true) }
      Link(policy.title, destination: config.webOrigin.appending(path: policy.path))
        .underline()
        .buttonStyle(.borderless)
    }
  }

  private static let policies = [
    (title: "이용약관", path: "terms"),
    (title: "개인정보 처리방침", path: "privacy"),
    (title: "오픈소스 라이선스", path: "licenses"),
  ]

  private var reviewURL: URL? {
    config.appStoreID.flatMap {
      URL(string: "https://apps.apple.com/app/id\($0)?action=write-review")
    }
  }

  /// `0.2.0 (2)`
  private static var version: String {
    let info = Bundle.main.infoDictionary
    let short = info?["CFBundleShortVersionString"] as? String ?? ""
    let build = info?["CFBundleVersion"] as? String
    return build.map { "\(short) (\($0))" } ?? short
  }
}
