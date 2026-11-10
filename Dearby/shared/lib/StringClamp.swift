import Foundation

extension String {
  /// 유니코드 문자(서버가 세는 code point) 기준으로 `limit`자까지만 남긴다
  nonisolated func clamped(toScalars limit: Int) -> String {
    guard unicodeScalars.count > limit else { return self }
    return String(String.UnicodeScalarView(unicodeScalars.prefix(limit)))
  }
}
