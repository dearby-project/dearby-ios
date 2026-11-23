import CoreLocation

/// 기기 위치를 한 번만 받는다(계약 02 "지역으로 찾기"). 부르는 순간에만 사용 중 권한을 묻고(그 전에는 묻지 않는다),
/// 좌표는 소수 셋째 자리로 줄여서만 내보내며 어디에도 저장하지 않는다
enum LocationOutcome: Equatable {
  /// 소수 셋째 자리로 줄인 `위도,경도`
  case located(near: String)
  /// 권한을 거절했거나 제한돼 있다
  case denied
  /// 권한은 있지만 위치를 얻지 못했다
  case failed
}

@MainActor
final class OneShotLocation: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var continuation: CheckedContinuation<LocationOutcome, Never>?
  private var isLocating = false

  override init() {
    super.init()
    manager.desiredAccuracy = kCLLocationAccuracyKilometer
  }

  func request() async -> LocationOutcome {
    guard continuation == nil else { return .failed }
    switch manager.authorizationStatus {
    case .denied, .restricted:
      return .denied
    default:
      break
    }
    return await withCheckedContinuation { continuation in
      self.continuation = continuation
      manager.delegate = self
      switch manager.authorizationStatus {
      case .notDetermined:
        manager.requestWhenInUseAuthorization()
      default:
        locate()
      }
    }
  }

  private func locate() {
    guard !isLocating else { return }
    isLocating = true
    manager.requestLocation()
  }

  private func finish(_ outcome: LocationOutcome) {
    isLocating = false
    manager.delegate = nil
    let pending = continuation
    continuation = nil
    pending?.resume(returning: outcome)
  }

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let status = manager.authorizationStatus
    Task { @MainActor in
      guard continuation != nil else { return }
      switch status {
      case .notDetermined: break
      case .denied, .restricted: finish(.denied)
      default: locate()
      }
    }
  }

  nonisolated func locationManager(
    _ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]
  ) {
    guard let location = locations.last else { return }
    let near = RegionLabels.near(
      latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    Task { @MainActor in finish(.located(near: near)) }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error)
  {
    let denied = (error as? CLError)?.code == .denied
    Task { @MainActor in finish(denied ? .denied : .failed) }
  }
}
