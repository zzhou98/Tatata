// Build the local, grain-free colour fields and cutouts with macOS Vision.
// Run from the repository root with xcrun swift native/gradients.swift.
import AppKit
import ImageIO
import Vision

typealias RGB = SIMD3<Double>
func rgb(_ n: Int) -> RGB { RGB(Double(n >> 16), Double((n >> 8) & 255), Double(n & 255)) }
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { a + (b - a) * t }
func smooth(_ x: Double) -> Double {
  let u = min(1, max(0, x))
  return u * u * (3 - 2 * u)
}
func glow(_ x: Double, _ y: Double, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double)
  -> Double
{
  let dx = (x - cx) / rx
  let dy = (y - cy) / ry
  return exp(-dx * dx - dy * dy)
}
// Each field starts with coloured thread, not paper. The second and third
// colours describe the veins and reflected light in the leaf photographs.
let colours: [String: [Int]] = [
  "CAB01": [0xc66444, 0x798339, 0xffac76], "CAB02": [0xdf7182, 0xa2ac29, 0xffb797],
  "CAC03": [0x93aa2e, 0x4e7111, 0xd4e35d], "ALA04": [0xd97f76, 0x354e2d, 0xffaf9a],
  "BEB05": [0x401c1f, 0xa13c3f, 0xd79073], "BEA06": [0xcf9183, 0x07533f, 0xffbca6],
  "BEB07": [0xb69b55, 0x465b1b, 0xffbf94], "BEB08": [0xb0a334, 0x78240c, 0xe7be57],
  "ANA09": [0x062b25, 0x087156, 0x75b896], "BEC10": [0x391728, 0x445923, 0xaf5063],
  "BEA11": [0x0b1c48, 0x134fa0, 0x87a9d8], "BEB12": [0x211c28, 0x615068, 0xb9a7a4],
  "BEB13": [0xc8768d, 0x883326, 0xeab1ce], "CAB14": [0xd37a70, 0x84922a, 0xffbd8f],
  "ANA15": [0x040405, 0x610811, 0xca111b], "CAB16": [0xdb626b, 0x8e1726, 0xffab94],
  "ANA17": [0x0e2714, 0x366625, 0x96b562],
]
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(
  "Tatata.swiftpm")
let base = root.appendingPathComponent("Assets.xcassets")
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ciContext = CIContext()
func asset(_ key: String, _ image: CGImage) throws {
  let folder = base.appendingPathComponent(key + ".imageset")
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let url = folder.appendingPathComponent(key + ".png")
  let out = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
  CGImageDestinationAddImage(out, image, nil)
  precondition(CGImageDestinationFinalize(out))
  let json =
    #"{"images":[{"filename":"\#(key).png","idiom":"universal","scale":"1x"}],"info":{"author":"xcode","version":1}}"#
  try json.write(
    to: folder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
}
func field(_ palette: [Int], _ variant: Int, blackRed: Bool) -> CGImage {
  let n = 224
  let a = rgb(palette[0])
  let b = rgb(palette[1])
  let light = rgb(palette[2])
  var data = [UInt8](repeating: 255, count: n * n * 4)
  for j in 0..<n {
    for i in 0..<n {
      let u = Double(i) / Double(n - 1)
      let y = Double(j) / Double(n - 1)
      let x = variant % 2 == 0 ? u : 1 - u
      let alt = variant >= 2
      var shade: RGB
      if blackRed {
        // Black velvet, a red vein and a low reflected glow. No white beam.
        let v = alt ? 1 - y : y
        let red = glow(x, v, alt ? 0.78 : 0.9, alt ? 0.31 : 0.38, 0.34, 0.34)
        let reflected = glow(x, v, 0.09, 0.82, 0.37, 0.25)
        let rim = glow(x, v, 0.51, 0.48, 0.4, 0.28)
        shade = mix(a, b, min(1, reflected * 0.94 + rim * 0.84))
        shade = mix(shade, light, red)
      } else {
        let v = alt ? 1 - y : y
        let vein = glow(x, v, alt ? 0.77 : 0.91, alt ? 0.35 : 0.4, 0.39, 0.32)
        let reflection = glow(x, v, 0.05, 0.76, 0.50, 0.37)
        let centre = glow(x, v, 0.50, 0.50, 0.38, 0.26)
        shade = mix(a, b, min(1, 1.12 * vein + 0.24 * centre))
        shade = mix(shade, light, min(1, 0.84 * reflection + 0.32 * centre))
        // Keep saturated highlights away from the title and footer. Both
        // the card and the full page use this exact same colour field.
        let edge = 1 - smooth((min(y, 1 - y) - 0.10) / 0.22)
        shade = mix(shade, a, 0.64 * edge)
      }
      let k = (j * n + i) * 4
      for c in 0...2 { data[k + c] = UInt8(clamping: Int(shade[c].rounded())) }
    }
  }
  return CGImage(
    width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 4 * n, space: space,
    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
    provider: CGDataProvider(data: Data(data) as CFData)!, decode: nil, shouldInterpolate: true,
    intent: .defaultIntent)!
}
func cutout(_ url: URL) throws -> CGImage {
  let h = VNImageRequestHandler(url: url)
  let req = VNGenerateForegroundInstanceMaskRequest()
  try h.perform([req])
  guard let obs = req.results?.first else { throw CocoaError(.fileReadCorruptFile) }
  let mask = try obs.generateScaledMaskForImage(forInstances: obs.allInstances, from: h)
  let ci = CIImage(cvPixelBuffer: mask)
  let ratio = 480 / ci.extent.width
  let scaled = ci.transformed(by: CGAffineTransform(scaleX: ratio, y: ratio))
  // Vision includes a narrow strip of the studio backdrop. Pull the matte
  // inside the embroidery by one mask pixel before feathering the edge.
  let background = scaled.clampedToExtent().applyingFilter(
    "CIMorphologyMinimum", parameters: ["inputRadius": 1.0]
  )
  .applyingFilter("CIGaussianBlur", parameters: ["inputRadius": 0.62])
  .applyingFilter("CIColorInvert").applyingFilter("CIMaskToAlpha")
  // Keep the outside fully opaque so no photographed white paper leaks
  // through the antialiasing. Preserve a short ramp on the embroidery side.
  let rect = CGRect(x: -6, y: -8, width: 492, height: 656)
  var data = [UInt8](repeating: 0, count: 492 * 656 * 4)
  ciContext.render(background, toBitmap: &data, rowBytes: 492 * 4,
    bounds: rect, format: .RGBA8, colorSpace: space)
  var alpha = [UInt8](repeating: 0, count: 492 * 656)
  for y in 0..<656 {
    for x in 0..<492 {
      let a = Double(data[(y * 492 + x) * 4 + 3]) / 255
      alpha[y * 492 + x] = UInt8((255 * smooth((a - 0.045) / 0.62)).rounded())
    }
  }
  return alphaTexture(alpha, width: 492, height: 656)
}

// Texture RGB is always black. Only the coverage channel carries information.
func alphaTexture(_ alpha: [UInt8], width: Int, height: Int) -> CGImage {
  var rgba = [UInt8](repeating: 0, count: width * height * 4)
  for i in alpha.indices { rgba[4 * i + 3] = alpha[i] }
  return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
    bytesPerRow: width * 4, space: space,
    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
    provider: CGDataProvider(data: Data(rgba) as CFData)!, decode: nil,
    shouldInterpolate: true, intent: .defaultIntent)!
}

