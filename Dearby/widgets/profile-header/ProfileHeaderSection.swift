import SwiftUI

/// `List` 안에 놓는 프로필 머리(시안 ㉗-a · ㉗-i): 사진(없으면 이니셜 원) 옆에 이름 · @핸들 · 직업, 아래 소개(3줄까지)와 가입 시기,
/// 그 아래 "연락처"와 "SNS" 두 묶음의 로고 버튼 줄. 보일 칸이 없는 묶음은 라벨도 그리지 않는다.
/// 가입 시기(`joinedAt`)는 내 프로필에만 있다(다른 사람 프로필에는 가입일이 오지 않는다).
/// 서비스 로고는 라이트 검정 · 다크 흰색 단색이고(각 회사 지침), 사용자가 넣은 링크는 링크 기호다.
/// 눌리면 `Link`가 시스템 방식(`openURL`)으로 연다
struct ProfileHeaderSection: View {
  let profile: any ProfileContent
  var joinedAt: Date?

  var body: some View {
    Section {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 16) {
          DearbyAvatar(name: profile.name, imageURL: URL.web(profile.imageUrl))
          VStack(alignment: .leading, spacing: 2) {
            Text(profile.name)
              .dearbyText(.title)
              .accessibilityAddTraits(.isHeader)
            Text("@\(profile.handle)")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
            if let job = ProfileJobText.summary(for: profile) {
              Text(job).dearbyText(.body).lineLimit(1).padding(.top, 2)
            }
          }
          .accessibilityElement(children: .combine)
        }
        if let bio = profile.bio {
          Text(bio)
            .dearbyText(.body)
            .lineLimit(3)
            .padding(.top, 14)
        }
        if let joinedAt {
          Label(Self.joinedText(joinedAt), systemImage: "calendar")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .padding(.top, 10)
        }
        ForEach(groups) { group in
          ProfileLinkGroupView(group: group).padding(.top, 16)
        }
      }
      .listRowSeparator(.hidden)
    }
  }

  private var groups: [ProfileLinkGroup] {
    ProfileLinks.groups(
      socialLinks: profile.socialLinks, contacts: profile.contacts, links: profile.links)
  }

  /// "2026년 10월에 가입"(서울 시각 기준)
  private static func joinedText(_ date: Date) -> String {
    let month = date.formatted(
      Date.FormatStyle(
        locale: Locale(identifier: "ko_KR"), timeZone: TimeZone(identifier: "Asia/Seoul")!
      ).year().month(.wide))
    return "\(month)에 가입"
  }
}

/// 묶음 하나: 라벨 아래 로고 버튼 줄(넘치면 다음 줄). 팀 화면의 팀원 연락처도 같은 줄을 쓴다
struct ProfileLinkGroupView: View {
  let group: ProfileLinkGroup

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(group.group.label)
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .accessibilityAddTraits(.isHeader)
      WrappingHStack(spacing: 10) {
        ForEach(group.items) { item in
          // 목록 줄 안의 버튼은 `.borderless`여야 줄 전체가 아니라 자기만 눌린다
          Link(destination: item.url) {
            LinkIcon(icon: item.icon)
              .frame(width: 40, height: 40)
              // 누르는 원이라 조작 면이다: 다크에서는 `#1F2325`에 위쪽 밝은 선이 붙어 바탕 위에서 보인다(라이트는 전과 같은 흰 면과 선)
              .background(Color(.control), in: .circle)
              .overlay { Circle().strokeBorder(Color(.divider), lineWidth: 1) }
              .dearbyTopHighlight(in: Circle())
              // 눈에 보이는 원은 40이고 누르는 자리는 44까지 넓힌다
              .frame(minWidth: 44, minHeight: 44)
              .contentShape(.rect)
          }
          .buttonStyle(.borderless)
          .accessibilityLabel(item.label)
        }
      }
    }
  }
}

private struct LinkIcon: View {
  let icon: ProfileLinkItem.Icon

  var body: some View {
    Group {
      switch icon {
      case .service(let service):
        Image(service.logo)
          .resizable()
          .scaledToFit()
          .frame(width: 20, height: 20)
      case .link:
        Image(systemName: "link")
          .font(.system(size: 17, weight: .medium))
      }
    }
    .foregroundStyle(.primary)
  }
}
