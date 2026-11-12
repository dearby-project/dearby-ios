import Foundation
import Observation

/// 서버로 보낼 신호(시안 "맞춤 대기열 화면", 웹 `QUEUE_SIGNAL`). 프로그램 id 기준이다
nonisolated enum QueueSignal: Sendable {
  /// 관심 없음
  case dismiss
  /// 건너뛰기: 카드를 본 지 `MatchQueueModel.earlySkipWithin` 안
  case skipEarly
  /// 건너뛰기: 그보다 오래 본 뒤
  case complete
  /// 팔로우(프로그램 팔로우)
  case like
  /// 카드나 ⓘ를 눌러 프로그램 화면을 봄
  case openDetail
  /// ⋯ 메뉴의 "이 분야는 덜 보기"
  case lessField
}

/// 맞춤 대기열의 화면 안 상태(웹 `useMatchQueue`). 서버 API가 없어 예시 프로그램과 이 상태로만 움직이고, 앱을 다시 켜면 처음으로 돌아간다.
/// 홈이 하나 가지고 카드와 전체 화면 커버가 함께 쓴다. 계정이 바뀌면 홈이 새로 만든다
@Observable
final class MatchQueueModel {
  /// 진입 화면(㉒-0) → 프로그램 카드(㉒) → 다 봤을 때(㉒-b)
  enum Stage { case intro, cards, end }

  /// 건너뛰기를 `skipEarly`로 보는 시간
  static let earlySkipWithin: TimeInterval = 3

  let programs = QueueSamples.programs
  /// 대기열 커버를 열었는지
  private(set) var isOpen = false
  private(set) var stage = Stage.intro
  /// 지금 카드의 자리(0부터)
  private(set) var index = max(QueueSamples.seen - 1, 0)
  /// 오늘 본 카드 수. 지금 보고 있는 카드까지 센다
  private(set) var seen = QueueSamples.seen
  /// 이번에 진입 화면을 이미 지났는지. 보다 말고 다시 들어오면 카드로 바로 간다
  private(set) var entered = false
  /// 카드를 넘기는 중(위로 날아가는 중). 두 번 넘기지 않게 막는다
  private(set) var isLeaving = false
  /// 프로그램 화면 시트가 열려 있는지
  var isSheetOpen = false
  @ObservationIgnored private var shownAt = Date.now

  var total: Int { programs.count }

  /// 지금 카드. 다 봤으면 nil
  var current: QueueProgram? { programs.indices.contains(index) ? programs[index] : nil }

  /// 화면 위쪽 "3 / 7"의 앞 숫자
  var position: Int { stage == .end ? total : index + 1 }

  /// 진입 화면의 카드 더미: 지금 볼 카드가 맨 위, 이어서 남은 카드, 이미 본 카드
  var stack: [QueueProgram] { Array(programs[index...] + programs[..<index]) }

  /// 홈 카드를 눌렀을 때: 다 봤으면 끝 화면, 처음이면 진입 화면, 보다 말았으면 카드
  func open() {
    isOpen = true
    isSheetOpen = false
    isLeaving = false
    stage = seen >= total && index >= total ? .end : (entered ? .cards : .intro)
    shownAt = .now
  }

  /// 닫는다. 본 수와 지금 카드는 남는다
  func close() {
    isOpen = false
    isSheetOpen = false
    isLeaving = false
  }

  /// 진입 화면의 "첫 카드 보기"
  func startCards() {
    stage = .cards
    entered = true
    seen = max(seen, index + 1)
    shownAt = .now
  }

  /// 카드를 넘긴다. 동작 줄이기면 바로 바꾸고, 아니면 날아가는 중으로 두어 화면이 끝낸 뒤 `finishLeaving`을 부르게 한다
  func leave(_ signal: QueueSignal?, animated: Bool) {
    guard stage == .cards, current != nil, !isLeaving else { return }
    if let signal { send(signal) }
    if animated { isLeaving = true } else { advance() }
  }

  func skip(animated: Bool) {
    let early = Date.now.timeIntervalSince(shownAt) < Self.earlySkipWithin
    leave(early ? .skipEarly : .complete, animated: animated)
  }

  /// 날아가기가 끝났을 때
  func finishLeaving() {
    guard isLeaving else { return }
    advance()
  }

  /// 프로그램 화면을 연다(카드나 ⓘ)
  func openDetail() {
    guard stage == .cards, current != nil, !isLeaving else { return }
    send(.openDetail)
    isSheetOpen = true
  }

  /// 끝 화면의 "더 받기". 새 분량을 줄 서버가 없어 예시 분량을 처음부터 다시 돈다
  func refill() {
    stage = .cards
    index = 0
    seen = 1
    entered = true
    shownAt = .now
  }

  private func advance() {
    isLeaving = false
    isSheetOpen = false
    let next = index + 1
    index = next
    if next >= total {
      stage = .end
    } else {
      seen = max(seen, next + 1)
    }
    shownAt = .now
  }

  /// 신호를 보낸다. 지금은 보낼 곳이 없어 아무것도 하지 않는다(API가 생기면 여기만 채운다)
  private func send(_ signal: QueueSignal) {}
}
