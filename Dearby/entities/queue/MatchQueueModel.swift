import Observation

/// 맞춤 대기열의 화면 안 상태(웹 `useMatchQueue`). 서버 API가 없어 예시 프로그램과 이 상태로만 움직이고, 앱을 다시 켜면 처음으로 돌아간다.
/// 홈이 하나 가지고 카드와 전체 화면 커버가 함께 쓴다
@Observable
final class MatchQueueModel {
  let programs = QueueSamples.programs
  /// 대기열 커버를 열었는지
  private(set) var isOpen = false
  /// 오늘 본 카드 수. 지금 보고 있는 카드까지 센다
  private(set) var seen = QueueSamples.seen

  var total: Int { programs.count }

  func open() {
    isOpen = true
  }

  func close() {
    isOpen = false
  }
}
