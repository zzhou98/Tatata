import Foundation
import ImageIO

// Exercise the real preview and background matte for every SKU, without
// touching the desktop's full-resolution plates or loading the tile packs.
@main enum ThreadLightChecks {
  static func bitmap(_ url: URL) -> CGImage {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
  }

  // Measure what survives downsampling to a phone, including the paper.
  // Alpha alone cannot tell whether a glint is visible on cream embroidery.
  static func checkContrast(_ photo: CGImage, _ frames: [CGImage]) {
    func preview(_ index: Int) -> [Int] {
      let rect = CGRect(x: 0, y: 0, width: 360, height: 480)
      let ctx = CGContext(data: nil, width: 360, height: 480, bitsPerComponent: 8,
                          bytesPerRow: 1440, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      ctx.interpolationQuality = .high
      ctx.draw(photo, in: rect)
      ctx.draw(frames[index], in: rect)
      let bytes = ctx.data!.assumingMemoryBound(to: UInt8.self)
      defer { withExtendedLifetime(ctx) {} }
      return (0..<(360 * 480)).map { i in
        let p = bytes + 4 * i
        return (54 * Int(p[0]) + 183 * Int(p[1]) + 19 * Int(p[2])) / 256
      }
    }
    let left = preview(0), right = preview(frames.count - 1)
    var change = 0
    for i in left.indices { change += abs(left[i] - right[i]) }
    precondition(Double(change) / Double(left.count) > 1.8, "Light sweep lost at phone size")
  }

  static func checkProjection() {
    precondition(ThreadLight.Direction(0, degrees: -50).degrees == 24)
    precondition(ThreadLight.Direction(1, degrees: 90).degrees == 68)
    for position in 0...240 {
      var last = Double.infinity
      let p = Double(position) / 240
      for angle in 24...68 {
        let lamp = ThreadLight.Direction(p, degrees: Double(angle))
        let diff = lamp.projection(height: 1)
        let distance = hypot(diff.width, diff.height)
        let arc = Double(angle) * Double.pi / 180
        precondition(distance < last && abs(distance * tan(arc) - 1) < 1e-8)
        let mirror = ThreadLight.Direction(1-p, degrees: Double(angle)).projection(height: 1)
        precondition(abs(diff.width + mirror.width) < 1e-8 && abs(diff.height - mirror.height) < 1e-8)
        precondition(lamp.projection(height: 0) == .zero && diff.height > 0)
        precondition((0...1).contains(lamp.direct) && (0...1).contains(lamp.sheen))
        if angle == 38 { precondition(lamp.direct == 1 && lamp.sheen == 1) }
        for height in ThreadLight.Table.levels {
          let point = lamp.projection(height: height)
          precondition(abs(point.width - height * diff.width) < 1e-8)
          precondition(abs(point.height - height * diff.height) < 1e-8)
        }
        last = distance
      }
    }
    print("Light elevation checked 241 azimuth samples x 45 elevations x 4 heights")
    var previous = CGFloat.infinity
    for step in 0...240 {
      let direction = ThreadLight.Direction(Double(step) / 240)
      let l = direction.towardLight
      precondition(l.z > 0 && l.y < 0 && abs(l.x*l.x + l.y*l.y + l.z*l.z - 1) < 1e-8)
      precondition(direction.projection(height: 0) == .zero)
      let offset = direction.projection(height: 1)
      precondition(offset.width < previous && offset.height > 0)
      previous = offset.width
      if step == 120 { precondition(abs(offset.width) < 1e-10) }
      if step == 0 { precondition(offset.width > 0) }
      if step == 240 { precondition(offset.width < 0) }
      for height in ThreadLight.Table.levels {
        let p = direction.projection(height: height)
        // The vector from the projected point back to the edge is parallel to L.
        precondition(abs(p.width * l.z + height * l.x) < 1e-8)
        precondition(abs(p.height * l.z + height * l.y) < 1e-8)
      }
    }
  }

  static func checkTable(_ table: ThreadLight.Table, sku: String) {
    let w = ThreadLight.Table.width, h = ThreadLight.Table.height
    let rect = CGRect(x: 0, y: 0, width: w, height: h)
    precondition(table.shadows.count == ThreadLight.Table.levels.count)
    func centroid(_ position: Double, degrees: Double = 38) -> CGPoint {
      let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      c.clip(to: rect, mask: table.receiver)
      for (level, plane) in zip(ThreadLight.Table.levels, table.shadows) {
        let direction = ThreadLight.Direction(position, degrees: degrees)
        let offset = direction.projection(height: level)
        c.setAlpha(CGFloat(direction.direct))
        c.draw(plane, in: rect.offsetBy(dx: offset.width, dy: -offset.height))
      }
      let bytes = c.data!.assumingMemoryBound(to: UInt8.self)
      let receiver = table.receiver.dataProvider!.data!
      let alpha = CFDataGetBytePtr(receiver)!
      defer { withExtendedLifetime((c, receiver)) {} }
      var x = 0, y = 0, sum = 0
      for i in 0..<(w*h) {
        let a = Int(bytes[4*i+3])
        precondition(a <= Int(alpha[4*i+3]) + 1)
        x += a * (i % w)
        y += a * (i / w)
        sum += a
      }
      precondition(sum > 0, sku)
      return CGPoint(x: Double(x)/Double(sum), y: Double(y)/Double(sum))
    }
    let a = centroid(0), b = centroid(0.5), c = centroid(1)
    for angle in [24.0, 68.0] {
      let left = centroid(0, degrees: angle)
      let center = centroid(0.5, degrees: angle)
      let right = centroid(1, degrees: angle)
      precondition(left.x > center.x && center.x > right.x, sku)
      precondition(center.y > (left.y + right.y) / 2, sku)
    }
    print("Cast", sku, Int(a.x), Int(b.x), Int(c.x), Int(a.y), Int(b.y), Int(c.y))
    precondition(a.x > b.x && b.x > c.x && b.y > (a.y + c.y) / 2, sku)
  }

  static func checkTravel() {
    var light = SheenSetting()
    let t = Date(timeIntervalSinceReferenceDate: 100)
    func tick(_ seconds: Double) -> Date { t.addingTimeInterval(seconds) }
    light.aim(0)
    light.slide(.direction, to: 1, began: true, reduce: false, at: t)
    let end = light.deadline!
    let duration = end.timeIntervalSince(t)
    precondition((0.4...0.5).contains(duration) && light.direction(at: t) == 0)
    for fps in [60, 120] {
      var last = 0.0
      var peak = 0.0
      for frame in 1...fps {
        let p = light.direction(at: tick(Double(frame) / Double(fps)))
        precondition(p >= last && p <= 1)
        peak = max(peak, p - last)
        last = p
      }
      precondition(peak < 3.4 / Double(fps) && last == 1)
    }
    let half = tick(duration * 0.5)
    let p = light.direction(at: half)
    precondition(abs(p - 0.5) < 0.000001)
    light.slide(.direction, to: 0.08, began: true, reduce: false, at: half)
    precondition(light.direction(at: half) == p && light.direction(at: end) > 0.08)
    light.slide(.height, to: 68, began: true, reduce: false, at: half)
    precondition(light.elevation(at: half) == ThreadLight.reference)
    let during = tick(0.4)
    let angle = light.elevation(at: during)
    precondition(angle > ThreadLight.reference && angle < 68)
    light.slide(.height, to: 24, began: true, reduce: false, at: during)
    precondition(light.elevation(at: during) == angle && light.direction(at: tick(1)) == 0.08)
    precondition(light.elevation(at: tick(1)) == 24)
    light.settle()
    precondition(!light.moving && light.deadline == nil)
    light.playOrPause(at: tick(1))
    let point = light.direction(at: tick(2.4))
    light.slide(.direction, to: 1, began: true, reduce: false, at: tick(2.4))
    let deadline = light.deadline
    precondition(!light.demonstrating && light.direction(at: tick(2.4)) == point)
    light.slide(.direction, to: 0.87, began: false, reduce: false, at: tick(2.44))
    precondition(light.deadline == deadline && light.direction(at: tick(3)) == 0.87)
    light.resetHeight(reduce: false, at: tick(3))
    let reset = light.elevation(at: tick(3.1))
    light.slide(.height, to: 64, began: true, reduce: false, at: tick(3.1))
    precondition(light.elevation(at: tick(3.1)) == reset && light.elevation(at: tick(4)) == 64)
    light.settle()
    light.slide(.direction, to: 0.87, began: true, reduce: false, at: tick(4))
    light.slide(.direction, to: 0.7, began: false, reduce: false, at: tick(4.01))
    precondition(!light.moving && light.direction(at: tick(4.01)) == 0.7)
    light.slide(.direction, to: -1, began: true, reduce: true, at: tick(5))
    precondition(light.direction(at: tick(5.05)) > 0 && light.direction(at: tick(5.11)) == 0)
    print("Light tap travel, reversals, drag, interruptions and reduced motion checked")
  }

  static func main() throws {
    checkTravel()
    checkProjection()
    let package = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let resources = package.appendingPathComponent("Resources")
    let catalog = try Catalog.load(at: resources.appendingPathComponent("catalog.json"))
    precondition(catalog.plants.count == 17)
    for step in -1...101 {
      let value = Double(step) / 100
      let mix = ThreadLight.Blend(value)
      precondition((0..<(ThreadLight.directions - 1)).contains(mix.first))
      precondition((0...1).contains(mix.fraction))
      let actual = (Double(mix.first) + Double(mix.fraction)) / Double(ThreadLight.directions - 1)
      precondition(abs(actual - min(1, max(0, value))) < 0.000001)
    }
    for plant in catalog.plants {
      autoreleasepool {
        let photo = bitmap(resources.appendingPathComponent(plant.foliage))
        let name = "mask-" + plant.sku + "-leaf"
        let mask = bitmap(package.appendingPathComponent("Assets.xcassets/\(name).imageset/\(name).png"))
        precondition(photo.width == 1440 && photo.height == 1920)
        precondition(mask.width == 492 && mask.height == 656)
        let key = "shadow-" + plant.sku + "-leaf"
        let original = bitmap(package.appendingPathComponent("Assets.xcassets/\(key).imageset/\(key).png"))
        precondition(ThreadLight.Table.make(background: mask, original: original) { true } == nil)
        checkTable(ThreadLight.Table.make(background: mask, original: original) { false }!, sku: plant.sku)
        precondition(ThreadLight.render(photo: photo, background: mask) { true } == nil)
        let frames = ThreadLight.render(photo: photo, background: mask) { false }!
        precondition(frames.count == ThreadLight.directions)
        checkContrast(photo, frames)
        var previous: CFData?
        for frame in frames {
          precondition(frame.width == ThreadLight.width && frame.height == ThreadLight.height)
          let data = frame.dataProvider!.data!
          if let previous { precondition(!CFEqual(previous, data)) }
          previous = data
          let bytes = CFDataGetBytePtr(data)!
          var changed = 0
          for i in 0..<(frame.width * frame.height) {
            let alpha = bytes[i * 4 + 3]
            if alpha == 0 { continue }
            precondition(alpha <= 105 && bytes[i*4] <= alpha && bytes[i*4+1] <= alpha && bytes[i*4+2] <= alpha)
            precondition(i / frame.width > 0 && i / frame.width < frame.height - 1)
            precondition(i % frame.width > 0 && i % frame.width < frame.width - 1)
            changed += 1
          }
          precondition(changed > 0 && changed < frame.width * frame.height / 2)
          withExtendedLifetime(data) {}
        }
      }
    }
    print("Thread light checked", catalog.plants.count, "plates,", ThreadLight.directions, "directions")
  }
}
