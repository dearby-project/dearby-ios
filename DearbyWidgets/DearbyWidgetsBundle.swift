import SwiftUI
import WidgetKit

/// 위젯 확장(`io.wid.dearby.widgets`). 지금은 잠금 화면 · 다이나믹 아일랜드의 진행 중 표시(라이브 액티비티) 하나다
@main
struct DearbyWidgetsBundle: WidgetBundle {
  var body: some Widget {
    TodayLiveActivityWidget()
  }
}
