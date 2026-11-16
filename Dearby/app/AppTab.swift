/// 탭 막대의 다섯 탭(계약 02 "QR 교환": 홈 · 발견 · QR · 연락처 · 내 프로필)
enum AppTab: Hashable {
  case home
  case discover
  /// 내 QR | 찍기. 오른쪽 위 "내 명함"
  case qr
  /// 받은 명함(연락처함)
  case contacts
  case profile
}
