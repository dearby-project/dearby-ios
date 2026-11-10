import SwiftUI

/// 조직의 정사각 썸네일: 보여 줄 로고(상위 조직에서 이어 온 것 포함) → 브랜드 색(없으면 청록) 바탕에 첫 글자
struct OrganizationThumbnail: View {
  let organization: OrganizationSummary
  var size: CGFloat = 64

  var body: some View {
    DearbyLogoTile(
      logoURL: URL.web(organization.logoUrl), tint: HexColor(organization.brandColor),
      initial: organization.initial ?? String(organization.name.prefix(1)), size: size)
  }
}
