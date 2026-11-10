/// 핸들 형식(서버 profile.md "핸들"): 영문 소문자 · 숫자 · 밑줄 묶음을 마침표 하나로 이은 3~20자.
/// 마침표는 처음 · 끝에 두거나 이어 쓸 수 없다. 대소문자는 가리지 않아 입력을 소문자로 바꿔 둔다.
nonisolated enum HandleRule {
  /// 핸들 칸 아래 형식 안내 한 줄(시안 ㉗-c2)
  static let hint = "3~20자, 영문 소문자·숫자·밑줄·마침표"

  static func isValid(_ handle: String) -> Bool {
    (3...20).contains(handle.count) && handle.wholeMatch(of: /[a-z0-9_]+(\.[a-z0-9_]+)*/) != nil
  }
}

/// 핸들을 쓸 수 없는 까닭. 사용 가능 확인의 `reason`과 저장할 때 오류 응답의 `code`가 같은 값이다
nonisolated enum HandleProblem: String, Decodable, Sendable {
  case invalid = "HANDLE_INVALID"
  case reserved = "HANDLE_RESERVED"
  case taken = "HANDLE_TAKEN"

  /// 핸들 칸 아래 빨강 안내(형식이 틀리면 형식 안내를 빨강으로)
  var message: String {
    switch self {
    case .invalid: HandleRule.hint
    case .reserved: "쓸 수 없는 핸들이에요"
    case .taken: "이미 쓰고 있는 핸들이에요"
    }
  }
}
