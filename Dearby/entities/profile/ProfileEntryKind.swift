import SwiftUI

/// 프로필 수정에서 한 칸을 차지하는 종류. 이메일 · 전화에 `ProfileService`(로고로 보이는 서비스)를 합친 것이다.
/// 분류(연락처 · SNS)와 순서는 `ProfileService`가 정하고, 여기는 수정에만 필요한 것(API 자리, 입력 칸 앞 주소, 안내 글)을 더한다.
/// API의 자리와 화면의 묶음은 따로다: Instagram은 화면에서는 SNS지만 본문은 `contacts`에 담는다
nonisolated enum ProfileEntryKind: Hashable, Identifiable, Sendable {
  case email, phone
  case service(ProfileService)

  /// 고치기 본문에서 이 종류가 들어가는 배열
  enum Slot: Sendable {
    case contact, socialLink
  }

  var id: String { apiType }

  /// 서버의 `type` 값
  var apiType: String {
    switch self {
    case .email: "email"
    case .phone: "phone"
    case .service(let service): service.rawValue
    }
  }

  var label: String {
    switch self {
    case .email: "이메일"
    case .phone: "전화"
    case .service(let service): service.label
    }
  }

  var group: ProfileService.Group {
    switch self {
    case .email, .phone: .contact
    case .service(let service): service.group
    }
  }

  var slot: Slot {
    switch self {
    case .email, .phone: .contact
    case .service(let service):
      switch service {
      case .discord, .line, .whatsapp, .instagram: .contact
      default: .socialLink
      }
    }
  }

  /// 연결해서 들어오는 종류(값을 입력하지 않는다). 공개 여부만 바꾼다
  var isConnected: Bool {
    self == .service(.discord) || self == .service(.github)
  }

  /// 값을 앱에서 고치지 못하는 종류. 서버가 인증을 거친 값만 받아(profile.md "이메일 바꾸기" · "전화 바꾸기") 고치기로 다른 값이나 없던 값을
  /// 보내면 400이다. 공개 여부 바꾸기와 지우기만 된다. 새 값을 넣는 인증 흐름은 아직 없다
  var isVerifiedOnly: Bool { self == .email || self == .phone }

  var isPageURL: Bool { self == .service(.notion) }

  /// 입력 칸 앞에 보이는 주소 앞부분. 주소를 통째로 붙여 넣으면 사용자 이름만 남기는 기준이기도 하다
  var urlPrefix: String? {
    guard case .service(let service) = self else { return nil }
    return switch service {
    case .linkedin: "linkedin.com/in/"
    case .behance: "behance.net/"
    case .pinterest: "pinterest.com/"
    case .threads: "threads.com/@"
    case .tiktok: "tiktok.com/@"
    case .facebook: "facebook.com/"
    case .x: "x.com/"
    case .instagram: "instagram.com/"
    case .line: "line.me/R/ti/p/~"
    default: nil
    }
  }

  /// 넘겨 주는 옛 주소 앞부분(붙여 넣을 때 함께 받는다)
  var oldURLPrefix: String? {
    guard case .service(let service) = self else { return nil }
    return switch service {
    case .threads: "threads.net/@"
    case .x: "twitter.com/"
    case .line: "line.me/ti/p/~"
    default: nil
    }
  }

  /// 입력 칸의 안내 글
  var placeholder: String {
    switch self {
    case .email: "이메일 주소"
    case .phone: "전화번호"
    case .service(let service):
      switch service {
      case .line: "LINE ID"
      case .whatsapp: "+82 10 1234 5678"
      case .notion: "페이지 주소"
      default: "사용자 이름"
      }
    }
  }

  /// 입력으로 받는 길이(서버 저장 길이보다 조금 넉넉하게. 서버가 정리한 뒤 다시 센다)
  var maxInput: Int {
    switch self {
    case .email: 254
    case .phone: 25
    case .service(let service):
      switch service {
      case .whatsapp: 25
      case .line, .instagram: 32
      case .notion: 500
      default: 100
      }
    }
  }

  /// 아이콘 줄의 순서: 연락처는 이메일 · 전화 다음에 디스코드 · LINE · WhatsApp, SNS는 `ProfileService` 순서(Instagram이 Notion 앞)
  static func kinds(in group: ProfileService.Group) -> [ProfileEntryKind] {
    let services = ProfileService.allCases.filter { $0.group == group }.map(
      ProfileEntryKind.service)
    return group == .contact ? [.email, .phone] + services : services
  }
}

extension ProfileEntryKind {
  /// 줄과 메뉴에 보이는 아이콘. 이메일 · 전화는 기호, 서비스는 단색 로고
  var icon: Image {
    switch self {
    case .email: Image(systemName: "envelope")
    case .phone: Image(systemName: "phone")
    case .service(let service): Image(service.logo)
    }
  }
}
