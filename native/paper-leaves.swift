// Compile coverage only. The app renders the same sRGB photograph as the album.
// Run with xcrun swift native/paper-leaves.swift after updating the singles.
import Foundation
import Vision
import CoreImage

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let counts = try JSONDecoder().decode([String:Int].self, from: Data(contentsOf: root.appendingPathComponent("leaf-counts.json")))
let bundle = root.appendingPathComponent("Tatata.swiftpm")
let ci = CIContext()
struct Candidate {
  let index, area: Int
  let bounds: CGRect
  let coverage: CGImage
}

func measure(_ sku: String, _ index: Int) throws -> Candidate {
  let url = bundle.appendingPathComponent("Resources/foliage-\(sku)-\(index).jpg")
  let handler = VNImageRequestHandler(url: url)
  let request = VNGenerateForegroundInstanceMaskRequest()
  try handler.perform([request])
  guard let observation = request.results?.first else { fatalError(url.path) }
  let mask = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
  let image = CIImage(cvPixelBuffer: mask)
  let w = Int(image.extent.width), h = Int(image.extent.height)
  precondition(w == 1440 && h == 1920)
  var bytes = [UInt8](repeating: 0, count: w*h)
  ci.render(image, toBitmap: &bytes, rowBytes: w, bounds: image.extent, format: .L8, colorSpace: nil)
  var x0 = w, x1 = 0, y0 = h, y1 = 0, area = 0
  for i in bytes.indices where bytes[i] > 127 {
    area += 1
    x0 = min(x0, i % w); x1 = max(x1, i % w)
    y0 = min(y0, i / w); y1 = max(y1, i / w)
  }
  precondition(area > 0 && min(x0,y0,w-x1,h-y1) > 5)
  let bounds = CGRect(x: x0-4, y: h-1-y1-4, width: x1-x0+9, height: y1-y0+9)
  // Pull the low-confidence outer fringe of the tabletop shadow off the edge.
  let clipped = image.applyingFilter("CIColorMatrix", parameters: [
    "inputRVector": CIVector(x: 2, y: 0, z: 0, w: 0),
    "inputGVector": CIVector(x: 0, y: 2, z: 0, w: 0),
    "inputBVector": CIVector(x: 0, y: 0, z: 2, w: 0),
    "inputBiasVector": CIVector(x: -0.75, y: -0.75, z: -0.75, w: 0)
  ])
  let coverage = ci.createCGImage(clipped, from: image.extent, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())!
  return Candidate(index: index, area: area, bounds: bounds, coverage: coverage)
}

for sku in counts.keys.sorted() {
  try autoreleasepool {
    let choices = try (1...counts[sku]!).map { try measure(sku, $0) }
    // ANA17's left master was reduced to 81.8% to fit its long diagonal.
    func physicalArea(_ c: Candidate) -> Double {
      Double(c.area) / (sku == "ANA17" && c.index == 1 ? 0.818 * 0.818 : 1)
    }
    let best = choices.max { physicalArea($0) < physicalArea($1) }!
    let folder = bundle.appendingPathComponent("Assets.xcassets/paper-\(sku).dataset")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let png = NSMutableData()
    let destination = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, best.coverage, nil)
    precondition(CGImageDestinationFinalize(destination))
    let entry: [String:Any] = ["index": best.index, "areas": choices.map(\.area),
      "bounds": [best.bounds.minX,best.bounds.minY,best.bounds.width,best.bounds.height],
      "mask": png.base64EncodedString()]
    try JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys, .withoutEscapingSlashes])
      .write(to: folder.appendingPathComponent("mask.json"), options: .atomic)
    let contents = #"{"data":[{"filename":"mask.json","idiom":"universal"}],"info":{"author":"xcode","version":1}}"#
    try contents.write(to: folder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    print(sku, best.index, choices.map(\.area))
  }
}
