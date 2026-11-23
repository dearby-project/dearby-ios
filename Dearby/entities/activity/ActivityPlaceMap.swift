extension ActivityPlace {
  /// 지도에 그릴 장소. 좌표가 없으면(글자 주소만 적은 장소) nil이라 지도 없이 주소 글만 보인다
  var mapTarget: PlaceMapTarget? {
    PlaceMapTarget(
      name: ActivityLabels.nonEmpty(name) ?? ActivityLabels.nonEmpty(address)
        ?? ActivityLabels.nonEmpty(short),
      latitude: lat, longitude: lng)
  }
}
