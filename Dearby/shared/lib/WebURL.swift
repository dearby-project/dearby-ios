import Foundation

extension URL {
  /// 바깥으로 여는 웹 주소. http · https이고 호스트가 있을 때만 만든다(서버가 거른 값이어도 앱이 한 번 더 본다)
  nonisolated static func web(_ text: String?) -> URL? {
    guard let text, let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
      let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
      url.host() != nil
    else { return nil }
    return url
  }
}

extension URL {
  /// 링크 줄에 보이는 호스트(앞의 `www.`만 뗀다)
  nonisolated var displayHost: String {
    let host = host() ?? ""
    return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
  }
}
