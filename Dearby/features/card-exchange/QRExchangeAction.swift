import SwiftUI

/// 링크로 받은 명함 교환 코드 하나(같은 코드를 다시 받아도 새 것으로 본다)
struct IncomingExchange: Identifiable, Equatable {
  let id = UUID()
  let code: String
}

extension EnvironmentValues {
  /// QR 교환을 연다(홈의 빠른 단추, 앱 아이콘 바로가기): 명함 탭으로 옮기고 내 QR을 보인다. 루트가 채운다
  @Entry var openQRExchange = PresentAction {}
  /// QR 교환을 열 때마다 오르는 번호. 명함 탭이 바뀐 것을 보고 탭의 첫 화면 · "내 QR"로 돌아간다
  @Entry var qrExchangeRequest = 0
  /// 링크(`https://<웹>/x#<코드>`)로 받은 교환 코드. 명함 탭이 확인 시트를 띄운 뒤 `consumeIncomingExchange`로 비운다
  @Entry var incomingExchange: IncomingExchange?
  @Entry var consumeIncomingExchange = PresentAction {}
  /// 받아 둔 명함 옮기기의 진행과 결과. 명함 탭이 토스트로 보이고, 끝나면 받은 명함 목록을 새로 읽는다
  @Entry var claimNotice: ClaimNotice?
}
