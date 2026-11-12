import SwiftUI

/// 내 활동 행 하나(시안 ① "행은 하나", 홈의 내 활동 묶음): 왼쪽 열 끝에 상태 글리프 줄, 글 열은 다음 일정 줄(굵은 라벨 + 청록 값)
/// → 장소 줄 → 아직 고르지 않은 구분 줄. 값은 고른 구분으로 해석한 것이다. 모집 줄은 없다(담은 활동은 모집이 끝났을 수 있다).
/// 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다
struct MyActivityRow: View {
  let item: MyActivity

  var body: some View {
    ActivityRowFrame(
      program: item.activity.program, name: item.activity.name,
      glyph: MyActivityLabels.glyph(item)
    ) {
      if let next = MyActivityLabels.nextLine(item) {
        DearbyMetaLine(
          systemImage: "calendar", label: next.label, value: next.value, accentValue: true)
      }
      if let place = MyActivityLabels.placeLine(item) {
        DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
      }
      ForEach(MyActivityLabels.trackLines(item)) { line in
        DearbyMetaLine(systemImage: line.symbol, label: line.name, value: line.values)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(MyActivityLabels.spoken(item))
  }
}
