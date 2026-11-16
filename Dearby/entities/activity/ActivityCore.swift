import DearbyCore
import Foundation

// 공용 코어(dearby-core, `Vendor/DearbyCore`)에 넘기는 값으로 바꾸는 다리. 일정 줄 · 날짜 글자 · 남은 시간은 코어가 정하고
// 화면은 받은 `label` · `value` · `remaining` · `spoken`을 그대로 놓는다(세 클라이언트의 글자를 같게 하려는 것이다)

extension ActivityMoment {
  /// 서버가 준 날짜와 시각 그대로. 모르는 시각은 채우지 않는다(코어가 마감은 23:59, 시작은 00:00으로 본다)
  nonisolated var core: Moment {
    Moment(
      date: day.core,
      time: time.map { DearbyCore.ClockTime(hour: Int32($0.hour), minute: Int32($0.minute)) })
  }
}

extension RecruitmentStatus {
  /// 코어의 모집 구분. 앱이 모르는 값이면 nil이고 줄을 만들지 않는다
  nonisolated var core: DearbyCore.RecruitmentStatus? {
    switch self {
    case .open: .open
    case .upcoming: .upcoming
    case .closed: .closed
    default: nil
    }
  }
}
