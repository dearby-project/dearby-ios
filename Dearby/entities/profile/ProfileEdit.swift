import Foundation

// 프로필 수정(서버 profile.md "고치기: PATCH /v1/profiles/me")의 요청 본문, 입력 정리, 한 항목만 바꾼 배열 만들기.
// 서버는 보낸 칸만 바꾸고(칸을 빼면 그대로, 빈 문자열이면 비움) 소셜 링크 · 링크 · 연락처는 배열을 통째로 바꾼다.
// 그래서 항목 하나를 바꿀 때도 나머지 항목을 지금의 공개 여부와 함께 다시 보낸다(빼면 비공개가 된다).

/// 입력 한 칸의 값과 공개 여부
nonisolated struct ProfileEntry: Equatable, Sendable {
  var value: String
  var isPublic: Bool
}

/// 직접 넣은 링크 한 개의 값
nonisolated struct LinkEntry: Equatable, Sendable {
  var url: String
  var title: String?
  var isPublic: Bool
}

nonisolated struct SocialLinkInput: Encodable, Equatable, Sendable {
  let type: String
  let username: String?
  let url: String?
  let isPublic: Bool

  private enum CodingKeys: String, CodingKey {
    case type, username, url
    case isPublic = "public"
  }
}

nonisolated struct LinkInput: Encodable, Equatable, Sendable {
  let url: String
  let title: String?
  let isPublic: Bool

  private enum CodingKeys: String, CodingKey {
    case url, title
    case isPublic = "public"
  }
}

nonisolated struct ContactInput: Encodable, Equatable, Sendable {
  let type: String
  let value: String?
  let isPublic: Bool

  private enum CodingKeys: String, CodingKey {
    case type, value
    case isPublic = "public"
  }
}

/// `PATCH /v1/profiles/me` 본문. 값이 `nil`인 칸은 보내지 않는다(= 그대로). 소개를 비울 때는 빈 문자열을 보낸다.
/// `jobPublic` · `bioPublic`을 빼면 그대로이고, 값이 없는 직업 · 소개의 공개 여부는 서버가 늘 꺼 둔다.
/// 옛 자유 글 `job`은 서버가 읽지 않아 보내지 않는다
nonisolated struct ProfilePatch: Encodable, Equatable, Sendable {
  var name: String?
  /// 실명. 빈 문자열을 보내면 비운다
  var realName: String?
  /// 직업(지금 상태 · 현직업 · 희망 직무) 공개. 값이 없으면 서버가 늘 끈다
  var jobPublic: Bool?
  /// 지금 상태. 빼면 그대로이고, `.some(nil)`은 null을 보내 비운다(`imageUploadId`와 같다)
  var employmentStatus: EmploymentStatus??
  /// 현직업은 배열을 통째로 바꾼다(빈 배열이면 모두 지움). 항목에서 `rankId`를 빼면 그 직급이 지워진다
  var currentJobs: [CurrentJobInput]?
  /// 희망 직무(분류 id, 고른 순서). 통째로 바꾸고 빈 배열이면 모두 지운다
  var desiredJobIds: [String]?
  /// 구직 중. 지금 상태와 따로 켠다
  var jobSeeking: Bool?
  var bio: String?
  var bioPublic: Bool?
  var socialLinks: [SocialLinkInput]?
  var links: [LinkInput]?
  var contacts: [ContactInput]?
  /// 파일을 올려 받은 업로드 id로 사진을 바꾼다(서버 profile.md "사진"). 빼면 그대로이고, `.some(nil)`은 null을 보내 사진을 지운다
  /// (`ProfilePatch(imageUploadId: nil)`은 `.none`으로 읽혀 아무것도 보내지 않으니 지울 때는 `.some(nil)`을 적는다)
  var imageUploadId: String??
}

/// 서버 규칙의 길이(서버 profile.md "항목"). 글자 수는 유니코드 문자(code point) 기준이다
nonisolated enum ProfileLimits {
  static let name = 30
  static let realName = 30
  static let bio = 150
  static let bioLines = 3
  static let linkTitle = 30
  static let linkURL = 500
  static let links = 5
  /// 현직업 · 희망 직무는 각각 5개까지(서버 profile.md "직업")
  static let currentJobs = 5
  static let desiredJobs = 5
}

