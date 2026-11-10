import SwiftUI

extension ProfileService {
  /// 서비스 로고(단색 템플릿 asset, 출처는 README "서비스 로고"). 디스코드는 로그인 버튼에서 쓰는 공식 심볼과 같은 그림이다
  var logo: ImageResource {
    switch self {
    case .discord: .discordSymbol
    case .line: .logoLINE
    case .whatsapp: .logoWhatsApp
    case .github: .logoGitHub
    case .linkedin: .logoLinkedIn
    case .behance: .logoBehance
    case .pinterest: .logoPinterest
    case .threads: .logoThreads
    case .tiktok: .logoTikTok
    case .facebook: .logoFacebook
    case .x: .logoX
    case .instagram: .logoInstagram
    case .notion: .logoNotion
    }
  }
}
