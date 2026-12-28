import CoreGraphics
import Foundation
import Accelerate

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

  static let elevations = 24.0...68.0
  static let reference = 38.0

  // Coordinates use the plate's top-left origin with +z above the table.
  // Azimuth and elevation describe one distant light for all four planes.
  // Its central ray intersects z=0 at p - height * (Lx,Ly)/Lz.
  struct Direction {
    let azimuth: Double
    let towardLight: SIMD3<Double>
    let degrees: Double
    init(_ position: Double, degrees requested: Double = reference) {
      azimuth = (min(1, max(0, position)) - 0.5) * 2.45
      degrees = min(elevations.upperBound, max(elevations.lowerBound, requested))
      let elevation = Double.pi * degrees / 180
      towardLight = SIMD3(sin(azimuth) * cos(elevation), -cos(azimuth) * cos(elevation), sin(elevation))
    }
    // With a fixed diffuse fill, less direct light reaches a horizontal
    // surface at grazing angles. At high angles the lateral component of
    // the light, and thus the directional contrast along the fibres, falls.
    // The existing seven plates set the upper bound on the reflected light.
    var direct: Float {
      let z = sin(reference * .pi / 180)
      return Float(min(1, towardLight.z * (z + 0.45) / (z * (towardLight.z + 0.45))))
    }
    var sheen: Float {
      let lateral = hypot(towardLight.x, towardLight.y) / cos(reference * .pi / 180)
      return direct * Float(min(1, lateral))
    }
    func projection(height: CGFloat) -> CGSize {
      let distance = -Double(height) / towardLight.z
      return CGSize(width: distance * towardLight.x, height: distance * towardLight.y)
    }
  }

  private struct Lamp {
    let x, cos2, sin2: Float
    init(_ index: Int) {
      let t = Float(index) / Float(directions - 1)
      x = 0.24 + 0.52 * t
      // Fibre orientation is axial, so a half turn has the same response.
      let angle = Float(Direction(Double(t)).azimuth)
      cos2 = cos(2 * angle)
      sin2 = sin(2 * angle)
    }
  }

  // This is a relative relief estimate in 480-wide preview units. The
  // original photograph gives neither a depth scan nor separate leaves.
  // Limit relighting to the table, preserving every overlap and contact.
  struct Table {
    static let width = 480, height = 640
    static let levels: [CGFloat] = [2, 6, 10, 14]
    let receiver: CGImage
    let fill: CGImage
    let shadows: [CGImage]

    // Three separable box passes approximate a finite lamp's soft boundary.
    // Standard deviation grows in proportion to the caster/receiver gap.
    private static func blur(_ input: [UInt8], radius: Int) -> [UInt8]? {
      var source = input
      var target = [UInt8](repeating: 0, count: input.count)
      let diameter = UInt32(2 * radius + 1)
      for _ in 0..<3 {
        let error = source.withUnsafeMutableBytes { a in
          target.withUnsafeMutableBytes { b in
            var from = vImage_Buffer(data: a.baseAddress, height: UInt(height), width: UInt(width), rowBytes: width)
            var to = vImage_Buffer(data: b.baseAddress, height: UInt(height), width: UInt(width), rowBytes: width)
            return vImageBoxConvolve_Planar8(&from, &to, nil, 0, 0, diameter, diameter, 0,
                                            vImage_Flags(kvImageEdgeExtend))
          }
        }
        guard error == kvImageNoError else { return nil }
        swap(&source, &target)
      }
      return source
    }

    private static func alpha(_ image: CGImage, top: Int) -> [UInt8]? {
      guard image.width == width + 12, image.height == height + 2 * top,
            let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
              bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let bytes = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
      context.setBlendMode(.copy)
      context.draw(image, in: CGRect(x: -6, y: -top, width: image.width, height: image.height))
      return withExtendedLifetime(context) { (0..<(width * height)).map { bytes[$0 * 4 + 3] } }
    }

    private static func surface(_ values: [UInt8], white: Bool = false) -> CGImage? {
      guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
              bytesPerRow: 4 * width, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let p = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
      for i in values.indices {
        let a = Int(values[i])
        p[i * 4] = UInt8(white ? a : a * 16 / 100)
        p[i * 4 + 1] = UInt8(white ? a * 98 / 100 : a * 10 / 100)
        p[i * 4 + 2] = UInt8(white ? a * 96 / 100 : a * 7 / 100)
        p[i * 4 + 3] = values[i]
      }
      return context.makeImage()
    }

    static func make(background: CGImage, original: CGImage, cancelled: () -> Bool) -> Table? {
      guard !cancelled(), let paper = alpha(background, top: 8), let loss = alpha(original, top: 0),
            let near = blur(paper, radius: 2), let far = blur(paper, radius: 7) else { return nil }
      var floor = paper, recovery = paper, spread = paper
      for i in paper.indices {
        // Keep the stitched rim and the tight contact line out of both
        // corrections. The loss map is normalised on the paper side only.
        let edge = min(1, max(0, (Float(near[i]) - 126) / 115))
        floor[i] = UInt8(Float(paper[i]) * edge)
        let amount = Float(loss[i]) / 255
        let outer = max(0, (Float(far[i]) - 110) / 145)
        recovery[i] = UInt8(255 * min(0.82, (0.50 + 0.32 * outer) * amount / (0.094 + amount)))
        spread[i] = UInt8(Float(loss[i]) * edge * outer)
      }
      guard !cancelled(), let receiver = surface(floor), let fill = surface(recovery, white: true),
            let extent = blur(spread, radius: 16), let sample = blur(floor, radius: 16) else { return nil }
      // The reference light was above-left. A missing cast on the lit
      // side is not evidence that the leaf touches the paper there. Use
      // the outward gradient to pool only exposed edges of this plate.
      var gaps = [Float](repeating: 0, count: paper.count)
      var confidence = gaps
      var total: Float = 0, weight: Float = 0
      for i in paper.indices where paper[i] < 255 {
        let x = i % width, y = i / width
        let dx = Float(sample[i + min(6, width - x - 1)]) - Float(sample[i - min(6, x)])
        let dy = Float(sample[i + width * min(6, height - y - 1)]) - Float(sample[i - width * min(6, y)])
        let projected = (0.8 * dx + 0.6 * dy) / sqrt(dx * dx + dy * dy + 36)
        let evidence = Float(extent[i]) / Float(max(32, Int(sample[i])))
        let gap = min(14, 2.4 + 86 * evidence)
        let trust = min(1, max(0, projected + 0.18))
        gaps[i] = gap
        confidence[i] = trust
        if near[i] > 45 && near[i] < 170 {
          total += trust * gap
          weight += trust
        }
      }
      let typical = total / max(1, weight)
      var planes: [CGImage] = []
      for level in levels {
        if cancelled() { return nil }
        var plane = [UInt8](repeating: 0, count: paper.count)
        for i in paper.indices where paper[i] < 255 {
          // Reject weakly supported estimates inside the silhouette.
          // Split optical depth across neighbouring heights to avoid
          // hard bands or duplicate full-strength silhouettes.
          let inferred = 0.8 * typical + 0.2 * gaps[i]
          let gap = inferred + confidence[i] * (gaps[i] - inferred)
          let share = max(0, 1 - abs(Float(level) - gap) / 4)
          let density = 0.43 * share * (1 - Float(paper[i]) / 255)
          plane[i] = UInt8(255 * (1 - exp(-density)) + 0.5)
        }
        guard let soft = blur(plane, radius: max(1, Int((level * 0.48).rounded()))),
              let image = surface(soft) else { return nil }
        planes.append(image)
      }
      return Table(receiver: receiver, fill: fill, shadows: planes)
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
        // A broad reflection remains visible when several stitches occupy
        // a single screen pixel. The finer lobe follows each thread, with
        // less light in the gaps. Both contributions use the same matte.
        let tone = Float(p.pointee) / 255
        let lift = Float(coverage[index] - 20) / 235
        let yOffset = Float(y) / Float(height) - 0.5
        let location = Float(x) / Float(width) + 0.29 * yOffset - 0.38 * yOffset * yOffset
        for i in lamps.indices {
          let lamp = lamps[i]
          let d = (location - lamp.x) * 5.2
          let falloff = 1 / (1 + d * d)
          let alignment = max(0, 0.5 + 0.5 * (lamp.cos2 * f.x + lamp.sin2 * f.y))
          let lobe = alignment * alignment * alignment
          let broad = (0.115 + 0.12 * alignment) * (0.72 + 0.28 * f.z)
          let glint = 0.37 * lobe * f.z
          let face = 0.50 + 0.50 * min(1, tone * 2.4)
          let specular = (broad + glint) * face * falloff
          // Pale silk has little headroom. Model its turn away from the
          // light as well, without clipping the highlights or dark seams.
          let shade = (0.075 + 0.145 * tone) * (1 - 0.35 * alignment * f.z)
            * (1 - falloff) * (1 - falloff)
          let reflection = min(0.41, specular - shade) * lift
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

/// Local to one reader. A trip to Compare hides the effect without moving
/// the light or overwriting any of the user's saved appearance settings.
struct SheenSetting: Equatable {
  enum Axis { case direction, height }

  // The target stays fixed after a tap. Each display tick samples the same
  // curve for the thumb, thread highlights and all four shadow planes.
  private struct Glide: Equatable {
    let source: Double
    let start: Date
    let duration: Double

    func value(to target: Double, at time: Date) -> Double {
      let u = time.timeIntervalSince(start) / duration
      if u <= 0 { return source }
      if u >= 1 { return target }
      return source + (target - source) * u * u * (3 - 2 * u)
    }
  }

  var enabled = false
  private(set) var position = 0.32
  private(set) var altitude = ThreadLight.reference
  private var horizontal: Glide?
  private var vertical: Glide?
  private var introduced = false
  private(set) var sweep: Date?
  private(set) var demonstrating = false
  private var duration: Double { demonstrating ? 3.6 : 1.62 }
  var moving: Bool { sweep != nil || horizontal != nil || vertical != nil }
  var deadline: Date? {
    let x = horizontal.map { $0.start.addingTimeInterval($0.duration) } ?? sweep?.addingTimeInterval(duration)
    guard let vertical else { return x }
    let y = vertical.start.addingTimeInterval(vertical.duration)
    return max(x ?? y, y)
  }

  func elevation(at time: Date) -> Double {
    vertical?.value(to: altitude, at: time) ?? altitude
  }

  mutating func raise(to degrees: Double, at time: Date = Date()) {
    if sweep != nil { aim(direction(at: time)) }
    vertical = nil
    altitude = ThreadLight.Direction(position, degrees: degrees).degrees
  }

  mutating func resetHeight(reduce: Bool, at time: Date = Date()) {
    let current = elevation(at: time)
    raise(to: ThreadLight.reference, at: time)
    if !reduce { vertical = Glide(source: current, start: time, duration: 0.38) }
  }

  // A new press samples the presentation, including a sweep or an unfinished
  // reset. Continuing the same drag only updates the target, never the clock.
  mutating func slide(_ axis: Axis, to value: Double, began: Bool, reduce: Bool, at time: Date) {
    let current = axis == .direction ? direction(at: time) : elevation(at: time)
    let previous = axis == .direction ? horizontal : vertical
    let range = ThreadLight.elevations
    if axis == .direction { aim(value) }
    else { raise(to: value.rounded(), at: time) }
    let distance = axis == .direction ? abs(position - current) :
      abs(altitude - current) / (range.upperBound - range.lowerBound)
    let glide: Glide?
    if !began {
      glide = previous
    } else if distance < 0.00001 {
      glide = nil
    } else {
      glide = Glide(source: current, start: time, duration: reduce ? 0.1 : 0.14 + 0.31 * sqrt(distance))
    }
    if axis == .direction { horizontal = glide }
    else { vertical = glide }
  }

  mutating func playOrPause(at now: Date = Date()) {
    let current = direction(at: now)
    if demonstrating {
      aim(current)
      return
    }
    aim(current)
    demonstrating = true
    sweep = now
  }

  mutating func toggle(reduce: Bool) {
    settle()
    enabled.toggle()
    sweep = enabled && !introduced && !reduce ? Date() : nil
    introduced = true
  }
  mutating func aim(_ value: Double) {
    introduced = true
    enabled = true
    horizontal = nil
    sweep = nil
    demonstrating = false
    position = min(1, max(0, value))
  }
  mutating func settle() {
    horizontal = nil
    vertical = nil
    sweep = nil
    demonstrating = false
  }

  // The thumb and the silk sample the same one-shot motion. The user's
  // chosen position stays independent of that temporary presentation.
  func direction(at time: Date) -> Double {
    guard let sweep else { return horizontal?.value(to: position, at: time) ?? position }
    if demonstrating {
      // Start on the current slider value, visit both extremes once, then
      // return. Zero velocity at the ends lets a drag take over at any time.
      let elapsed = min(1, max(0, time.timeIntervalSince(sweep) / duration))
      let first = position < 0.5 ? 0.0 : 1.0
      let targets = [position, first, 1 - first, position]
      let step = elapsed < 0.24 ? 0 : (elapsed < 0.70 ? 1 : 2)
      let span = [0.0, 0.24, 0.70, 1.0]
      let u = (elapsed - span[step]) / (span[step + 1] - span[step])
      return targets[step] + (targets[step + 1] - targets[step]) * u * u * (3 - 2 * u)
    }
    let t = min(1, max(0, (time.timeIntervalSince(sweep) - 0.18) / 1.42))
    let eased = t * t * (3 - 2 * t)
    return 0.98 + (position - 0.98) * eased
  }
}
