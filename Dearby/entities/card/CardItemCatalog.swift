import Foundation

/// 명함에 담을지 고르는 줄 하나
nonisolated struct CardItemOption: Identifiable, Hashable, Sendable {
  let item: CardItem
  let title: String
  /// 지금 값(전화번호, 조직 이름 등). 없으면 nil
  let detail: String?
  /// 프로필에 값이 있어 담을 수 있다. 값이 없는 하나뿐인 항목은 서버가 400으로 거절한다
  let isAvailable: Bool

  var id: String { item.key }
}

/// 고르는 줄의 묶음. 줄이 없는 묶음은 만들지 않는다
nonisolated struct CardItemSection: Identifiable, Sendable {
  let title: String
  let options: [CardItemOption]

  var id: String { title }
}

/// 내 프로필과 프로젝트에서 명함에 담을 수 있는 항목을 만든다(서버 card.md "항목"). `ref`는 프로필 응답의 값을 그대로 쓴다.
/// 묶음은 프로필 수정 화면과 같은 순서(기본 · 직업 · 연락처 · SNS · 링크)에 활동 기록과 프로젝트가 이어진다
nonisolated enum CardItemCatalog {
  static let missing = "프로필에 아직 없어요"

  static func sections(profile: MyProfile, projects: [Project]) -> [CardItemSection] {
    [
      CardItemSection(title: "기본 정보", options: basics(profile)),
      CardItemSection(title: "직업", options: jobs(profile)),
      CardItemSection(title: "연락처", options: contacts(profile, group: .contact)),
      CardItemSection(title: "SNS", options: sns(profile)),
      CardItemSection(title: "링크", options: links(profile)),
      CardItemSection(
        title: "활동 기록",
        options: [
          CardItemOption(
            item: CardItem(.participatingActivities), title: "참여 중인 활동", detail: nil,
            isAvailable: true),
          CardItemOption(
            item: CardItem(.pastActivities), title: "지난 활동", detail: nil, isAvailable: true),
        ]),
      CardItemSection(
        title: "프로젝트",
        options: projects.map {
          CardItemOption(
            item: CardItem(.project, ref: $0.id), title: $0.name,
            detail: ProjectLabels.period(from: $0.from, to: $0.to), isAvailable: true)
        }),
    ].filter { !$0.options.isEmpty }
  }

  /// 명함 목록 줄에 보이는 요약: 담은 항목의 이름을 쉼표로 잇는다. 없으면 `빈 명함`
  static func summary(of card: ProfileCard, profile: MyProfile?, projects: [Project]) -> String {
    guard !card.items.isEmpty else { return "빈 명함" }
    guard let profile else { return "항목 \(card.items.count)개" }
    let titles = Dictionary(
      sections(profile: profile, projects: projects).flatMap(\.options).map { ($0.id, $0.title) },
      uniquingKeysWith: { first, _ in first })
    let names = card.items.compactMap { titles[$0.key] }
    return names.isEmpty ? "항목 \(card.items.count)개" : names.joined(separator: ", ")
  }

  private static func basics(_ profile: MyProfile) -> [CardItemOption] {
    [
      single(.realName, "실명", value: profile.realName),
      single(.bio, "소개", value: profile.bio),
    ]
  }

  private static func jobs(_ profile: MyProfile) -> [CardItemOption] {
    var options = [
      single(.employmentStatus, "지금 상태", value: profile.knownEmploymentStatus?.label)
    ]
    options += profile.currentJobs.map { job in
      CardItemOption(
        item: CardItem(
          .currentJob, ref: job.job.map { "\(job.organization.id):\($0.id)" } ?? job.organization.id
        ),
        title: job.organization.name, detail: ProfileJobText.detail(of: job) ?? "현직업",
        isAvailable: true)
    }
    let desired = profile.desiredJobs.map(\.name).joined(separator: ", ")
    options.append(single(.desiredJobs, "희망 직무", value: desired))
    options.append(
      CardItemOption(
        item: CardItem(.jobSeeking), title: "구직 중", detail: profile.isJobSeeking ? "켜짐" : "꺼짐",
        isAvailable: true))
    return options
  }

  /// 연락처 묶음: 이메일 · 전화와 메신저(디스코드 · LINE · WhatsApp). Instagram은 API에서는 연락처지만 화면에서는 SNS다
  private static func contacts(_ profile: MyProfile, group: ProfileService.Group)
    -> [CardItemOption]
  {
    profile.contacts.compactMap { contact in
      guard let value = contact.value, !value.isEmpty else { return nil }
      let service = ProfileService(rawValue: contact.type)
      let isSNS = service?.group == .sns
      guard isSNS == (group == .sns) else { return nil }
      let title: String
      var detail = value
      switch contact.type {
      case "email": title = "이메일"
      case "phone":
        title = "전화"
        detail = ProfilePhone.display(value)
      default: title = service?.label ?? contact.type
      }
      return CardItemOption(
        item: CardItem(.contact, ref: contact.type), title: title, detail: detail,
        isAvailable: true)
    }
  }

  private static func sns(_ profile: MyProfile) -> [CardItemOption] {
    let social = profile.socialLinks.compactMap { link -> CardItemOption? in
      let value = (link.username ?? "").isEmpty ? link.url : link.username
      guard let value, !value.isEmpty else { return nil }
      return CardItemOption(
        item: CardItem(.socialLink, ref: link.type),
        title: ProfileService(rawValue: link.type)?.label ?? link.type,
        detail: value.replacing(/(?i)^https?:\/\//, with: ""), isAvailable: true)
    }
    return social + contacts(profile, group: .sns)
  }

  private static func links(_ profile: MyProfile) -> [CardItemOption] {
    profile.links.map { link in
      let address = link.url.replacing(/(?i)^https?:\/\//, with: "")
      let title = (link.title ?? "").isEmpty ? address : link.title ?? address
      return CardItemOption(
        item: CardItem(.link, ref: link.url), title: title,
        detail: title == address ? nil : address, isAvailable: true)
    }
  }

  /// 하나뿐인 항목. 값이 없으면 담을 수 없는 줄로 보인다
  private static func single(_ kind: CardItemKind, _ title: String, value: String?)
    -> CardItemOption
  {
    let value = value.flatMap { $0.isEmpty ? nil : $0 }
    return CardItemOption(
      item: CardItem(kind), title: title, detail: value ?? missing, isAvailable: value != nil)
  }
}
