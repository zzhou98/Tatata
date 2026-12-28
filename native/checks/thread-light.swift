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

  static func main() throws {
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
