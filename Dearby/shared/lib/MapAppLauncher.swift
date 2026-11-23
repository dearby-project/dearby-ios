import CoreLocation
import Foundation
import MapKit

/// 지도에 보일 장소 하나: 이름과 좌표. 좌표가 올바른 값일 때만 만든다
nonisolated struct PlaceMapTarget: Hashable, Sendable {
  let name: String
  let latitude: Double
  let longitude: Double

  init?(name: String?, latitude: Double?, longitude: Double?) {
    guard let latitude, let longitude,
      latitude.isFinite, longitude.isFinite,
      (-90...90).contains(latitude), (-180...180).contains(longitude)
    else { return nil }
    let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    self.name = trimmed.isEmpty ? "장소" : trimmed
    self.latitude = latitude
    self.longitude = longitude
  }

  var coordinate: CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
  }
}

/// 길찾기를 넘겨 줄 수 있는 지도 앱. Apple 지도는 늘 있고, 나머지는 깔린 것만 고르게 한다
/// (`Info.plist`의 `LSApplicationQueriesSchemes`에 `kakaomap` · `nmap` · `comgooglemaps`를 적어 둬야 `canOpenURL`이 맞게 답한다)
nonisolated enum MapApp: String, CaseIterable, Identifiable, Sendable {
  case apple
  case kakao
  case naver
  case google

  var id: String { rawValue }

  var title: String {
    switch self {
    case .apple: "Apple 지도"
    case .kakao: "카카오맵"
    case .naver: "네이버 지도"
    case .google: "Google 지도"
    }
  }

  /// 깔렸는지 알아볼 때 쓰는 스킴. Apple 지도는 늘 있어 nil
  private var probeURL: URL? {
    switch self {
    case .apple: nil
    case .kakao: URL(string: "kakaomap://")
    case .naver: URL(string: "nmap://")
    case .google: URL(string: "comgooglemaps://")
    }
  }

  /// 앱 번들 아이디. 네이버 지도 길찾기 주소가 `appname`으로 요구한다
  private static let appName = "io.wid.dearby"

  /// 그 앱으로 도착지 길찾기를 여는 주소. 이름 · 좌표를 함께 넘긴다(카카오맵 길찾기 주소는 이름 칸이 없어 좌표만)
  func directionsURL(for target: PlaceMapTarget) -> URL? {
    var components = URLComponents()
    let lat = String(target.latitude)
    let lng = String(target.longitude)
    switch self {
    case .apple:
      return nil
    case .kakao:
      components.scheme = "kakaomap"
      components.host = "route"
      components.queryItems = [
        URLQueryItem(name: "ep", value: "\(lat),\(lng)"),
        URLQueryItem(name: "by", value: "PUBLICTRANSIT"),
      ]
    case .naver:
      components.scheme = "nmap"
      components.host = "route"
      components.path = "/public"
      components.queryItems = [
        URLQueryItem(name: "dlat", value: lat),
        URLQueryItem(name: "dlng", value: lng),
        URLQueryItem(name: "dname", value: target.name),
        URLQueryItem(name: "appname", value: Self.appName),
      ]
    case .google:
      components.scheme = "comgooglemaps"
      components.host = ""
      components.queryItems = [
        URLQueryItem(name: "daddr", value: "\(lat),\(lng)"),
        URLQueryItem(name: "q", value: target.name),
        URLQueryItem(name: "directionsmode", value: "transit"),
      ]
    }
    return components.url
  }

  /// 이 기기에 깔린 지도 앱(Apple 지도가 맨 앞)
  @MainActor
  static func installed(canOpen: (URL) -> Bool) -> [MapApp] {
    allCases.filter { app in
      guard let probe = app.probeURL else { return true }
      return canOpen(probe)
    }
  }

  /// 그 앱을 열어 도착지 길찾기를 시작한다
  @MainActor
  func open(_ target: PlaceMapTarget, openURL: (URL) -> Void) {
    switch self {
    case .apple:
      let item = MKMapItem(
        location: CLLocation(latitude: target.latitude, longitude: target.longitude),
        address: nil)
      item.name = target.name
      item.openInMaps(launchOptions: [
        MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault
      ])
    case .kakao, .naver, .google:
      if let url = directionsURL(for: target) { openURL(url) }
    }
  }
}
