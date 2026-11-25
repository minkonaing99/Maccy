import AppKit
import Testing
@testable import Maccy

struct ImageThumbnailerTests {
  static func png(width: Int, height: Int) -> Data {
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0
    )
    return rep?.representation(using: .png, properties: [:]) ?? Data()
  }

  @Test("Reads pixel size from the header")
  func pixelSize() {
    #expect(ImageThumbnailer.pixelSize(of: Self.png(width: 3000, height: 2000)) == CGSize(width: 3000, height: 2000))
  }

  @Test("Thumbnail fits the box, keeps aspect ratio and holds only small pixels")
  func thumbnailFits() throws {
    let image = try #require(ImageThumbnailer.thumbnail(of: Self.png(width: 3000, height: 2000), fitting: NSSize(width: 340, height: 40)))
    #expect(image.size == NSSize(width: 60, height: 40))
    let pixels = try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
    #expect(pixels.width <= 120)
  }

  @Test("Rotated photos use displayed orientation")
  func rotatedPhoto() throws {
    let source = try #require(CGImageSourceCreateWithData(Self.png(width: 300, height: 200) as CFData, nil))
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil))
    CGImageDestinationAddImageFromSource(destination, source, 0, [kCGImagePropertyOrientation: 6] as CFDictionary)
    try #require(CGImageDestinationFinalize(destination))

    #expect(ImageThumbnailer.pixelSize(of: data as Data) == CGSize(width: 200, height: 300))
    let image = try #require(ImageThumbnailer.thumbnail(of: data as Data, fitting: NSSize(width: 340, height: 30)))
    #expect(image.size == NSSize(width: 20, height: 30))
  }

  @Test("Small images are not scaled up")
  func noUpscale() throws {
    let image = try #require(ImageThumbnailer.thumbnail(of: Self.png(width: 20, height: 10), fitting: NSSize(width: 340, height: 40)))
    #expect(image.size == NSSize(width: 20, height: 10))
  }

  @Test("Invalid data gives nil")
  func invalidData() {
    #expect(ImageThumbnailer.thumbnail(of: Data("nope".utf8), fitting: NSSize(width: 10, height: 10)) == nil)
    #expect(ImageThumbnailer.pixelSize(of: Data("nope".utf8)) == nil)
  }
}
