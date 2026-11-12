import SwiftUI

/// 스와이프로 지우는 대상
enum ProfileEntryDeletion {
  case entry(ProfileEntryKind)
  case link(String)
}

/// 연락처 · SNS · 링크 묶음(웹 `ContactGroup` · `SocialLinkGroup` · `LinkGroup`과 같은 뜻): 넣은 것만 줄로
/// (아이콘 · 값 | 비공개면 자물쇠), 맨 아래 "추가" 줄. 줄을 누르면 고치기 시트이고 밀면 지운다.
/// 연결해서 들어오는 GitHub · 디스코드는 공개 여부만 바꾸는 시트이며 밀어 지우지 못한다.
/// 인증을 거친 이메일 · 전화는 값 오른쪽에 "인증됨"을 보인다(시안 ㉗-b). 인증 안 된 값에는 아무것도 붙이지 않는다
struct ProfileEntrySections: View {
  let profile: MyProfile
  @Binding var sheet: ProfileEditSheet?
  let onSwipeDelete: (ProfileEntryDeletion) -> Void
  /// 아이콘 칸(로고 · 기호)은 글자와 함께 커진다
  @ScaledMetric private var iconSize: CGFloat = 20

  var body: some View {
    group(.contact)
    group(.sns)
    linkSection
  }

  private func group(_ group: ProfileService.Group) -> some View {
    Section {
      ForEach(ProfileEditing.items(in: group, of: profile)) { item in
        Button {
          sheet = item.kind.isConnected ? connected(item.kind) : .entry(item.kind)
        } label: {
          row(
            icon: item.kind.icon, title: shown(item), isPublic: item.isPublic,
            isVerified: item.isVerified)
        }
        .accessibilityLabel("\(item.kind.label) \(shown(item))")
        .accessibilityValue(
          [item.isPublic ? "공개" : "비공개", item.isVerified ? "인증됨" : nil].compactMap { $0 }
            .joined(separator: ", ")
        )
        .accessibilityHint("\(item.kind.label) 고치기 시트를 열어요")
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
          if !item.kind.isConnected {
            Button(role: .destructive) {
              onSwipeDelete(.entry(item.kind))
            } label: {
              Label("지우기", systemImage: "trash")
            }
          }
        }
      }
      addRow(
        addable: ProfileEditing.addable(in: group, of: profile), title: "\(group.label) 추가")
    } header: {
      Text(group.label)
    }
    .dearbyRowSurface()
  }

  /// 줄에 보이는 값. Notion은 페이지 주소에서 스킴을 떼고 전화는 국내 표기로 보인다
  private func shown(_ item: ProfileEntryItem) -> String {
    if item.kind == .phone { return ProfilePhone.display(item.value) }
    return item.kind.isPageURL ? Self.display(item.value) : item.value
  }

  private func connected(_ kind: ProfileEntryKind) -> ProfileEditSheet {
    if case .service(let service) = kind { .connected(service) } else { .entry(kind) }
  }

  @ViewBuilder
  private func addRow(addable: [ProfileEntryKind], title: String) -> some View {
    if addable.count == 1, let only = addable.first {
      Button {
        sheet = .entry(only)
      } label: {
        addLabel(title)
      }
    } else if addable.count > 1 {
      Menu {
        ForEach(addable) { kind in
          Button {
            sheet = .entry(kind)
          } label: {
            Label {
              Text(kind.label)
            } icon: {
              kind.icon
            }
          }
        }
      } label: {
        addLabel(title)
      }
    }
  }

  private func addLabel(_ title: String) -> some View {
    Label(title, systemImage: "plus.circle")
      .foregroundStyle(Color.accentColor)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(.rect)
  }

  // MARK: 링크

  private var linkSection: some View {
    Section {
      ForEach(profile.links, id: \.url) { link in
        Button {
          sheet = .link(link.url)
        } label: {
          HStack(spacing: 12) {
            Image(systemName: "link")
              .foregroundStyle(.primary)
              .frame(width: 22)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
              Text(link.title ?? Self.display(link.url)).lineLimit(1)
              if link.title != nil {
                Text(Self.display(link.url))
                  .font(.dearby(.caption))
                  .foregroundStyle(Color(.textSecondary))
                  .lineLimit(1)
              }
            }
            .foregroundStyle(Color(.textPrimary))
            Spacer(minLength: 8)
            if link.isPublic != true { privateMark }
          }
          .contentShape(.rect)
        }
        .accessibilityLabel("링크 \(link.title ?? Self.display(link.url))")
        .accessibilityValue(link.isPublic == true ? "공개" : "비공개")
        .accessibilityHint("링크 고치기 시트를 열어요")
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
          Button(role: .destructive) {
            onSwipeDelete(.link(link.url))
          } label: {
            Label("지우기", systemImage: "trash")
          }
        }
      }
      if profile.links.count < ProfileLimits.links {
        Button {
          sheet = .newLink
        } label: {
          addLabel("링크 추가")
        }
      }
    } header: {
      Text("링크")
    }
    .dearbyRowSurface()
  }

  private static func display(_ url: String) -> String {
    url.replacing(/(?i)^https?:\/\//, with: "")
  }

  // MARK: 줄

  private func row(icon: Image, title: String, isPublic: Bool, isVerified: Bool = false)
    -> some View
  {
    HStack(spacing: 12) {
      icon
        .resizable()
        .scaledToFit()
        .frame(width: iconSize, height: iconSize)
        .foregroundStyle(.primary)
        .frame(width: iconSize + 2)
        .accessibilityHidden(true)
      Text(title)
        .foregroundStyle(Color(.textPrimary))
        .lineLimit(1)
      Spacer(minLength: 8)
      if isVerified {
        Text("인증됨")
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      }
      if !isPublic { privateMark }
    }
    .contentShape(.rect)
  }

  private var privateMark: some View {
    Image(systemName: "lock.fill")
      .font(.footnote)
      .foregroundStyle(Color(.textSecondary))
      .accessibilityHidden(true)
  }
}
