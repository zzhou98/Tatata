import CoreGraphics
import Foundation

/// A display-only estimate of reflected light, never a replacement for the plate.
/// Sample the 1440 × 1920 preview once. The existing background matte includes
/// a 6 × 8 pixel margin around a 480 × 640 image (see gradients.swift).
enum ThreadLight {
  static let width = 720, height = 960
  static let directions = 7

  struct Blend: Equatable {
    let first: Int
    let fraction: Float

    init(_ position: Double) {
      let value = min(1, max(0, position)) * Double(directions - 1)
      first = min(directions - 2, Int(value))
      fraction = Float(value - Double(first))
    }
  }

  private struct Lamp {
    let x, cos2, sin2: Float
    init(_ index: Int) {
      let t = Float(index) / Float(directions - 1)
      x = 0.18 + 0.64 * t
      // Fibre orientation is axial, so a half turn has the same response.
      let angle = (t - 0.5) * 2.45
      cos2 = cos(2 * angle)
      sin2 = sin(2 * angle)
    }
  }

  /// Average the local gradient tensor, not the gradients themselves. Adjacent
  /// bright and dark sides of a single stitch reinforce the same orientation.
  private static func fibre(_ p: UnsafePointer<UInt8>, stride: Int) -> SIMD3<Float> {
    var xx: Float = 0, yy: Float = 0, xy: Float = 0
    for row in -1...1 {
      let s = p + row * stride
      for i in -1...1 {
        let dx = Float(s[i + 1]) - Float(s[i - 1])
        let dy = Float(s[i + stride]) - Float(s[i - stride])
        xx += dx * dx
        yy += dy * dy
        xy += dx * dy
      }
    }
    let trace = xx + yy
    let normalizer = 1 / (trace + 360)
    let u = (xx - yy) * normalizer, v = 2 * xy * normalizer
    let strength = min(1, trace / 1700) * (0.32 + 0.68 * sqrt(u * u + v * v))
    return SIMD3(u, v, strength)
  }

  static func render(photo: CGImage, background: CGImage, cancelled: () -> Bool) -> [CGImage]? {
    let stride = width * 2
    let gray = CGColorSpaceCreateDeviceGray()
    guard let source = CGContext(data: nil, width: stride, height: height * 2,
      bitsPerComponent: 8, bytesPerRow: stride, space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue),
      let matte = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: width, space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue),
      let rgb = CGColorSpace(name: CGColorSpace.sRGB),
      let luminance = source.data?.assumingMemoryBound(to: UInt8.self),
      let coverage = matte.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
    source.draw(photo, in: CGRect(x: 0, y: 0, width: stride, height: height * 2))
    matte.setFillColor(gray: 1, alpha: 1)
    matte.fill(CGRect(x: 0, y: 0, width: width, height: height))
    matte.draw(background, in: CGRect(x: -9, y: -12, width: width + 18, height: height + 24))
    defer { withExtendedLifetime((source, matte)) {} }

    // Only the active reader owns these translucent layers. No HD tile,
    // underlying photo, cast shadow or background is re-encoded.
    let lamps = (0..<directions).map(Lamp.init)
    let layers = lamps.compactMap { _ in
      CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: rgb, bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
    }
    let buffers = layers.compactMap { $0.data?.assumingMemoryBound(to: UInt32.self) }
    guard buffers.count == directions else { return nil }
    for y in 1..<(height - 1) {
      if y.isMultiple(of: 16) && cancelled() { return nil }
      for x in 1..<(width - 1) {
        let index = y * width + x
        guard coverage[index] > 20 else { continue }
        let p = luminance + 2 * (y * stride + x)
        let f = fibre(p, stride: stride)
        guard f.z > 0.02 else { continue }
        let tone = Float(p.pointee) / 255
        let lift = (Float(coverage[index] - 20) / 235) * f.z
        let location = Float(x) / Float(width) + 0.21 * (Float(y) / Float(height) - 0.5)
        for i in lamps.indices {
          let lamp = lamps[i]
          let d = (location - lamp.x) * 3.8
          let falloff = 1 / (1 + d * d)
          let alignment = max(0, 0.5 + 0.5 * (lamp.cos2 * f.x + lamp.sin2 * f.y))
          let lobe = alignment * alignment * alignment
          // Keep the glints warm, preserve line gaps in dark velvet, and
          // give pale embroidery a shallow shadow on the unlit thread faces.
          let specular = (0.065 + 0.32 * lobe) * (0.40 + 0.60 * tone) * falloff
          let shade = 0.095 * tone * (1 - alignment) * (1 - 0.76 * falloff)
          let reflection = (specular - shade) * lift
          let alpha = UInt32(abs(reflection) * 255 + 0.5)
          buffers[i][index] = reflection > 0
            ? alpha << 24 | (alpha * 91 / 100) << 16 | (alpha * 98 / 100) << 8 | alpha
            : alpha << 24
        }
      }
    }
    guard !cancelled() else { return nil }
    let frames = layers.compactMap { $0.makeImage() }
    return frames.count == directions ? frames : nil
  }
}
