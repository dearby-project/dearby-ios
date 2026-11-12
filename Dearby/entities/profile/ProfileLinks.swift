import Foundation

/// 아이콘 줄에 로고로 보이는 서비스. 서버의 소셜 링크 종류(GitHub · LinkedIn …)와 프로필로 잇는 연락처 종류
/// (Instagram · 디스코드 · LINE · WhatsApp)가 한 목록에 있다. API의 자리(소셜 링크 · 연락처 배열)와 화면의 묶음은 따로다.
/// case 순서가 아이콘 줄의 순서다: 연락처 묶음(디스코드 · LINE · WhatsApp)이 먼저, SNS 묶음은 연결한 GitHub가 먼저이고
/// 서버 순서를 따르되 Instagram이 Notion 앞에 온다(웹 `entities/profile/lib/link.ts`와 같다).
nonisolated enum ProfileService: String, CaseIterable, Sendable {
  case discord, line, whatsapp
  case github, linkedin, behance, pinterest, threads, tiktok, facebook, x, instagram, notion

  /// 화면의 묶음. 메신저 · 통화가 주류면 연락처, 피드에 콘텐츠를 공유하면 SNS(2026-11-10 사용자 결정).
  /// Instagram은 API에서는 연락처지만 화면에서는 SNS다. 종류가 늘면 이 표에 한 줄을 더한다
  enum Group: Sendable {
    case contact, sns

    var label: String {
      switch self {
      case .contact: "연락처"
      case .sns: "SNS"
      }
    }
  }

  var group: Group {
    switch self {
    case .discord, .line, .whatsapp: .contact
    default: .sns
    }
  }

  /// 화면 읽기 이름이자 말풍선
  var label: String {
    switch self {
    case .discord: "디스코드"
    case .line: "LINE"
    case .whatsapp: "WhatsApp"
    case .github: "GitHub"
    case .linkedin: "LinkedIn"
    case .behance: "Behance"
    case .pinterest: "Pinterest"
    case .threads: "Threads"
    case .tiktok: "TikTok"
    case .facebook: "Facebook"
    case .x: "X"
    case .instagram: "Instagram"
    case .notion: "Notion"
    }
  }
}

/// 아이콘 줄의 칸 하나
nonisolated struct ProfileLinkItem: Identifiable, Equatable, Sendable {
  enum Icon: Equatable, Sendable {
    case service(ProfileService)
    /// 사용자가 직접 넣은 링크
    case link
  }

  let id: String
  let icon: Icon
  /// 화면 읽기 이름. 서비스는 서비스 이름, 직접 넣은 링크는 제목(없으면 호스트)
  let label: String
  let url: URL
}

/// 아이콘 줄의 묶음. 칸이 없는 묶음은 만들지 않는다(빈 라벨을 그리지 않게)
nonisolated struct ProfileLinkGroup: Identifiable, Equatable, Sendable {
  let group: ProfileService.Group
  let items: [ProfileLinkItem]

  var id: String { group.label }
}

/// 이메일 · 전화 줄
nonisolated struct ProfileContactRow: Identifiable, Equatable, Sendable {
  enum Kind: Sendable {
    case email, phone
  }

  let kind: Kind
  let value: String
  /// 메일 쓰기 · 전화 걸기 주소
  let url: URL?

  var id: String { kind == .email ? "email" : "phone" }
  var label: String { kind == .email ? "이메일" : "전화" }
}

