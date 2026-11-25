import AppKit
import ImageIO

// Downsamples straight from encoded data, so the full-size bitmap is never decoded or kept.
nonisolated enum ImageThumbnailer {
  private static let backingScale: CGFloat = 2

  static func pixelSize(of data: Data) -> CGSize? {
    properties(of: data).map { CGSize(width: $0.width, height: $0.height) }
  }

  static func thumbnail(of data: Data, fitting box: NSSize) -> NSImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
          let props = properties(of: data) else {
      return nil
    }

    let pointSize = NSSize(width: props.width * 72 / props.dpiX, height: props.height * 72 / props.dpiY)
    let ratio = min(box.width / pointSize.width, box.height / pointSize.height, 1)
    let targetSize = NSSize(width: pointSize.width * ratio, height: pointSize.height * ratio)
    let maxPixel = min(max(targetSize.width, targetSize.height) * backingScale, max(props.width, props.height))

    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixel.rounded(.up))
    ]
    guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
      return nil
    }

    return NSImage(cgImage: cgImage, size: targetSize)
  }

  // Sizes as displayed: EXIF orientations 5-8 (portrait phone photos) swap width and height.
  private static func properties(of data: Data) -> (width: CGFloat, height: CGFloat, dpiX: CGFloat, dpiY: CGFloat)? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = props[kCGImagePropertyPixelWidth] as? Int,
          let height = props[kCGImagePropertyPixelHeight] as? Int,
          width > 0, height > 0 else {
      return nil
    }

    let dpiX = dpi(props[kCGImagePropertyDPIWidth])
    let dpiY = dpi(props[kCGImagePropertyDPIHeight] ?? props[kCGImagePropertyDPIWidth])
    let orientation = props[kCGImagePropertyOrientation] as? Int ?? 1
    if (5...8).contains(orientation) {
      return (CGFloat(height), CGFloat(width), dpiY, dpiX)
    }
    return (CGFloat(width), CGFloat(height), dpiX, dpiY)
  }

  private static func dpi(_ value: Any?) -> CGFloat {
    guard let dpi = value as? Double, dpi > 0 else { return 72 }
    return CGFloat(dpi)
  }
}