/// 입력 정리. 서버가 정리하는 것(앞 `@` 떼기, LINE 소문자, WhatsApp 숫자만)과 사용자 이름 규칙은 서버가 보고
/// 400의 `detail`을 보이므로 여기서 두 벌 두지 않는다. 여기는 입력 도중에 바로 고칠 수 있는 것만 한다
nonisolated enum ProfileInput {
  /// 한 줄 칸: 줄바꿈 · 제어 문자를 빼고 `max`자까지
  static func line(_ text: String, max: Int) -> String {
    String(
      String.UnicodeScalarView(
        text.unicodeScalars.filter { $0.properties.generalCategory != .control })
    )
    .clamped(toScalars: max)
  }

  /// 소개: `\r\n`은 `\n`으로, 줄바꿈은 두 번까지(세 줄), 150자까지
  static func bio(_ text: String) -> String {
    var newlines = 0
    var scalars = String.UnicodeScalarView()
    for scalar in text.replacingOccurrences(of: "\r\n", with: "\n").unicodeScalars {
      if scalar == "\n" {
        newlines += 1
        if newlines >= ProfileLimits.bioLines { continue }
        scalars.append(scalar)
      } else if scalar.properties.generalCategory != .control {
        scalars.append(scalar)
      }
    }
    return String(scalars).clamped(toScalars: ProfileLimits.bio)
  }

  /// 종류의 입력 칸 정리. 주소 앞부분이 있는 종류는 프로필 주소를 통째로 붙여 넣으면 사용자 이름만 남긴다
  static func entry(_ text: String, for kind: ProfileEntryKind) -> String {
    let cleaned = line(text, max: Int.max)
    let value = kind.urlPrefix == nil ? cleaned : username(from: cleaned, for: kind)
    return value.clamped(toScalars: kind.maxInput)
  }

  /// 붙여 넣은 프로필 주소에서 사용자 이름을 꺼낸다(서버는 주소를 받지 않는다). 스킴 · www · m · mobile, 쿼리 · 조각, 끝 `/`, 앞 `@`를 떼고
  /// 앞부분 뒤가 한 칸일 때만 꺼내며 다른 꼴(공유 링크 등)은 그대로 두어 서버가 알린다. Facebook은 `profile.php?id=숫자`의 숫자를 꺼내고,
  /// 라틴 외 글자가 든 LinkedIn 이름은 주소에서 퍼센트 인코딩돼 있어 풀어서 돌려준다(서버는 인코딩된 값을 받지 않는다)
  static func username(from text: String, for kind: ProfileEntryKind) -> String {
    guard let prefix = kind.urlPrefix else { return text }
    var rest = Substring(text.trimmingCharacters(in: .whitespacesAndNewlines))
    for scheme in ["https://", "http://"] where rest.lowercased().hasPrefix(scheme) {
      rest = rest.dropFirst(scheme.count)
      break
    }
    for host in ["www.", "m.", "mobile."] where rest.lowercased().hasPrefix(host) {
      rest = rest.dropFirst(host.count)
      break
    }
    let withoutFragment = rest.prefix { $0 != "#" }
    let path = withoutFragment.prefix { $0 != "?" }
    let query = withoutFragment.dropFirst(path.count + 1)
    let address = path.lowercased()

    if prefix == "facebook.com/", address == "facebook.com/profile.php" {
      let id = URLComponents(string: "?" + query)?.queryItems?.first { $0.name == "id" }?.value
      return id.flatMap { $0.isEmpty ? nil : $0 } ?? text
    }
    guard
      let start = [prefix, kind.oldURLPrefix].compactMap({ $0 }).first(where: {
        address.hasPrefix($0.lowercased())
      })
    else { return text }
    var name = path.dropFirst(start.count)
    while name.hasSuffix("/") { name = name.dropLast() }
    if name.hasPrefix("@") { name = name.dropFirst() }
    if name.isEmpty || name.contains("/") { return text }
    return String(name).removingPercentEncoding ?? String(name)
  }

  /// 스킴이 없으면 `https://`를 붙인다(서버는 스킴을 붙여 주지 않는다. 시안은 `notion.so/…`처럼 스킴 없이 보여 준다)
  static func withScheme(_ url: String) -> String {
    let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty || trimmed.wholeMatch(of: /(?i)[a-z][a-z0-9+.\-]*:\/\/.*/) != nil {
      return trimmed
    }
    return "https://" + trimmed
  }
}