/// 서버가 저장한 값에서 아이콘 줄과 연락처 줄을 만든다. 주소는 서버가 아니라 앱이 붙인다(서버 profile.md "소셜 링크" · "연락처").
/// 응답에 아이콘으로 보일 수 없는 항목(모르는 종류, 주소를 만들 수 없는 디스코드, https가 아닌 링크)은 빠진다.
nonisolated enum ProfileLinks {
  /// 연락처 묶음 → SNS 묶음(끝에 사용자가 넣은 링크) 순서
  static func groups(
    socialLinks: [SocialLink], contacts: [Contact], links: [ProfileLink]
  ) -> [ProfileLinkGroup] {
    var urls: [ProfileService: URL] = [:]
    for link in socialLinks {
      guard let service = ProfileService(rawValue: link.type), service.group == .sns,
        let url = socialURL(service, username: link.username, pageURL: link.url)
      else { continue }
      urls[service] = url
    }
    for contact in contacts {
      guard let service = ProfileService(rawValue: contact.type), let url = contactURL(contact)
      else { continue }
      urls[service] = url
    }
    let custom = links.compactMap { link -> ProfileLinkItem? in
      guard let url = URL.web(link.url) else { return nil }
      return ProfileLinkItem(
        id: link.url, icon: .link, label: link.title ?? url.host() ?? link.url, url: url)
    }
    return [ProfileService.Group.contact, .sns].compactMap { group in
      let services = ProfileService.allCases.filter { $0.group == group }.compactMap {
        service -> ProfileLinkItem? in
        urls[service].map {
          ProfileLinkItem(
            id: service.rawValue, icon: .service(service), label: service.label, url: $0)
        }
      }
      let items = services + (group == .sns ? custom : [])
      return items.isEmpty ? nil : ProfileLinkGroup(group: group, items: items)
    }
  }

  /// 이메일 · 전화 줄(서버 순서). 값이 비어 있으면 뺀다
  static func contactRows(_ contacts: [Contact]) -> [ProfileContactRow] {
    contacts.compactMap { contact in
      guard let value = contact.value, !value.isEmpty else { return nil }
      switch contact.type {
      case "email":
        return ProfileContactRow(kind: .email, value: value, url: URL(string: "mailto:\(value)"))
      case "phone":
        // 걸기 주소에는 숫자와 +만 남긴다
        let number = value.filter { $0.isASCII && ($0.isNumber || $0 == "+") }
        return ProfileContactRow(
          kind: .phone, value: ProfilePhone.display(value), url: URL(string: "tel:\(number)"))
      default:
        return nil
      }
    }
  }

  // MARK: 주소 만들기

  /// 소셜 링크 종류마다 사용자 이름 앞에 붙는 주소(서버 profile.md "소셜 링크"). Threads · TikTok은 `@`가 붙는다
  private static let socialBases: [ProfileService: String] = [
    .github: "https://github.com/",
    .linkedin: "https://www.linkedin.com/in/",
    .behance: "https://www.behance.net/",
    .pinterest: "https://www.pinterest.com/",
    .threads: "https://www.threads.com/@",
    .tiktok: "https://www.tiktok.com/@",
    .facebook: "https://www.facebook.com/",
    .x: "https://x.com/",
  ]

  private static func socialURL(_ service: ProfileService, username: String?, pageURL: String?)
    -> URL?
  {
    if service == .notion { return URL.web(pageURL) }
    guard let base = socialBases[service], let username, !username.isEmpty else { return nil }
    return URL(string: base + component(username))
  }

  /// 프로필 · 대화로 잇는 연락처 주소. 디스코드는 사용자 이름 주소가 없어 사용자 id로 만든다(없으면 아이콘을 보이지 않는다)
  private static func contactURL(_ contact: Contact) -> URL? {
    guard let service = ProfileService(rawValue: contact.type) else { return nil }
    switch service {
    case .discord:
      guard let id = contact.externalId, !id.isEmpty else { return nil }
      return URL(string: "https://discord.com/users/" + component(id))
    case .instagram:
      return value(of: contact).flatMap {
        URL(string: "https://www.instagram.com/" + component($0))
      }
    case .line:
      return value(of: contact).flatMap { URL(string: "https://line.me/R/ti/p/~" + component($0)) }
    case .whatsapp:
      return value(of: contact).flatMap { URL(string: "https://wa.me/" + component($0)) }
    default:
      return nil
    }
  }

  private static func value(of contact: Contact) -> String? {
    contact.value.flatMap { $0.isEmpty ? nil : $0 }
  }

  /// 주소 한 조각으로 넣는 값의 인코딩(JavaScript `encodeURIComponent`와 같은 문자만 그대로 둔다).
  /// 라틴 외 글자가 든 LinkedIn 이름도 있어 사용자 이름은 늘 인코딩한다
  private static let unreserved = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")

  private static func component(_ text: String) -> String {
    text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? text
  }
}