func pixels(_ url: URL, width: Int, height: Int) throws -> [UInt8] {
  guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
  else { throw CocoaError(.fileReadCorruptFile) }
  var bytes = [UInt8](repeating: 0, count: width * height * 4)
  bytes.withUnsafeMutableBytes { data in
    let ctx = CGContext(data: data.baseAddress, width: width, height: height, bitsPerComponent: 8,
      bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
  }
  return bytes
}
// Blur light loss and sample weight together. Normalising after the two passes
// extends the photographed shadow beneath the cutout. Treating the hidden
// subject as zero shadow instead creates a bright seam right along its edge.
func shadowTexture(_ samples: [SIMD2<Double>], width: Int, height: Int) -> CGImage {
  let radius = 9
  let kernel = (0...radius).map { exp(-Double($0 * $0) / (2 * 2.2 * 2.2)) }
  var row = [SIMD2<Double>](repeating: .zero, count: samples.count)
  var alpha = [UInt8](repeating: 0, count: samples.count)
  for y in 0..<height {
    for x in 0..<width {
      let i = y * width + x
      var sum = SIMD2<Double>.zero
      for dx in max(-radius, -x)...min(radius, width - x - 1) {
        sum += samples[i + dx] * kernel[abs(dx)]
      }
      row[i] = sum
    }
  }
  for y in 0..<height {
    for x in 0..<width {
      let i = y * width + x
      var sum = SIMD2<Double>.zero
      for dy in max(-radius, -y)...min(radius, height - y - 1) {
        sum += row[i + dy * width] * kernel[abs(dy)]
      }
      if sum.y > 0 { alpha[i] = UInt8((255 * sum.x / sum.y).rounded()) }
    }
  }
  return alphaTexture(alpha, width: width, height: height)
}

// The studio lighting falls from left to right. Estimate the unshadowed
// floor from the left of each scanline, corrected for the falloff below the
// pots. Store just the light loss, so a change of hue never reveals grey paper.
func castShadow(_ url: URL, sku: String, leaf: Bool) throws -> CGImage {
  let key = "mask-" + sku + (leaf ? "-leaf" : "-pot")
  let mask = try pixels(base.appendingPathComponent(key + ".imageset/" + key + ".png"),
    width: 492, height: 656)
  let photo = try pixels(url, width: 480, height: 640)
  func luminance(_ x: Int, _ y: Int) -> Double {
    let i = (480 * y + x) * 4
    return 0.21 * Double(photo[i]) + 0.72 * Double(photo[i+1]) + 0.07 * Double(photo[i+2])
  }
  func sample(_ x: Int, _ y: Int) -> Double {
    var sum = 0.0
    for j in (y-2)...(y+2) {
      for i in x..<(x+32) { sum += luminance(i, j) }
    }
    return sum / 160
  }
  let falloff = sample(10, 595) - sample(438, 595)
  // Flat-lay leaves cast shadows all around their silhouette. Estimate the
  // paper brightness from the outer corners, clear of the embroidery.
  let leftTop = sample(10, 30), rightTop = sample(438, 30)
  let leftBottom = sample(10, 595), rightBottom = sample(438, 595)
  let w = 492, h = leaf ? 640 : 288
  var samples = [SIMD2<Double>](repeating: .zero, count: w * h)
  var peak = 0.0
  for row in 0..<h {
    let y = row + (leaf ? 0 : 304)
    let v = Double(y) / 640
    let floor = leaf ? leftTop + (leftBottom - leftTop) * v : sample(10, y)
    let right = rightTop + (rightBottom - rightTop) * v
    let fade = smooth(Double(row) / 78) * smooth(Double(h - row) / 30)
    for col in 0..<w {
      let x = min(479, max(0, col - 6))
      // Skip the mixed foreground/background pixels, including a two-pixel
      // border. They are filled by normalised samples from the floor side.
      let k = (y + 8) * w + col
      guard mask[k * 4 + 3] == 255 else { continue }
      if col >= 2 && col < w - 2 {
        let trusted = [-2, 2, -2*w, 2*w, -w-1, -w+1, w-1, w+1].allSatisfy {
          mask[(k + $0) * 4 + 3] > 245
        }
        guard trusted else { continue }
      }
      let u = Double(x) / 480
      let light = max(1, leaf ? floor + (right - floor) * u : floor - falloff * u * u)
      let loss = max(0, 1 - luminance(x, y) / light - (leaf ? 0.025 : 0.012))
      let extent = leaf ? 1 : fade * smooth((u - 0.12) / 0.18)
      let alpha = min(0.65, 1.12 * loss) * extent
      if leaf || ((465...490).contains(y) && (302...348).contains(x)) {
        peak = max(peak, alpha)
      }
      samples[row * w + col] = SIMD2(alpha, 1)
    }
  }
  precondition(peak > 0.12, "No contact shadow for " + sku)
  return shadowTexture(samples, width: w, height: h)
}
struct Entry: Decodable { let sku, cover: String }
struct Catalogue: Decodable { let plants: [Entry] }
let entries = try JSONDecoder().decode(
  Catalogue.self, from: Data(contentsOf: root.appendingPathComponent("Resources/catalog.json")))
let leafOnly = CommandLine.arguments.firstIndex(of: "--leaf").map { flag in
  precondition(flag + 1 < CommandLine.arguments.count, "Expected a SKU after --leaf")
  let sku = CommandLine.arguments[flag + 1]
  precondition(entries.plants.contains { $0.sku == sku }, "Unknown SKU")
  return sku
}
for p in entries.plants {
  let sku = p.sku
  let cover = root.appendingPathComponent("Resources/" + p.cover.replacingOccurrences(of: "/", with: "_"))
  let foliage = root.appendingPathComponent("Resources/foliage-" + sku + ".jpg")
  if CommandLine.arguments.contains("--pots-only") {
    precondition(leafOnly == nil)
    try asset("mask-\(sku)-pot", cutout(cover))
    try asset("shadow-\(sku)", castShadow(cover, sku: sku, leaf: false))
    print(sku)
    fflush(stdout)
    continue
  }
  if let leafOnly {
    guard leafOnly == sku else { continue }
    try asset("mask-\(sku)-leaf", cutout(foliage))
    try asset("shadow-\(sku)-leaf", castShadow(foliage, sku: sku, leaf: true))
    print(sku)
    continue
  }
  if !CommandLine.arguments.contains("--shadows-only") {
    guard let shades = colours[sku] else { fatalError(sku) }
    for v in 0...3 { try asset("field-\(sku)-\(v)", field(shades, v, blackRed: sku == "ANA15")) }
    if !CommandLine.arguments.contains("--fields-only") {
      try asset("mask-\(sku)-pot", cutout(cover))
      try asset("mask-\(sku)-leaf", cutout(foliage))
    }
  }
  if !CommandLine.arguments.contains("--fields-only") {
    try asset("shadow-\(sku)", castShadow(cover, sku: sku, leaf: false))
    try asset("shadow-\(sku)-leaf", castShadow(foliage, sku: sku, leaf: true))
  }
  print(sku)
  fflush(stdout)
}