/// 줄로 보이는 항목 한 개
nonisolated struct ProfileEntryItem: Identifiable, Equatable, Sendable {
  let kind: ProfileEntryKind
  /// 서버에 저장된 값: 사용자 이름 · 번호 · Notion은 페이지 주소(스킴 포함). 줄에서 스킴을 떼는 것은 그리는 쪽이 한다
  let value: String
  let isPublic: Bool
  /// 인증을 거친 값(이메일 · 전화만 true일 수 있다)
  let isVerified: Bool

  var id: String { kind.apiType }
}

/// 내 프로필에서 항목을 읽고, 한 항목만 바꾼 배열 본문을 만든다. 본문은 보내는 순간의 `latest` 프로필에 얹는다
nonisolated enum ProfileEditing {
  static func item(for kind: ProfileEntryKind, in profile: MyProfile) -> ProfileEntryItem? {
    switch kind.slot {
    case .contact:
      guard let contact = profile.contacts.first(where: { $0.type == kind.apiType }),
        let value = contact.value, !value.isEmpty
      else { return nil }
      return ProfileEntryItem(
        kind: kind, value: value, isPublic: contact.isPublic ?? false,
        isVerified: contact.verified == true)
    case .socialLink:
      guard let link = profile.socialLinks.first(where: { $0.type == kind.apiType }),
        let value = kind.isPageURL ? link.url : link.username, !value.isEmpty
      else { return nil }
      return ProfileEntryItem(
        kind: kind, value: value, isPublic: link.isPublic ?? false, isVerified: false)
    }
  }

  /// 묶음의 넣은 항목(종류 순서)
  static func items(in group: ProfileService.Group, of profile: MyProfile) -> [ProfileEntryItem] {
    ProfileEntryKind.kinds(in: group).compactMap { item(for: $0, in: profile) }
  }

  /// 묶음에 더할 수 있는 종류: 아직 넣지 않았고 값을 입력하는 종류. 연결해서 들어오는 종류와 인증으로만 넣는 종류는 여기서 더하지 않는다
  static func addable(in group: ProfileService.Group, of profile: MyProfile) -> [ProfileEntryKind] {
    ProfileEntryKind.kinds(in: group).filter {
      !$0.isConnected && !$0.isVerifiedOnly && item(for: $0, in: profile) == nil
    }
  }

  /// `kind`를 `entry`로 바꾼 본문. `entry`가 `nil`이거나 값이 비면 그 종류를 뺀다.
  /// 연결해서 넣는 GitHub(소셜 링크)와 디스코드(연락처)는 보내면 400이라 늘 뺀다. 앱이 모르는 종류는 지우지 않고 그대로 보낸다
  static func setting(_ entry: ProfileEntry?, for kind: ProfileEntryKind, in profile: MyProfile)
    -> ProfilePatch
  {
    let value = entry?.value.trimmingCharacters(in: .whitespacesAndNewlines)
    // Notion은 페이지 주소라 링크처럼 스킴이 없으면 `https://`를 붙인다
    var changed: (value: String, isPublic: Bool)?
    if let entry, let value, !value.isEmpty {
      changed = (kind.isPageURL ? ProfileInput.withScheme(value) : value, entry.isPublic)
    }
    switch kind.slot {
    case .contact:
      var contacts = profile.contacts
        .filter { $0.type != ProfileService.discord.rawValue && $0.type != kind.apiType }
        .map { ContactInput(type: $0.type, value: $0.value, isPublic: $0.isPublic ?? false) }
      if let (value, isPublic) = changed {
        contacts.append(ContactInput(type: kind.apiType, value: value, isPublic: isPublic))
      }
      return ProfilePatch(contacts: contacts)
    case .socialLink:
      var links = profile.socialLinks
        .filter { $0.type != ProfileService.github.rawValue && $0.type != kind.apiType }
        .map {
          SocialLinkInput(
            type: $0.type, username: $0.username, url: $0.url, isPublic: $0.isPublic ?? false)
        }
      if let (value, isPublic) = changed {
        links.append(
          SocialLinkInput(
            type: kind.apiType, username: kind.isPageURL ? nil : value,
            url: kind.isPageURL ? value : nil, isPublic: isPublic))
      }
      return ProfilePatch(socialLinks: links)
    }
  }

  /// 링크 배열 본문. `original`(고치기 · 지우기 대상의 주소)이 없으면 끝에 더한다. 앞 저장으로 순서가 밀릴 수 있어 주소로 다시 찾고,
  /// 그 링크가 이미 없으면(다른 곳에서 지워짐) `nil`이다 = 보낼 것이 없다
  static func settingLink(_ link: LinkEntry?, replacing original: String?, in profile: MyProfile)
    -> ProfilePatch?
  {
    var links = profile.links.map {
      LinkInput(url: $0.url, title: $0.title, isPublic: $0.isPublic ?? false)
    }
    let next = link.map {
      LinkInput(
        url: ProfileInput.withScheme($0.url),
        title: $0.title.flatMap {
          let title = $0.trimmingCharacters(in: .whitespacesAndNewlines)
          return title.isEmpty ? nil : title
        }, isPublic: $0.isPublic)
    }
    if let original {
      guard let index = links.firstIndex(where: { $0.url == original }) else { return nil }
      if let next { links[index] = next } else { links.remove(at: index) }
    } else if let next {
      links.append(next)
    }
    return ProfilePatch(links: links)
  }
}

