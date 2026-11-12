import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 사진을 프로필 사진으로 올릴 모양으로 만든다: 가운데 정사각형으로 자르고 짧은 변을 512로 줄인 JPEG.
/// 서버는 이미지를 줄이거나 자르지 않고 png · jpeg · webp 5MB까지만 받는다(서버 uploads.md "용도").
/// ImageIO로 줄여 읽어서 큰 사진도 원본 크기의 비트맵을 만들지 않고, HEIC도 JPEG으로 바뀐다
nonisolated enum SquareJPEG {
  private static let side = 512
  private static let quality = 0.85

  /// 읽을 수 없는 데이터면 `nil`. 짧은 변이 512보다 작은 사진은 키우지 않는다
  @concurrent static func make(from data: Data) async -> Data? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = properties[kCGImagePropertyPixelWidth] as? Int,
      let height = properties[kCGImagePropertyPixelHeight] as? Int,
      min(width, height) > 0
    else { return nil }

    // 최대 픽셀 크기는 긴 변 기준이라 짧은 변이 `side`가 되도록 원본 비율로 계산한다
    let short = min(width, height)
    let long = max(width, height)
    let scale = Double(side) / Double(short)
    let longEdge = short > side ? Int((Double(long) * scale).rounded(.up)) : long
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: longEdge,
    ]
    guard let scaled = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }

    let edge = min(scaled.width, scaled.height)
    let square = CGRect(
      x: (scaled.width - edge) / 2, y: (scaled.height - edge) / 2, width: edge, height: edge)
    let output = NSMutableData()
    guard let cropped = scaled.cropping(to: square),
      let destination = CGImageDestinationCreateWithData(
        output, UTType.jpeg.identifier as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(
      destination, cropped,
      [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    return CGImageDestinationFinalize(destination) ? output as Data : nil
  }
}
