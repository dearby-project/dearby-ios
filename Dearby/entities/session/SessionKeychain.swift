import Foundation
import Security

/// 세션 토큰(`SessionTokens`)을 이 기기의 키체인에 한 항목(JSON)으로 둔다.
/// access · refresh token이 어긋나지 않게 함께 바꾸고, 값은 로그나 UserDefaults에 남기지 않는다.
/// * 처음 잠금 해제 뒤 읽을 수 있고(뒤에서 깨어난 앱도 refresh할 수 있게) 이 기기에서만(백업 · 다른 기기로 옮겨지지 않음)
/// * iCloud 키체인 동기화 · 접근 그룹 없음
nonisolated struct SessionKeychain: Sendable {
  var service = "io.wid.dearby.session"
  private let account = "tokens"

  func load() -> SessionTokens? {
    var query = baseQuery
    query[kSecReturnData] = true
    query[kSecMatchLimit] = kSecMatchLimitOne
    var result: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
      let data = result as? Data
    else { return nil }
    return try? JSONDecoder().decode(SessionTokens.self, from: data)
  }

  func save(_ tokens: SessionTokens) throws(KeychainError) {
    guard let data = try? JSONEncoder().encode(tokens) else {
      throw KeychainError(status: errSecParam)
    }
    let attributes: [CFString: Any] = [
      kSecValueData: data,
      kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(baseQuery.merging(attributes) { $1 } as CFDictionary, nil)
    }
    guard status == errSecSuccess else { throw KeychainError(status: status) }
  }

  func delete() {
    SecItemDelete(baseQuery as CFDictionary)
  }

  private var baseQuery: [CFString: Any] {
    [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: service,
      kSecAttrAccount: account,
      kSecUseDataProtectionKeychain: true,
    ]
  }
}

/// 키체인 호출이 실패했다(`OSStatus`)
nonisolated struct KeychainError: Error, Sendable {
  let status: OSStatus
}