extension MyProfile {
  /// GitHub(소셜 링크) 또는 디스코드(연락처)의 공개 여부만 바꾼 프로필. 두 곳은 항목 하나만 돌려주는 따로 부르는 API라서 로컬에서 치환한다
  nonisolated func settingPublic(_ isPublic: Bool, for service: ProfileService) -> MyProfile {
    MyProfile(
      handle: handle, name: name, realName: realName, jobPublic: jobPublic,
      employmentStatus: employmentStatus,
      currentJobs: currentJobs, desiredJobs: desiredJobs, jobSeeking: jobSeeking, bio: bio,
      bioPublic: bioPublic,
      socialLinks: service == .github
        ? socialLinks.map {
          $0.type == service.rawValue
            ? SocialLink(type: $0.type, username: $0.username, url: $0.url, isPublic: isPublic)
            : $0
        } : socialLinks,
      links: links,
      contacts: service == .discord
        ? contacts.map {
          $0.type == service.rawValue
            ? Contact(
              type: $0.type, value: $0.value, externalId: $0.externalId, isPublic: isPublic,
              verified: $0.verified)
            : $0
        } : contacts,
      joinedAt: joinedAt, imageUrl: imageUrl)
  }
}

/// 저장하지 못했을 때 사용자에게 보이는 문구
nonisolated enum ProfileSaveFailure {
  static let fallback = "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"

  /// 로그인이 끝난 경우(`SessionError.signedOut`)는 부르는 쪽이 화면을 닫는다. 401은 세션이 refresh로 먼저 흡수한다
  static func message(for error: Error) -> String {
    switch error {
    case ProfileUpdateError.busy: return "저장하고 있어요. 잠시 뒤 다시 시도해 주세요"
    case ProfileUpdateError.notLoaded: return "프로필을 불러온 뒤 다시 시도해 주세요"
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch (error.status, error.code) {
      case (400, _): return error.detail ?? "입력한 내용을 확인해 주세요"
      case (401, _): return "로그인이 만료됐어요. 다시 로그인해 주세요"
      case (409, _): return error.detail ?? fallback
      case (429, _): return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      default: return fallback
      }
    default: return fallback
    }
  }

  /// 고치려던 대상이 없다(프로필이 사라졌거나 GitHub · 디스코드 연결이 끊김): 다시 불러와 상태를 맞추고 화면을 닫는다
  static func isProfileGone(_ error: Error) -> Bool {
    if case let error as APIError = error { return error.status == 404 }
    return false
  }

  /// 연락처를 통째로 보내는 저장인데 다른 곳에서 이메일 · 전화가 바뀌어 옛 값이 갔다(400 `*_CHANGE_REQUIRES_VERIFICATION`).
  /// 서버 문장은 이 경우에 맞지 않으니 다시 불러와 맞추고 닫는다
  static func isStaleContact(_ error: Error) -> Bool {
    guard case let error as APIError = error else { return false }
    return error.code == "EMAIL_CHANGE_REQUIRES_VERIFICATION"
      || error.code == "PHONE_CHANGE_REQUIRES_VERIFICATION"
  }
}
