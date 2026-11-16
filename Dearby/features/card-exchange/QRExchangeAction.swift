import SwiftUI

extension EnvironmentValues {
  /// QR 교환을 연다(홈의 빠른 단추, 앱 아이콘 바로가기): 명함 탭으로 옮기고 내 QR을 보인다. 루트가 채운다
  @Entry var openQRExchange = PresentAction {}
  /// QR 교환을 열 때마다 오르는 번호. 명함 탭이 바뀐 것을 보고 탭의 첫 화면 · "내 QR"로 돌아간다
  @Entry var qrExchangeRequest = 0
}
