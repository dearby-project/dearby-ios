import Foundation

/// 전화 표기. 휴대폰 인증으로 넣은 번호는 Firebase가 준 국제 형식(`+821012345678`) 그대로 저장된다(서버 phone-verification.md).
/// 화면은 이것을 국내 표기로 보이고, 서버에는 받은 값을 그대로 보낸다
nonisolated enum ProfilePhone {
  /// `+82` 뒤에 숫자 10자리인 번호만 `010-1234-5678`로 바꾼다. 그 밖의 값은 그대로 돌려준다
  static func display(_ value: String) -> String {
    let national = value.dropFirst(3)
    guard value.hasPrefix("+82"), national.count == 10,
      national.allSatisfy({ $0.isASCII && $0.isNumber })
    else { return value }
    return "0\(national.prefix(2))-\(national.dropFirst(2).prefix(4))-\(national.suffix(4))"
  }
}
