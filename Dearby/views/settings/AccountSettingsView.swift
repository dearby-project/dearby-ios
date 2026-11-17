import AuthenticationServices
import SwiftUI

/// 계정(시안 ㉗-c): 핸들(누르면 바꾸기 시트 ㉗-c2) → 연결된 로그인 → 계정 삭제 → 가입일(프로필을 만든 날).
/// 패스키는 서버 결정으로 없다. 프로필이 없으면 핸들과 가입일 없이 연결된 로그인과 계정 삭제만 보인다.
/// * 연결 추가는 로그인과 같은 증표 받기(`CredentialSource`)를 쓰고 `/v1/identities/{provider}`로 보낸다
/// * 연결이 하나뿐이면 해제를 두지 않는다. 다른 곳에서 바뀌어 서버가 409 `LAST_SIGN_IN_METHOD`를 줘도 알린다
/// * 탈퇴는 확인을 받은 뒤 `DELETE /v1/users/me`, 성공하면 로그아웃된다(복구 없음)
struct AccountSettingsView: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss
  @Environment(\.webAuthenticationSession) private var webAuthenticationSession
  @Environment(\.authorizationController) private var authorizationController

  @State private var model = AccountSettingsModel()
  @State private var isChangingHandle = false
  @State private var unlinking: SignInProvider?
  @State private var isConfirmingDelete = false

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        handleSection
        loginsSection
        deleteSection
      }
      // 줄의 누름 표시는 묶음의 다른 화면과 같게 `Button`의 기본 흐림이다
      .buttonStyle(.dearbyPress)
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 40)
    }
    .background(Color(.screenBackground))
    .disabled(model.isBusy)
    .overlay {
      if model.isBusy { ProgressView() }
    }
    .dearbyLeadingTitle("계정")
    .toolbarVisibility(.hidden, for: .tabBar)
    .task(id: session.userID) { await model.load(using: session) }
    // 탈퇴 · 로그아웃으로 세션이 끝나면 위 화면이 닫히길 기대하지 않고 스스로 닫는다
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
    .sheet(isPresented: $isChangingHandle) {
      if case .loaded(let me) = profile.status { ChangeHandleSheet(current: me.handle) }
    }
    .confirmationDialog(
      unlinking.map { "\($0.displayName) 연결 해제" } ?? "", isPresented: unlinkingBinding,
      titleVisibility: .visible, presenting: unlinking
    ) { provider in
      Button("해제", role: .destructive) {
        Task { await model.unlink(provider, session: session, profile: profile) }
      }
    } message: { provider in
      Text("해제하면 \(provider.displayName)로 로그인할 수 없어요")
    }
    .confirmationDialog("계정 삭제", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
      Button("계정 삭제", role: .destructive) { Task { await model.deleteAccount(session: session) } }
    } message: {
      Text(deleteMessage)
    }
    .alert(
      model.notice?.title ?? "", isPresented: noticeBinding, presenting: model.notice
    ) { _ in
      Button("확인") {}
    } message: {
      Text($0.message)
    }
  }

  // MARK: 핸들

  @ViewBuilder private var handleSection: some View {
    switch profile.status {
    case .loaded(let me):
      DearbyGroupSection {
        Button {
          isChangingHandle = true
        } label: {
          SettingsRow(title: "핸들", systemImage: "at", value: "@\(me.handle)", showsChevron: true)
        }
      }
    case .failed:
      DearbyGroupSection {
        failureRow("프로필을 불러오지 못했어요") { await profile.load() }
      }
    case .missing, .unknown, .loading:
      EmptyView()
    }
  }

  // MARK: 연결된 로그인

  private var loginsSection: some View {
    DearbyGroupSection("연결된 로그인") {
      switch model.identities.status {
      case .loading:
        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 14)
      case .failed:
        failureRow("연결된 로그인을 불러오지 못했어요") { await model.load(using: session) }
      case .loaded(let items):
        ForEach(SignInProvider.displayOrder, id: \.rawValue) { provider in
          if let identity = items.first(where: { $0.signInProvider == provider }) {
            linkedRow(provider, identity: identity, canUnlink: items.count > 1)
          } else if model.canLink(provider, source: credentialSource) {
            Button {
              Task {
                await model.link(
                  provider, source: credentialSource, session: session, profile: profile)
              }
            } label: {
              DearbyGroupRow {
                HStack(spacing: 12) {
                  Image(systemName: "plus.circle")
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                  Text(provider.displayName)
                    .dearbyText(.bodyLarge)
                    .foregroundStyle(Color(.textPrimary))
                }
              } trailing: {
                Text("연결하기")
                  .dearbyText(.body)
                  .foregroundStyle(Color.accentColor)
              }
            }
            .accessibilityLabel("\(provider.displayName) 연결하기")
          }
        }
      }
    }
  }

  private func linkedRow(_ provider: SignInProvider, identity: Identity, canUnlink: Bool)
    -> some View
  {
    DearbyGroupRow(minHeight: 56) {
      HStack(spacing: 12) {
        Image(systemName: "checkmark.circle.fill")
          .foregroundStyle(Color.accentColor)
          .frame(width: 22)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(provider.displayName)
            .dearbyText(.bodyLarge)
            .foregroundStyle(Color(.textPrimary))
          Text(
            [identity.email ?? identity.displayName, "연결됨"].compactMap { $0 }.joined(
              separator: " · ")
          )
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
        }
        .accessibilityElement(children: .combine)
      }
    } trailing: {
      if canUnlink {
        Button("해제", role: .destructive) { unlinking = provider }
          .buttonStyle(.borderless)
          .dearbyText(.controlLabel)
          .accessibilityLabel("\(provider.displayName) 연결 해제")
      }
    }
  }

  /// 묶음 안의 실패 줄(문구 + 다시 불러오기)
  private func failureRow(_ message: String, retry: @escaping () async -> Void) -> some View {
    DearbyFailureRow(message: message, retryTitle: "다시 불러오기") { Task { await retry() } }
      .padding(14)
  }

  private var credentialSource: CredentialSource {
    CredentialSource(
      session: session, webAuthenticationSession: webAuthenticationSession,
      authorizationController: authorizationController)
  }

  // MARK: 계정 삭제

  private var deleteSection: some View {
    VStack(spacing: 0) {
      DearbyGroupSection {
        Button(role: .destructive) {
          isConfirmingDelete = true
        } label: {
          DearbyGroupRow {
            Text("계정 삭제")
              .dearbyText(.bodyLarge)
              .foregroundStyle(Color(.danger))
              .frame(maxWidth: .infinity)
          } trailing: {
          }
        }
      }
      if case .loaded(let me) = profile.status {
        Text("\(Self.joinedDay.format(me.joinedAt)) 가입")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .padding(.horizontal, 16)
          .padding(.top, 8)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }

  /// 프로필이 없다고 확인된 때만 핸들 안내를 뺀다
  private var deleteMessage: String {
    var text =
      "되돌릴 수 없어요. 로그인 연결이 모두 끊기고 프로필과 프로젝트는 바로 보이지 않아요. 30일 뒤에는 모두 지워져요"
    if profile.status != .missing { text += "\n탈퇴해도 지금 핸들은 2년 동안 다시 쓸 수 없어요" }
    return text
  }

  // MARK: 공통

  private var noticeBinding: Binding<Bool> {
    Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })
  }

  private var unlinkingBinding: Binding<Bool> {
    Binding(get: { unlinking != nil }, set: { if !$0 { unlinking = nil } })
  }

  /// 가입일은 한국 날짜로 보인다
  private static let joinedDay = Date.FormatStyle(
    date: .long, time: .omitted, locale: Locale(identifier: "ko_KR"),
    timeZone: TimeZone(identifier: "Asia/Seoul")!)
}
