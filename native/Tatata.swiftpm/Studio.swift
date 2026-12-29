import Accelerate
import Darwin
import zlib
import ImageIO
import Observation
import os.signpost
import SwiftUI
import UIKit

enum Tone {
  static let resize = Animation.spring(duration: 0.56, bounce: 0.38)
  static let paper = Color(red: 0.98, green: 0.976, blue: 0.953)
  static let ink = Color(red: 0.094, green: 0.247, blue: 0.188)
  static let gold = Color(red: 1, green: 0.855, blue: 0.243)
  static let card = Color(red: 0.97, green: 0.928, blue: 0.73)
  static func title(_ size: CGFloat) -> Font {
    .system(size: size, weight: .medium, design: .serif)
  }
}
extension ThreadColor {
  var uiColor: UIColor {
    UIColor(
      red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: 1)
  }

}

// Poster-only encoder. The artwork is opaque sRGB. Compress the finished
// scanlines as they arrive, so neither the provider nor ImageIO ever needs
// the full 28 MiB bitmap. Alpha-bearing flower cards keep the ImageIO path.
private final class PosterRows {
  // A 630-row poster strip divides into seven full six-worker batches.
  // The final partial batch is also valid on devices with fewer cores.
  private static let blockRows = 15
  private static let lanes = min(6, max(2, ProcessInfo.processInfo.activeProcessorCount))
  static let batch = lanes * blockRows
  private let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  private let file: FileHandle
  private let width, height: Int
  private var written = 0
  // Used only during concurrentPerform. The actor owns the CGContext
  // until all workers finish and none of them writes to this bitmap.
  private struct Source: @unchecked Sendable {
    let pixels: UnsafeMutableRawPointer
    let rgba: Bool
    let rowBytes: Int
    let width: Int
  }
  // Each worker reads one slice of an immutable row batch and owns its
  // deflater and output. A sync flush closes the block on a byte boundary.
  // The next block starts with an empty dictionary. Only the last one sets
  // BFINAL. All blocks belong to the same PNG zlib stream.
  private final class Block: @unchecked Sendable {
    private let stream = UnsafeMutablePointer<z_stream>.allocate(capacity: 1)
    private var initialized = false
    private var rgb: Data
    private var bytes: Data
    private var count = 0
    private(set) var adler: uLong = 1
    private(set) var length = 0

    init?(capacity: Int) {
      rgb = Data(count: capacity)
      bytes = Data(count: capacity + capacity / 8 + 1024)
      stream.initialize(to: z_stream())
      guard deflateInit2_(stream, Z_BEST_SPEED, Z_DEFLATED, -15, 8, Z_RLE,
                          ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return nil }
      initialized = true
    }
    deinit {
      if initialized { deflateEnd(stream) }
      stream.deinitialize(count: 1)
      stream.deallocate()
    }
    func encode(_ source: Source, offset: Int, rows: Int, last: Bool) {
      count = 0
      let stride = source.width * 3 + 1
      // The RGB scratch space and the deflater both stay on this worker.
      let ok = rgb.withUnsafeMutableBytes { (data: UnsafeMutableRawBufferPointer) -> Bool in
        var src = vImage_Buffer(data: source.pixels + offset * source.rowBytes,
          height: UInt(rows), width: UInt(source.width), rowBytes: source.rowBytes)
        var dst = vImage_Buffer(data: data.baseAddress! + 1, height: UInt(rows),
          width: UInt(source.width), rowBytes: stride)
        let flags = vImage_Flags(kvImageDoNotTile)
        let status = source.rgba ? vImageConvert_RGBA8888toRGB888(&src, &dst, flags)
                                 : vImageConvert_BGRA8888toRGB888(&src, &dst, flags)
        guard status == kvImageNoError else { return false }
        Self.filterSub(data, stride: stride, rows: rows)
        return true
      }
      guard ok else { return }
      rgb.withUnsafeBytes { compress($0, length: rows * stride, last: last) }
    }
    // PNG Sub stores byte differences from the previous RGB pixel. Work
    // backwards in place so the original neighbours are always available.
    // Each row resets independently and its first pixel remains literal.
    private static func filterSub(_ data: UnsafeMutableRawBufferPointer, stride: Int, rows: Int) {
      for row in 0..<rows {
        let start = row * stride
        data[start] = 1
        let limit = start + 4
        var end = start + stride
        while end - 64 >= limit {
          end -= 64
          let current = data.loadUnaligned(fromByteOffset: end, as: SIMD64<UInt8>.self)
          let left = data.loadUnaligned(fromByteOffset: end - 3, as: SIMD64<UInt8>.self)
          data.storeBytes(of: current &- left, toByteOffset: end, as: SIMD64<UInt8>.self)
        }
        while end > limit {
          end -= 1
          data[end] &-= data[end - 3]
        }
      }
    }
    private func compress(_ source: UnsafeRawBufferPointer, length: Int, last: Bool) {
      let z = stream
      guard deflateReset(z) == Z_OK, let start = source.baseAddress else { return }
      // Reserve the PNG length, type and CRC in the same allocation.
      let available = bytes.count - 12
      let ok = bytes.withUnsafeMutableBytes { (out: UnsafeMutableRawBufferPointer) -> Bool in
        let input = start.assumingMemoryBound(to: Bytef.self)
        adler = adler32(1, input, uInt(length))
        self.length = length
        z.pointee.next_in = UnsafeMutablePointer(mutating: input)
        z.pointee.avail_in = uInt(length)
        let buffer = out.bindMemory(to: Bytef.self).baseAddress!
        z.pointee.next_out = buffer + 8
        z.pointee.avail_out = uInt(available)
        defer { z.pointee.next_in = nil; z.pointee.next_out = nil }
        guard deflate(z, last ? Z_FINISH : Z_SYNC_FLUSH) == (last ? Z_STREAM_END : Z_OK),
              z.pointee.avail_in == 0, z.pointee.avail_out > 0 else { return false }
        let size = available - Int(z.pointee.avail_out)
        out.storeBytes(of: UInt32(size).bigEndian, as: UInt32.self)
        out.storeBytes(of: UInt32(0x49444154).bigEndian, toByteOffset: 4, as: UInt32.self) // IDAT
        let crc = crc32(0, buffer + 4, uInt(size + 4))
        out.storeBytes(of: UInt32(crc).bigEndian, toByteOffset: 8 + size, as: UInt32.self)
        return true
      }
      if ok { count = 12 + available - Int(z.pointee.avail_out) }
    }
    var chunk: Data? { count > 0 ? bytes.prefix(count) : nil }
  }

  private let blocks: [Block]
  private var checksum: uLong = 1

  init?(width: Int, height: Int) {
    self.width = width
    self.height = height
    let rowBytes = width * 3 + 1
    var encoders: [Block] = []
    for _ in 0..<Self.lanes {
      guard let block = Block(capacity: rowBytes * Self.blockRows) else { return nil }
      encoders.append(block)
    }
    blocks = encoders
    guard FileManager.default.createFile(atPath: url.path, contents: nil),
          let handle = try? FileHandle(forWritingTo: url) else {
      try? FileManager.default.removeItem(at: url)
      return nil
    }
    file = handle
    do {
      try file.write(contentsOf: [137, 80, 78, 71, 13, 10, 26, 10] as [UInt8])
      var header = Self.word(width) + Self.word(height)
      header.append(contentsOf: [8, 2, 0, 0, 0]) // 8-bit RGB, non-interlaced
      try chunk("IHDR", header)
      try chunk("sRGB", Data([0]))
    } catch { return nil }
  }

  deinit {
    try? file.close()
    try? FileManager.default.removeItem(at: url)
  }

  private static func word(_ n: Int) -> Data {
    withUnsafeBytes(of: UInt32(n).bigEndian) { Data($0) }
  }

  private func chunk(_ name: String, _ bytes: Data) throws {
    let code = Data(name.utf8)
    let seed = code.withUnsafeBytes { crc32(0, $0.bindMemory(to: Bytef.self).baseAddress, 4) }
    var crc = seed
    if !bytes.isEmpty {
      crc = bytes.withUnsafeBytes { crc32(seed, $0.bindMemory(to: Bytef.self).baseAddress, uInt($0.count)) }
    }
    try file.write(contentsOf: Self.word(bytes.count) + code)
    try file.write(contentsOf: bytes)
    try file.write(contentsOf: Self.word(Int(crc)))
  }

  func append(_ context: CGContext, at top: Int, rows: Int) -> Bool {
    guard !Task.isCancelled, top == written, rows > 0, rows <= context.height, rows <= Self.batch, top + rows <= height,
          context.width == width, let pixels = context.data else { return false }
    return append(pixels, rgba: false, stride: context.bytesPerRow, top: top, rows: rows)
  }

  // A native, opaque, sRGB strip may already be in byte order suitable
  // for vImage. Consume its provider synchronously with a bounded lifetime.
  // Leave unsupported colour spaces and pixel formats to Core Graphics.
  func appendNative(_ image: CGImage, at top: Int, rows: Int, inset: Int) -> Bool? {
    guard image.width == width, image.bitsPerPixel == 32, image.bitsPerComponent == 8,
          image.alphaInfo == .noneSkipLast, image.bitmapInfo.rawValue == CGImageAlphaInfo.noneSkipLast.rawValue,
          image.colorSpace?.name == CGColorSpace.sRGB, image.decode == nil,
          image.bytesPerRow >= 4 * width, inset + rows <= image.height,
          let data = image.dataProvider?.data, CFDataGetLength(data) >= image.bytesPerRow * image.height,
          let bytes = CFDataGetBytePtr(data) else { return nil }
    return withExtendedLifetime(data) {
      let start = UnsafeMutableRawPointer(mutating: bytes) + inset * image.bytesPerRow
      for offset in Swift.stride(from: 0, to: rows, by: Self.batch) {
        guard append(start + offset * image.bytesPerRow, rgba: true, stride: image.bytesPerRow,
                     top: top + offset, rows: min(Self.batch, rows - offset)) else { return false }
      }
      return true
    }
  }

  private func append(_ pixels: UnsafeMutableRawPointer, rgba: Bool, stride: Int, top: Int, rows: Int) -> Bool {
    guard !Task.isCancelled, top == written, rows > 0, rows <= Self.batch, top + rows <= height else { return false }
    let final = top + rows == height
    let used = (rows + Self.blockRows - 1) / Self.blockRows
    let workers = blocks
    let source = Source(pixels: pixels, rgba: rgba, rowBytes: stride, width: width)
    DispatchQueue.concurrentPerform(iterations: used) { index in
      let offset = index * Self.blockRows
      workers[index].encode(source, offset: offset, rows: min(Self.blockRows, rows - offset),
                            last: final && index == used - 1)
    }
    do {
      // RFC 1950 wrapper around the ordered DEFLATE blocks.
      if top == 0 { try chunk("IDAT", Data([0x78, 0x01])) }
      for block in blocks.prefix(used) {
        guard let payload = block.chunk else { return false }
        // Each worker checksums its own hot scanlines. Combine in file
        // order without a serial pass over the uncompressed batch.
        checksum = adler32_combine(checksum, block.adler, .init(block.length))
        try file.write(contentsOf: payload)
      }
      if final {
        try chunk("IDAT", Self.word(Int(checksum)))
        try chunk("IEND", Data())
      }
      written += rows
      return true
    } catch { return false }
  }

  func finish() -> Data? {
    guard written == height else { return nil }
    return try? Data(contentsOf: url, options: .alwaysMapped)
  }
}

// Reuse one strip for opaque posters. Transparent card exports keep their
// existing bitmap surface. Neither path draws on the UI thread.
private actor PrintRaster {
  private let width: Int
  private let height: Int
  private let scale: CGFloat
  private var context: CGContext?
  private let streamPNG: Bool
  private var poster: PosterRows?

  init(size: CGSize, scale: CGFloat, streamPNG: Bool) {
    self.streamPNG = streamPNG
    self.scale = scale
    width = Int((size.width * scale).rounded())
    height = Int((size.height * scale).rounded())
  }

  func append(_ image: CGImage, at top: Int, rows: Int, inset: Int) -> Bool {
    guard !Task.isCancelled, image.width == width, inset + rows <= image.height else { return false }
    if streamPNG { samplePoster("raster-\(top)") }
    defer { if streamPNG { samplePoster("written-\(top)") } }
    if streamPNG && poster == nil {
      guard let encoder = PosterRows(width: width, height: height) else { return false }
      poster = encoder
    }
    if let poster, !Resources.useMappedPanels, let result = autoreleasepool(invoking: {
      poster.appendNative(image, at: top, rows: rows, inset: inset)
    }) {
      if top == 0 { samplePoster("nativeRows") }
      return result
    }
    if context == nil {
      let surfaceHeight = poster == nil ? height : min(rows, PosterRows.batch)
      guard let space = streamPNG ? CGColorSpace(name: CGColorSpace.sRGB) : image.colorSpace else { return false }
      context = CGContext(data: nil, width: width, height: surfaceHeight, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
      context?.setBlendMode(.copy)
      context?.interpolationQuality = .none
    }
    guard let context else { return false }
    // The overlap is needed for the SwiftUI draw only. Transfer the interior
    // in small batches instead of duplicating a complete high-resolution strip.
    for offset in stride(from: 0, to: rows, by: context.height) {
      guard !Task.isCancelled else { return false }
      let count = min(rows - offset, context.height)
      let bottom = context.height - (poster == nil ? top : 0)
      let ok = autoreleasepool {
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: bottom - count, width: width, height: count))
        context.draw(image, in: CGRect(x: 0, y: bottom + inset + offset - image.height,
                                       width: width, height: image.height))
        context.restoreGState()
        return poster?.append(context, at: top + offset, rows: count) ?? true
      }
      if !ok { return false }
    }
    return true
  }

  func finishPNG() -> Data? {
    defer { context = nil; poster = nil }
    return Task.isCancelled ? nil : poster?.finish()
  }

  func finish() -> UIImage? {
    defer { context = nil }
    guard !Task.isCancelled, !streamPNG, let bitmap = context?.makeImage() else { return nil }
    return UIImage(cgImage: bitmap, scale: scale, orientation: .up)
  }
}

enum Resources {
  static var bundle: Bundle {
    #if SWIFT_PACKAGE
      return .module
    #else
      return .main
    #endif
  }
  static func file(_ path: String) -> URL? {
    let name = path.replacingOccurrences(of: "/", with: "_")
    return bundle.url(forResource: name, withExtension: nil)
      ?? bundle.url(forResource: name, withExtension: nil, subdirectory: "Resources")
  }
  static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.totalCostLimit = 100 * 1024 * 1024
    return cache
  }()
  static func cached(_ path: String, _ size: Int) -> UIImage? {
    cache.object(forKey: "\(path)-\(size)" as NSString)
  }
  static func discardPreview(_ path: String, _ size: Int) {
    cache.removeObject(forKey: "\(path)-\(size)" as NSString)
  }
  static let decoding: OperationQueue = {
    let queue = OperationQueue()
    queue.name = "Tatata image decoding"
    queue.maxConcurrentOperationCount = 2
    queue.qualityOfService = .userInitiated
    return queue
  }()
  // The cover, detail pager and zoom reader can ask for the same bitmap
  // together. Only the owner removes the pending task, even on cancellation.
  @MainActor private static var pending: [String: Task<UIImage, Never>] = [:]
  // The pager owns its previews until dismantle. Share existing hits and
  // in-flight work, but don't leave a second owner for reader-only decodes.
  @MainActor static func load(_ path: String, _ size: Int, retainPreview: Bool = true) async -> UIImage? {
    guard !Task.isCancelled else { return nil }
    if let hit = cached(path, size) { return hit }
    let key = "\(path)-\(size)"
    if let existing = pending[key] { return await existing.value }
    let job = Task<UIImage, Never> {
      await withCheckedContinuation { result in
        decoding.addOperation {
          let decoded = autoreleasepool { image(path, size, retainPreview: retainPreview) }
          result.resume(returning: decoded)
        }
      }
    }
    pending[key] = job
    defer { pending[key] = nil }
    return await job.value
  }
  // Paper cards use the album's actual, largest single leaf. Only the
  // silhouette and tight frame are compiled separately, never a new photo.
  private struct PaperMask: Decodable {
    let index: Int
    let bounds: [Int]
    let mask: Data
  }

  // Print-only leaf and panel surfaces can outlive the SwiftUI draw. Back their
  // pixels with an unlinked, preallocated file. Only the image provider
  // owns the mapping. A low disk budget falls back to the normal bitmap.
  private static func printSurface(width: Int, height: Int, space: CGColorSpace,
                                   opaque: Bool = false, draw: (CGContext) -> Void) -> CGImage? {
    guard width > 0, height > 0, width <= 2048, height <= 2048 else { return nil }
    let stride = (width * 4 + 63) & ~63
    let length = stride * height
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let fd = open(url.path, O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
    guard fd >= 0 else { return nil }
    defer { close(fd) }
    guard unlink(url.path) == 0 else {
      try? FileManager.default.removeItem(at: url)
      return nil
    }
    var store = fstore_t(fst_flags: UInt32(F_ALLOCATEALL), fst_posmode: Int32(F_PEOFPOSMODE),
                         fst_offset: 0, fst_length: off_t(length), fst_bytesalloc: 0)
    guard fcntl(fd, F_PREALLOCATE, &store) == 0, store.fst_bytesalloc >= off_t(length),
          ftruncate(fd, off_t(length)) == 0,
          let pixels = mmap(nil, length, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0),
          pixels != MAP_FAILED else { return nil }
    guard let provider = CGDataProvider(dataInfo: nil, data: pixels, size: length, releaseData: { _, p, size in
      munmap(UnsafeMutableRawPointer(mutating: p), size)
    }) else { munmap(pixels, length); return nil }
    return withExtendedLifetime(provider) {
      let alpha: CGImageAlphaInfo = opaque ? .noneSkipFirst : .premultipliedFirst
      let flags = CGBitmapInfo.byteOrder32Little.rawValue | alpha.rawValue
      guard let bitmap = CGContext(data: pixels, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: stride, space: space, bitmapInfo: flags) else { return nil }
      draw(bitmap)
      bitmap.flush()
      return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
        space: space, bitmapInfo: CGBitmapInfo(rawValue: flags), provider: provider,
        decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
  }

  // The screen and print share the same bounds and compressed mask.
  // Cache only the small source record, never the expanded alpha plane.
  private final class MaskRecord {
    let source: PaperMask
    init(_ source: PaperMask) { self.source = source }
  }
  private static let maskRecords: NSCache<NSString, MaskRecord> = {
    let cache = NSCache<NSString, MaskRecord>()
    cache.totalCostLimit = 1024 * 1024
    return cache
  }()
  private static func leafMask(_ name: String) -> PaperMask? {
    if let hit = maskRecords.object(forKey: name as NSString) { return hit.source }
    guard let data = NSDataAsset(name: name, bundle: bundle)?.data,
          let info = try? JSONDecoder().decode(PaperMask.self, from: data),
          info.bounds.count == 4 else { return nil }
    maskRecords.setObject(MaskRecord(info), forKey: name as NSString, cost: info.mask.count)
    return info
  }

  private static func singleLeaf(_ path: String, _ size: Int, printing: Bool, mappedOnly: Bool = false) -> CGImage? {
    let paper = path.hasPrefix("paper-leaf/")
    let key = String(path.dropFirst(paper ? "paper-leaf/".count : "mix/".count))
    let sku = String(key.prefix(while: { $0 != "-" }))
    guard let info = leafMask((paper ? "paper-" : "mix-") + key),
          let url = file("foliage-\(sku)-\(info.index).jpg"),
          let photo = CGImageSourceCreateWithURL(url as CFURL, nil),
          let mask = CGImageSourceCreateWithData(info.mask as CFData, nil)
    else { return nil }
    let b = info.bounds
    let upright = paper ? nil : PlantArrangement.uprightCrop(sku, photo: info.index)
    let rect = upright?.bounds ?? CGRect(x: b[0], y: b[1], width: b[2], height: b[3])
    let scale = min(1, CGFloat(size) / max(rect.width, rect.height))
    func thumbnail(_ source: CGImageSource) -> CGImage? {
      // At native size the upright photo and its registered mask already
      // have identical pixel grids. Avoid allocating two extra thumbnails.
      if scale == 1 {
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary)
      }
      return CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: Int(ceil(1920 * scale)),
        kCGImageSourceShouldCacheImmediately: true
      ] as CFDictionary)
    }
    guard let image = thumbnail(photo), let alpha = thumbnail(mask),
          let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    let width = Int(ceil(rect.width * scale))
    let height = Int(ceil(rect.height * scale))
    // Both surfaces use exactly the same photo, mask and transform.
    func draw(_ context: CGContext) {
      // For a pixel-aligned, unrotated print the mask only needs to
      // cover the cutout. Keep the original transform for scaled artwork,
      // diagonal leaves and any asset with a different registration.
      if printing, !paper, scale == 1, upright == nil, rect == rect.integral,
         alpha.width == 1440, alpha.height == 1920, image.width == 1440, image.height == 1920,
         CGRect(x: 0, y: 0, width: 1440, height: 1920).contains(rect),
         let clip = alpha.cropping(to: rect) {
        let local = CGRect(origin: .zero, size: rect.size)
        context.interpolationQuality = .high
        context.clip(to: local, mask: clip)
        context.draw(image, in: CGRect(x: -rect.minX, y: rect.maxY - 1920, width: 1440, height: 1920))
        return
      }
      context.translateBy(x: -rect.minX * scale, y: rect.maxY * scale)
      if let upright { context.rotate(by: upright.degrees * .pi / 180) }
      let frame = CGRect(x: upright == nil ? 0 : -720 * scale,
                         y: (upright == nil ? -1920 : -960) * scale,
                         width: 1440 * scale, height: 1920 * scale)
      context.interpolationQuality = .high
      context.clip(to: frame, mask: alpha)
      context.draw(image, in: frame)
    }
    // Small leaves cost less than a separate mapping and are short-lived.
    if printing, useMappedPanels, !paper, size >= 1600, width * height >= 262_144,
       let mapped = printSurface(width: width, height: height, space: space, draw: draw) {
      return mapped
    }
    if mappedOnly { return nil }
    let flags = printing && !paper
      ? CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
      : CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
      bytesPerRow: 0, space: space, bitmapInfo: flags) else { return nil }
    draw(context)
    return context.makeImage()
  }

  // Print assets live only through the synchronous SwiftUI draw. Keep them
  // out of the scrolling cache, even when the renderer requests a leaf twice.
  @TaskLocal private static var printImages: [String: UIImage] = [:]

  // Keep completed mobile panels and high-resolution cutouts reclaimable.
  static var useMappedPanels: Bool {
    #if targetEnvironment(macCatalyst)
    false
    #else
    true
    #endif
  }

  private static func printLeaf(_ path: String, _ pixels: Int) async -> UIImage? {
    guard path.hasPrefix("mix/"), !Task.isCancelled else { return nil }
    if let hit = cached(path, pixels) { return hit }
    return await withCheckedContinuation { result in
      decoding.addOperation {
        let leaf: UIImage? = autoreleasepool {
          guard let cut = singleLeaf(path, pixels, printing: true, mappedOnly: useMappedPanels) else { return nil }
          return UIImage(cgImage: cut)
        }
        result.resume(returning: leaf)
      }
    }
  }

  // A poster owns its cutouts. No gallery entry or future export can
  // retain them. The background work is bounded by the existing two-worker
  // decoder, even when the language or the selection changes.
  @MainActor final class PosterLeaves {
    private var images: [String: UIImage] = [:]
    private var remaining: [String: Int] = [:]

    init(_ columns: [[String]]) {
      for paths in columns {
        for path in Set(paths) { remaining[path, default: 0] += 1 }
      }
    }

    func prepare(_ columns: [[String]]) async {
      // Only a live poster can request this work. Limit it to the three
      // visible columns, and never cache the low-space bitmap fallback.
      var seen = Set<String>()
      let paths = columns.prefix(3).flatMap { $0 }.filter { seen.insert($0).inserted }
      await withTaskGroup(of: (String, UIImage?).self) { group in
        var next = paths.makeIterator()
        func enqueue(_ path: String) {
          let pixels = ArrangementArt.resolution(path, 1600)
          group.addTask {
            guard !Task.isCancelled else { return (path, nil) }
            let image = await Resources.printLeaf(path, pixels)
            return (path, image)
          }
        }
        // A phone can use the sheet's opening time to prepare one mapped
        // cutout at a time, without two simultaneous JPEG and mask decodes.
        let workers = UIDevice.current.userInterfaceIdiom == .phone ? 1 : 2
        for _ in 0..<workers { if let path = next.next() { enqueue(path) } }
        for await (path, image) in group {
          guard !Task.isCancelled else { group.cancelAll(); return }
          guard let image else {
            // With little disk space, stop speculating. Draw remaining
            // leaves through the ordinary one-column bitmap fallback.
            group.cancelAll()
            return
          }
          images[path] = image
          if let path = next.next() { enqueue(path) }
        }
      }
    }

    func take(_ path: String, _ pixels: Int) -> UIImage? {
      guard pixels == ArrangementArt.resolution(path, 1600),
            let image = images[path], let count = remaining[path] else { return nil }
      if count == 1 { images[path] = nil; remaining[path] = nil }
      else { remaining[path] = count - 1 }
      return image
    }
  }

  // At most one completed panel is being copied while the next one is
  // composed. The UIKit renderer and all SwiftUI state stay on the main actor.
  nonisolated static func storePanel(_ result: UIImage) async -> UIImage {
    guard !Task.isCancelled, useMappedPanels else { return result }
    return autoreleasepool {
      guard let image = result.cgImage, let space = image.colorSpace,
            let stored = printSurface(width: image.width, height: image.height, space: space,
                                      opaque: true, draw: { context in
              context.setBlendMode(.copy)
              context.interpolationQuality = .none
              context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }) else { return result }
      return UIImage(cgImage: stored, scale: result.scale, orientation: result.imageOrientation)
    }
  }

  #if targetEnvironment(macCatalyst)
  // ImageRenderer can hand back a lazy Metal image. Read only the small
  // share icon on a worker, before a layer commit can wait for its pixels.
  // Preserve the renderer's byte order, colour profile and interpolation.
  nonisolated static func materializeIcon(_ result: UIImage) async -> UIImage {
    guard !Task.isCancelled, let image = result.cgImage, let space = image.colorSpace,
          image.width <= 480, image.height <= 420, image.decode == nil else { return result }
    return autoreleasepool {
      guard let data = image.dataProvider?.data,
            CFDataGetLength(data) >= image.bytesPerRow * image.height,
            let provider = CGDataProvider(data: data),
            let copy = CGImage(width: image.width, height: image.height,
              bitsPerComponent: image.bitsPerComponent, bitsPerPixel: image.bitsPerPixel,
              bytesPerRow: image.bytesPerRow, space: space, bitmapInfo: image.bitmapInfo,
              provider: provider, decode: nil, shouldInterpolate: image.shouldInterpolate,
              intent: image.renderingIntent) else { return result }
      return UIImage(cgImage: copy, scale: result.scale, orientation: result.imageOrientation)
    }
  }
  #endif

  @MainActor static func render<Content: View>(_ files: [(String, Int)], scale: CGFloat,
      size: CGSize? = nil, opaque: Bool = false, sections: Int = 2,
      posterPanel: Bool = false, leaves: PosterLeaves? = nil,
      @ViewBuilder content: () -> Content) async -> UIImage? {
    guard !Task.isCancelled else { return nil }
    var prepared: [String: UIImage] = [:]
    if posterPanel {
      // Consume exact cutouts once per column. Decode only missing ones.
      var seen = Set<String>()
      await withTaskGroup(of: (String, UIImage?).self) { group in
        for (path, pixels) in files {
          let key = "\(path)-\(pixels)"
          guard !Task.isCancelled else { group.cancelAll(); return }
          if seen.insert(key).inserted {
            if let leaf = leaves?.take(path, pixels) {
              prepared[key] = leaf
              continue
            }
            group.addTask { (key, await load(path, pixels, retainPreview: false)) }
          }
        }
        for await (key, image) in group { prepared[key] = image }
      }
      guard prepared.count == seen.count else { return nil }
      samplePoster("decoded")
    } else {
      for (path, size) in files {
        let key = "\(path)-\(size)"
        guard prepared[key] == nil else { continue }
        guard let image = await load(path, size, retainPreview: false) else { return nil }
        prepared[key] = image
      }
    }
    guard !Task.isCancelled else { return nil }
    if let size, size.width * size.height * scale * scale > 4_000_000 {
      let raster = PrintRaster(size: size, scale: scale, streamPNG: false)
      guard await bands(raster, size: size, scale: scale, sections: sections, opaque: opaque,
                        prepared: prepared, content: content) else { return nil }
      return await raster.finish()
    }
    return autoreleasepool {
      $printImages.withValue(prepared) {
        let renderer = ImageRenderer(content: content())
        renderer.scale = scale
        renderer.isOpaque = opaque
        guard let result = renderer.uiImage else { return nil }
        if posterPanel { samplePoster("drawn") }
        return result
      }
    }
  }

  @MainActor static func posterPNG<Content: View>(_ view: Content, size: CGSize) async -> Data? {
    guard let paper = await load("paper-light.png", 1600, retainPreview: false) else { return nil }
    samplePoster("paper")
    let raster = PrintRaster(size: size, scale: 3, streamPNG: true)
    guard await bands(raster, size: size, scale: 3, sections: 4, opaque: true,
                      prepared: ["paper-light.png-1600": paper], content: { view }) else { return nil }
    return await raster.finishPNG()
  }

  @MainActor private static func bands<Content: View>(_ raster: PrintRaster, size: CGSize,
      scale: CGFloat, sections: Int, opaque: Bool, prepared: [String: UIImage], content: () -> Content) async -> Bool {
    let total = Int((size.height * scale).rounded())
    let stride = Int(ceil(size.height / CGFloat(max(1, sections)))) * Int(scale)
    let overlap = 12 * Int(scale)
    let view = $printImages.withValue(prepared) {
      content().frame(width: size.width, height: size.height)
    }
    // One display list per export. Changing just the clip preserves the
    // SwiftUI layout across strips on Catalyst as well as on iOS.
    func stripView(_ start: Int, _ end: Int) -> some View {
      view.offset(y: -CGFloat(start) / scale)
        .frame(width: size.width, height: CGFloat(end - start) / scale, alignment: .top)
        .clipped()
    }
    // Keep four original clip boundaries. While one opaque strip is
    // encoding, allow only the next draw. Mobile transfer still uses
    // the small CGContext batch, never a copy of the strip provider.
    let overlapEncoding = opaque
    let shared = opaque ? ImageRenderer(content: stripView(0, min(stride + overlap, total))) : nil
    shared?.scale = scale
    shared?.isOpaque = true
    // Overlap one immutable strip with the next SwiftUI draw. The same
    // actor still owns the encoder. Join before submitting another strip
    // so the PNG rows stay ordered and no queue of images can accumulate.
    return await withTaskGroup(of: Bool.self) { group in
      defer { group.cancelAll() }
      for top in Swift.stride(from: 0, to: total, by: stride) {
        guard !Task.isCancelled else { return false }
        let rows = min(stride, total - top)
        let start = max(top - overlap, 0)
        let end = min(top + rows + overlap, total)
        let strip = autoreleasepool {
          $printImages.withValue(prepared) {
            if let shared {
              if top != 0 { shared.content = stripView(start, end) }
              return shared.cgImage
            }
            let renderer = ImageRenderer(content: stripView(start, end))
            renderer.scale = scale
            renderer.isOpaque = opaque
            return renderer.cgImage
          }
        }
        guard let strip, !Task.isCancelled else { return false }
        if opaque { samplePoster("strip-\(top)") }
        if overlapEncoding {
          if top != 0, await group.next() != true { return false }
          group.addTask {
            await raster.append(strip, at: top, rows: rows, inset: top - start)
          }
        } else {
          guard await raster.append(strip, at: top, rows: rows, inset: top - start) else { return false }
        }
      }
      if overlapEncoding { return await group.next() == true }
      return true
    }
  }

  static func image(_ path: String, _ size: Int = 1920, retainPreview: Bool = true) -> UIImage {
    let key = "\(path)-\(size)"
    if let image = printImages[key] { return image }
    if let hit = cache.object(forKey: key as NSString) { return hit }
    if path.hasPrefix("paper-leaf/") || path.hasPrefix("mix/"),
       let bitmap = singleLeaf(path, size, printing: !retainPreview) {
      let result = UIImage(cgImage: bitmap)
      if retainPreview { cache.setObject(result, forKey: key as NSString, cost: bitmap.bytesPerRow * bitmap.height) }
      return result
    }
    let preview = size <= 880 && path.hasSuffix(".jpg") && !path.hasSuffix("-small.jpg")
      ? String(path.dropLast(4)) + "-small.jpg" : path
    guard let url = file(preview), let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let bitmap = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: size,
          kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    else { return UIImage(systemName: "leaf") ?? UIImage() }
    let image = UIImage(cgImage: bitmap)
    if retainPreview { cache.setObject(image, forKey: key as NSString, cost: bitmap.bytesPerRow * bitmap.height) }
    return image
  }
}
struct Shot: View {
  let path: String
  var size: Int
  var fill: Bool
  var macro: Bool
  @State private var decoded: UIImage?
  @State private var decodedKey = ""
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var key: String { path + "@" + String(size) }
  init(_ path: String, size: Int = 1920, fill: Bool = true, macro: Bool = false) {
    self.path = path
    self.size = size
    self.fill = fill
    self.macro = macro
  }
  var body: some View {
    GeometryReader { proxy in
      let hit = decodedKey == key ? decoded : Resources.cached(path, size)
      let preview = size > 880 ? (Resources.cached(path, 1440) ?? Resources.cached(path, 880)) : nil
      ZStack {
        if let source = hit ?? preview {
          Image(uiImage: source).resizable()
            .aspectRatio(contentMode: fill ? .fill : .fit)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .overlay {
              if macro && size > 880 {
                MagnifiedDetail(path: path, size: proxy.size, zoom: 2.35,
                  shift: CGSize(width: 0, height: proxy.size.height * 0.16 * 1.35))
              }
            }
            .scaleEffect(macro ? 2.35 : 1, anchor: UnitPoint(x: 0.5, y: 0.34))
            .transition(.opacity)
        } else if fill {
          Tone.ink.opacity(0.045)
        }
      }.frame(width: proxy.size.width, height: proxy.size.height).clipped()
        .task(id: key) {
          let cached = Resources.cached(path, size)
          let result: UIImage?
          if let cached { result = cached } else { result = await Resources.load(path, size) }
          guard !Task.isCancelled else { return }
          withAnimation(reduce || cached != nil || preview != nil ? nil : .easeOut(duration: 0.16))
          {
            decoded = result
            decodedKey = key
          }
        }
    }
  }
}
// Only the views that interpolate between cards observe per-frame motion.
// Only the home labels need to observe crossings during a pan.
@MainActor final class CoverSelection: ObservableObject {
  @Published var leaves = false
  @Published var phase = 0.0
  @Published var index: Int
  init(_ index: Int) { self.index = index }
}

@MainActor final class CoverTracking: ObservableObject {
  @Published var sample: CoverSample?
}

@MainActor final class TiltReadout: ObservableObject {
  @Published var point = CGPoint.zero
  @Published var unavailable = false
}

@MainActor @Observable private final class MotionPreferences {
  var enabled = UserDefaults.standard.object(forKey: "tatata.parallax") as? Bool ?? true
  var strength = TiltStrength(
    rawValue: UserDefaults.standard.string(forKey: "tatata.tiltStrength") ?? ""
  ) ?? .standard
}

@MainActor @Observable private final class ExhibitionTiming {
  var presenting = false
  var delay = 0
  var options = ExhibitionOptions.load(.standard)
  var dwell = 0.0
  var lastDelay = 30
}

// Opening the panel must not publish a change to the whole catalogue.
// Only the menu and its button need to redraw when visibility changes.
@MainActor @Observable private final class MenuVisibility {
  var open = false
  var immersive = false
  var seal = UserDefaults.standard.object(forKey: "tatata.showSeal") as? Bool ?? true
  var awake = UserDefaults.standard.bool(forKey: "tatata.awake")
}

// A colour change only invalidates views reading that value. In particular
// a tap on the gradient switch does not republish the entire catalogue.
@MainActor @Observable private final class MenuColours {
  var enabled = UserDefaults.standard.bool(forKey: "tatata.leafGradient")
  var darkThreshold = -1.0
  var gradientInk = UserDefaults.standard.bool(forKey: "tatata.leafGradient")
  var cards = UserDefaults.standard.bool(forKey: "tatata.gradientCards")
  var detail = UserDefaults.standard.bool(forKey: "tatata.gradientDetail")
  var levels = GradientLevels(defaults: .standard)
}

struct MenuCopy {
  let lang: String
  let ui: [String: Translation]
  func wording(_ zh: String, _ en: String, _ it: String) -> String {
    lang == "zh" ? zh : (lang == "it" ? it : en)
  }
  func text(_ l: Translation) -> String { l[lang] ?? l["en"] ?? "" }
  func t(_ k: String) -> String { text(ui[k] ?? [:]) }
  var dwellTitle: String {
    lang == "zh" ? "每张作品停留" : (lang == "it" ? "Durata per opera" : "Time per piece")
  }
  func durationLabel(_ value: Double) -> String {
    let locale = Locale(identifier: lang)
    return value.formatted(.number.locale(locale).precision(.fractionLength(0...1)))
      + (lang == "zh" ? " 秒" : " s")
  }
}

// A setting can animate after the menu's own display link has stopped.
// Keep the clock attached to the visible surface rather than to the app.
enum MenuAction: String {
  case exhibition, codes, gradient, detail, cards, linked, seal, parallax, awake, fullscreen, selection
  var duration: Double {
    switch self {
    case .gradient, .cards, .fullscreen: return 0.46
    case .parallax, .exhibition: return 0.40
    default: return 0.34
    }
  }
}

// Observed only by the affected disclosure, never by the full Studio.
@MainActor @Observable final class MenuTravel {
  private(set) var fraction: CGFloat?
  private var origin = 0.0
  private var target = 0.0
  private var start = 0.0
  private var firstFrame = true
  private var duration = 0.36
  private var lead = 0.0
  func begin(_ enabled: Bool, at time: Double, lead: Double = 0) {
    origin = fraction ?? (enabled ? 0 : 1)
    target = enabled ? 1 : 0
    start = time
    firstFrame = true
    // A reversal across only part of the track should not take a full stroke.
    duration = 0.16 + 0.20 * sqrt(abs(target - origin))
    // Commit at most one 120 Hz step with the switch. Keep partial
    // reversals at their current position until the next sample.
    self.lead = fraction == nil ? lead : 0
    position(at: self.lead / duration)
  }
  private func position(at t: Double) {
    let u = t + 0.4 * t * (1 - t)
    fraction = origin + (target - origin) * u * u * (3 - 2 * u)
  }
  func advance(to time: Double, frame: Double) -> Bool {
    if firstFrame {
      // Do not turn time spent waiting for layout into a jump on the first frame.
      start = max(start, time - min(1.0 / 60, max(1.0 / 120, frame)))
      firstFrame = false
    }
    let t = max(0, (time - start + lead) / duration)
    guard t < 1 else { finish(); return true }
    position(at: t)
    return false
  }
  func finish() { fraction = nil }
}

@MainActor protocol MenuMotionClock: AnyObject {
  func beginSwitch(_ action: MenuAction, enabled: Bool)
}

// Installed-device test only. Track when each visible main row crosses
// half opacity without retaining the hosted controls or starting another clock.
@MainActor final class MenuRevealProbe {
  private final class Row {
    weak var view: UIView?
    var half: Double?
  }
  private let stages: [PanelStage] = [
    .title, .fullscreen, .exhibition, .gradient, .appearance, .parallax, .awake, .footer
  ]
  private var rows: [PanelStage: Row] = [:]
  func register(_ stage: PanelStage, view: UIView) {
    guard stages.contains(stage) else { return }
    if rows[stage] == nil { rows[stage] = Row() }
    rows[stage]?.view = view
  }
  func reset() { for row in rows.values { row.half = nil } }
  func sample(elapsed: Double) {
    for row in rows.values where row.half == nil {
      if let layer = row.view?.layer.presentation(), layer.opacity >= 0.5 {
        row.half = elapsed
      }
    }
  }
  func report() {
    print("TatataCascade", stages.map { String(Int((rows[$0]?.half ?? -1).rounded())) }
      .joined(separator: " "))
  }
}

// Navigation state should invalidate the page containers, not every
// published control in the gallery and settings panel.
@MainActor @Observable private final class NavigationState {
  // SwiftUI can read the previous page synchronously at the start of
  // a transition. A single assignment keeps its visit number consistent.
  var page: (screen: Studio.Screen, visit: UInt64) = (.home, 0)
  var returningFrom: Studio.Screen?
  var flying = false
}

@MainActor final class Studio: ObservableObject {
  let tiltReadout = TiltReadout()
  enum Screen { case home, grid, detail, story }
  let story = StoryClock()
  func openStory() {
    guard active, screen == .home, !settings, returningFrom == nil, !showingBrand,
          !flying else { return }
    beginInteraction()
    story.open(in: bridge.flow?.window)
    withAnimation(story.usesFade ? .easeInOut(duration: 0.20) : nil) { screen = .story }
    resetIdle()
  }
  func closeStory(resumeShow: Bool = false) {
    guard screen == .story, !story.closing else { return }
    story.close { [weak self] in
      guard let self, self.screen == .story else { return }
      withAnimation(self.story.usesFade ? .easeInOut(duration: 0.20) : nil) {
        self.screen = .home
      }
      self.resetIdle()
      if resumeShow && self.canExhibit { self.schedule(after: 1.5, restart: true) }
    }
  }
  let catalog: Catalog
  // Interactive variants are consumed by the two active background layers
  // and a single card. Publish the entire palette only for a manual shuffle.
  private(set) var layouts: LeafLayouts
  func shuffleGradients() {
    objectWillChange.send()
    layouts.shuffle()
  }
  var plants: [Plant] { catalog.plants }
  var plant: Plant { plants[index] }
  let selection: CoverSelection
  var index: Int {
    get { selection.index }
    set {
      // During immersive playback the deck and captions have their own observers.
      // Refresh all home controls on exit, or whenever the colour field needs it.
      let local = automatic && focusedShow && !leafGradient && bridge.flow != nil
      if tracking.sample == nil && !local { objectWillChange.send() }
      selection.index = newValue
      if !focusedShow { progressSelection.index = newValue }
      if local { bridge.flow?.sync(newValue) }
      if automatic && focusedShow { shiftCaptions(to: newValue) }
      syncContrast()
      if tracking.sample == nil { rememberPlant() }
    }
  }
  private func rememberPlant() { guard !measuringMenu else { return }; UserDefaults.standard.set(plant.id, forKey: "tatata.plant") }
  let tracking = CoverTracking()
  private var visited = Set<Int>()
  func followCover(_ position: Double) {
    guard screen == .home else { return }
    let next = CoverSample(position, count: plants.count)
    guard tracking.sample != next else { return }
    if tracking.sample == nil { visited = [index] }
    tracking.sample = next
    // Prepare each incoming gradient once. Reversing direction during this
    // gesture retraces the same colours, including during spring overshoot.
    if leafGradient {
      for i in [next.left, next.right] where next.weight(i) > 0.035 {
        if visited.insert(i).inserted {
          layouts.change(i)
          bridge.flow?.refreshVariant(i)
        }
      }
    }
    if index != next.nearest { index = next.nearest }
  }
  private func interruptTracking() {
    guard tracking.sample != nil else { return }
    bridge.flow?.interruptPan(at: index)
    finishTracking()
  }
  func finishTracking() {
    guard tracking.sample != nil else { return }
    objectWillChange.send()
    tracking.sample = nil
    visited.removeAll(keepingCapacity: true)
    rememberPlant()
    resetIdle()
  }
  @Published var lang: String {
    didSet { if !measuringMenu { UserDefaults.standard.set(lang, forKey: "tatata.language") } }
  }
  @Published var letterPhase = 0.0
  @Published private var pendingLanguage: String?
  var selectedLanguage: String { pendingLanguage ?? lang }
  // The home carousel stays mounted under the detail for the return flight.
  // Never run its glyph renderers while a different page is changing language.
  var homeLetterPhase: Double {
    // At rest none of the home labels need to observe navigation.
    guard letterPhase != 0 else { return 0 }
    return screen == .home ? letterPhase : 0
  }
  private var languageGeneration = 0

  func translate(to language: String, reduce: Bool) {
    // The full-screen guide already has the show paused. Resetting idle
    // would dismiss it and discard the visitor's exact position.
    if runningOfficial == nil { resetIdle() }
    guard language != selectedLanguage else { return }
    if language == lang {
      languageGeneration &+= 1
      pendingLanguage = nil
      withAnimation(.easeOut(duration: 0.14)) { letterPhase = 0 }
      return
    }
    let alreadyLeaving = pendingLanguage != nil
    pendingLanguage = language
    // A second tap can retarget the running exit without replaying it.
    guard !alreadyLeaving else { return }
    languageGeneration &+= 1
    let generation = languageGeneration
    let detail = screen == .detail || screen == .story
    let exit = LanguageMotion.exit(reduce)
    withAnimation(exit, completionCriteria: .logicallyComplete) {
      letterPhase = -1
    } completion: { [weak self] in
      guard let self, self.languageGeneration == generation, let next = self.pendingLanguage else {
        return
      }
      // Commit the new copy before revealing it. Publishing the resize and
      // the reveal back-to-back in this completion can leave SwiftUI drawing
      // the old, fully transparent glyphs even after letterPhase reaches zero.
      withAnimation(reduce || detail ? nil : Tone.resize) {
        if self.screen == .story { self.story.discardCapture() }
        self.lang = next
        self.pendingLanguage = nil
      }
      Task { @MainActor [weak self] in
        guard let self, self.languageGeneration == generation else { return }
        let reveal = LanguageMotion.enter(reduce)
        withAnimation(reveal) {
          self.letterPhase = 0
        }
      }
    }
  }
  // A return keeps the outgoing detail alive until its fade completes. Even
  // reopening the same plant must create a new scroll view and photo target.
  var detailVisit: UInt64 { navigation.page.visit }
  let bridge = PhotoBridge()
  private let navigation = NavigationState()
  var flying: Bool {
    get { navigation.flying || bridge.launchingPhoto }
    set { navigation.flying = newValue }
  }
  var screen: Screen {
    get { navigation.page.screen }
    set {
      guard newValue != screen else { return }
      navigation.page = (newValue, newValue == .detail ? detailVisit &+ 1 : detailVisit)
    }
  }
  private(set) var returningFrom: Screen? {
    get { navigation.returningFrom }
    set { navigation.returningFrom = newValue }
  }
  var closingDetail: Bool { returningFrom == .detail }
  // Keep the home fade curve until the next navigation. The cleanup timer
  // can fire a frame before SwiftUI delivers its final progress sample.
  private(set) var articleReturn = false
  var closingArticle: Bool { closingDetail && articleReturn }
  var closingGrid: Bool { returningFrom == .grid }
  @Published var comparison = Comparison()
  @Published var comparisonLibrary: SavedComparisons {
    didSet {
      comparisonLibrary.save(to: .standard)
      validateExhibition()
    }
  }
  var compareTitle: String {
    text(["zh": "对比", "en": "Compare", "it": "Confronta"])
  }
  var colours: [ThreadColor] {
    var seen = Set<Int>()
    return plants.flatMap { $0.palette }.filter { seen.insert($0.rgb).inserted }
  }
  private let menuVisibility = MenuVisibility()
  var settings: Bool { menuVisibility.open }
  @Published var saved = Set(UserDefaults.standard.stringArray(forKey: "tatata.saved") ?? []) {
    didSet {
      UserDefaults.standard.set(saved.sorted(), forKey: "tatata.saved")
      if exhibitFrom == .favorites { resetIdle() }
    }
  }
  func toggleSaved(_ plant: Plant) {
    if saved.contains(plant.id) { saved.remove(plant.id) } else { saved.insert(plant.id) }
  }
  @Published var browsingShows = false
  @Published var browsingTickets = false
  private(set) var replayTickets: TicketOrder?
  @Published var ticketBook = TicketBook(.standard)
  private var playPlanAfterDismissal = false
  // Replays get a separate suite and never write the visitor's archive.
  private var replayShowDefaults: UserDefaults?
  var showDefaults: UserDefaults { replayShowDefaults ?? .standard }
  var showCovers: [PlantArrangement] {
    PlantArrangement.saved(showDefaults.data(forKey: "tatata.arrangements") ?? Data(), plants: plants)
  }
  var currentPlan: ExhibitionPlan? {
    guard playable, interval > 0 else { return nil }
    let cover = showDefaults.string(forKey: PlantArrangement.coverKey) ?? ""
    return ExhibitionPlan(ids: exhibitionOrder.map { plants[$0].id }, theme: exhibitFrom.theme,
                          options: exhibitOptions, delay: interval, dwell: dwell, cover: cover)
  }
  func applyPlan(_ plan: ExhibitionPlan, play: Bool) {
    guard settings, browsingShows, let source = plan.source(in: plants) else { return }
    let cover = plan.coverID(in: showCovers)
    if measuringMenu {
      guard let replayShowDefaults else { return }
      timing.options = plan.options
      timing.delay = plan.delay
      timing.dwell = plan.dwell
      replayShowDefaults.set(cover, forKey: PlantArrangement.coverKey)
    } else {
      exhibitOptions = plan.options
      interval = plan.delay
      dwell = plan.dwell
      showDefaults.set(cover, forKey: PlantArrangement.coverKey)
    }
    // Restoring a snapshot must not rewrite the separate playlist editor.
    exhibitFrom = source
    playPlanAfterDismissal = play
    browsingShows = false
  }
  func showsDismissed(reduce: Bool) {
    defer { playPlanAfterDismissal = false }
    guard playPlanAfterDismissal, active, screen == .home else { return }
    playNow(reduce: reduce)
  }
  @Published var editingShow = false
  @Published var browsingOfficial = false
  @Published private(set) var idleOfficial = OfficialRun.idle(.standard)
  @Published private(set) var officialDraft = OfficialRun.draft(.standard)
  func editSeries(_ run: OfficialRun) {
    guard run.isSeries, run != officialDraft else { return }
    officialDraft = run
    if !measuringMenu { run.saveDraft(.standard) }
  }
  @Published private(set) var runningOfficial: OfficialRun?
  private var pendingOfficial: OfficialRun?
  private var displayedProgramme: OfficialShow?
  private(set) var officialSlot: Int?
  func setIdleOfficial(_ show: OfficialRun?) {
    guard show != idleOfficial else { return }
    idleOfficial = show
    if !measuringMenu { OfficialRun.setIdle(show, .standard) }
    if !settings { resetIdle() }
  }
  func playOfficial(_ show: OfficialRun) {
    guard settings, interval > 0 else { return }
    if browsingOfficial {
      pendingOfficial = show
      browsingOfficial = false
    } else {
      startOfficial(show)
    }
  }
  func officialDismissed() {
    defer { pendingOfficial = nil }
    if let show = pendingOfficial, active, screen == .home, settings { startOfficial(show) }
  }
  private func startOfficial(_ show: OfficialRun) {
    menu(false)
    // An explicit choice also works with an empty favourites list. Keep
    // the same cancellable delay as the regular play button.
    timer?.cancel()
    timer = Task { @MainActor [weak self] in
      do { try await Task.sleep(for: .seconds(UIAccessibility.isReduceMotionEnabled ? 0.14 : PanelStage.closing + 0.05)) }
      catch { return }
      guard let self, self.active, !self.settings, self.screen == .home,
            !self.visitorTouching, self.interval > 0, !self.showingBrand else { return }
      self.timer = nil
      self.beginOfficial(show)
    }
  }
  private func beginOfficial(_ show: OfficialRun) {
    displayedProgramme = nil
    officialSlot = nil
    withAnimation(.easeInOut(duration: UIAccessibility.isReduceMotionEnabled ? 0.14 : 0.48)) {
      runningOfficial = show
    }
  }
  func arrivedAtScene(_ slot: Int, show: OfficialShow) {
    guard runningOfficial?.shows.contains(show) == true, show.scenes.indices.contains(slot) else { return }
    displayedProgramme = show
    officialSlot = slot
  }
  func leaveOfficial() {
    guard let show = displayedProgramme ?? runningOfficial?.first else { return }
    let sku = officialSlot.flatMap { show.scenes[$0].sku }
    let destination = plants.firstIndex { $0.sku == sku }
    resetIdle()
    if let destination, destination != index { choose(destination) }
    bridge.flow?.resumeAfterExhibition()
  }
  @Published var browsingThemes = false
  // Wait for the sheet to finish dismissing before the settings panel
  // closes. A swipe to dismiss the sheet never starts a show.
  private var playThemeAfterDismissal: StitchTheme?
  func useTheme(_ theme: StitchTheme, play: Bool) {
    guard browsingThemes, !theme.sequence(skus: plants.map(\.sku)).isEmpty else { return }
    exhibitFrom = .themed(theme)
    playThemeAfterDismissal = play ? theme : nil
    browsingThemes = false
  }
  func themesDismissed(reduce: Bool) {
    defer { playThemeAfterDismissal = nil }
    guard let theme = playThemeAfterDismissal, exhibitFrom == .themed(theme),
          active, screen == .home else { return }
    playNow(reduce: reduce)
  }
  var showDraft: ExhibitionList {
    let ids = plants.map(\.id)
    let selected: [String]
    if case .custom(let active) = exhibitFrom { selected = active }
    else { selected = UserDefaults.standard.stringArray(forKey: ExhibitionList.key) ?? [] }
    return ExhibitionList(selected, available: ids)
  }
  func applyShow(_ list: ExhibitionList) {
    let clean = ExhibitionList(list.ids, available: plants.map(\.id))
    guard !clean.ids.isEmpty else { return }
    UserDefaults.standard.set(clean.ids, forKey: ExhibitionList.key)
    exhibitFrom = .custom(clean.ids)
    editingShow = false
  }
  @Published var exhibitFrom = ExhibitionSource.load(.standard) {
    didSet {
      if !measuringMenu { exhibitFrom.save(.standard) }
      resetIdle()
    }
  }
  var exhibitOptions: ExhibitionOptions {
    get { timing.options }
    set {
      guard timing.options != newValue else { return }
      changing(.selection, timing.options.shuffled, newValue.shuffled)
      changing(.codes, timing.options.focus, newValue.focus)
      timing.options = newValue
      newValue.save(.standard)
      if !settings { resetIdle() }
    }
  }
  @Published var editingLabels = false
  func applyLabels(_ label: ExhibitionLabel, alternate: Bool) {
    guard editingLabels else { return }
    var options = exhibitOptions
    options.label = label
    options.alternate = alternate
    if measuringMenu { timing.options = options }
    else { exhibitOptions = options }
    editingLabels = false
  }
  @Published var previewingStudio = false
  @Published var previewingLight = false
  // The curator's first work stays on the opening even in shuffled shows.
  var preludePlant: Plant { plants[exhibitionOrder.first ?? index] }
  @Published private(set) var opening: ExhibitionOpening?
  var welcoming: Bool { opening != nil || runningOfficial != nil }
  private(set) var presenting: Bool {
    get { timing.presenting }
    set { timing.presenting = newValue }
  }
  let progressSelection: CoverSelection
  let showSeries = CoverSelection(0)
  let showTitle = CoverSelection(0)
  let showMessage = CoverSelection(0)
  private var firstCaption = false
  private var captionTask: Task<Void, Never>?
  private func shiftCaptions(to card: Int, faceOnly: Bool = false) {
    captionTask?.cancel()
    let lines = faceOnly ? [showMessage] : [showSeries, showTitle, showMessage]
    let face = leaves
    let reduced = UIAccessibility.isReduceMotionEnabled
    let entering = firstCaption
    firstCaption = false
    captionTask = Task { @MainActor [weak self] in
      do {
        // Change just the note near the card's edge-on pose. A new card or
        // an exit cancels this same task before it can restore a stale note.
        if faceOnly && !reduced {
          try await Task.sleep(for: .seconds(CardTurn.duration / 2 - 0.165))
        } else if entering && !reduced { try await Task.sleep(for: .milliseconds(50)) }
        guard !Task.isCancelled, self?.focusedShow == true, self?.index == card else { return }
        withAnimation(.easeInOut(duration: reduced ? 0.10 : 0.16)) {
          for line in lines { line.phase = -1 }
        }
        try await Task.sleep(for: .milliseconds(reduced ? 105 : 165))
        for (row,line) in lines.enumerated() {
          if row > 0 && !reduced { try await Task.sleep(for: .milliseconds(50)) }
          guard !Task.isCancelled, let self, self.focusedShow, self.index == card else { return }
          var quiet = Transaction(animation: nil)
          quiet.disablesAnimations = true
          withTransaction(quiet) {
            if line === self.showMessage { line.leaves = face }
            if line.index != card { line.index = card }
            line.phase = 1
          }
          // Allow the invisible pose to commit before animating it back.
          try await Task.sleep(for: .milliseconds(18))
          guard self.focusedShow, self.index == card else { return }
          withAnimation(reduced ? .linear(duration: 0.14) :
              .timingCurve(0.19,0.72,0.26,1,duration: 0.53)) { line.phase = 0 }
        }
      } catch { return }
    }
  }
  var focusedShow: Bool { presenting && exhibitOptions.focus }
  // Keep the visitor's fullscreen choice independent of the temporary
  // exhibition. The opening and the deck share one continuous request.
  var exhibitionHidesBars: Bool {
    screen == .home && (runningOfficial != nil || (exhibitOptions.focus && (welcoming || presenting)))
  }
  var hidesSystemBars: Bool { immersive || exhibitionHidesBars }
  private var queue = ExhibitionQueue()
  private var secondFace = false
  var exhibitionOrder: [Int] {
    exhibitFrom.indices(ids: plants.map(\.id), saved: saved, library: comparisonLibrary,
                        collections: plants.map(\.collection), skus: plants.map(\.sku))
  }
  private func validateExhibition() {
    // Deleting an active group must not start exhibiting unrelated works.
    if exhibitFrom != .favorites && exhibitFrom != .all && exhibitionOrder.isEmpty {
      if idleOfficial == nil { interval = 0 }
      exhibitFrom = .all
    }
  }
  private let timing = ExhibitionTiming()
  var interval: Int {
    get { timing.delay }
    set {
      guard timing.delay != newValue else { return }
      if timing.delay > 0 && newValue > 0 {
        changing(.selection, false, true)
      } else {
        changing(.exhibition, timing.delay > 0, newValue > 0)
      }
      timing.delay = newValue
      if newValue > 0 && !measuringMenu { timing.lastDelay = newValue }
      if !measuringMenu {
        UserDefaults.standard.set(interval, forKey: "tatata.interval")
        if interval > 0 { UserDefaults.standard.set(interval, forKey: "tatata.lastDelay") }
      }
      if !settings { resetIdle() }
    }
  }
  var lastDelay: Int { timing.lastDelay }
  var selectedDelay: Int { interval > 0 ? interval : lastDelay }
  var dwell: Double {
    get { timing.dwell }
    set {
      guard newValue != timing.dwell else { return }
      timing.dwell = newValue
      UserDefaults.standard.set(newValue, forKey: "tatata.dwell")
    }
  }
  // The menu can lay out its destination language while home glyphs
  // are still leaving. Committing the home translation will not change it.
  var menuCopy: MenuCopy { MenuCopy(lang: selectedLanguage, ui: catalog.ui) }
  private let menuColours = MenuColours()
  var leafGradient: Bool {
    get { menuColours.enabled }
    set {
      guard menuColours.enabled != newValue else { return }
      changing(.gradient, menuColours.enabled, newValue)
      menuColours.enabled = newValue
      if travel[.gradient]?.fraction == nil { syncGradientInk() }
      if !measuringMenu { UserDefaults.standard.set(newValue, forKey: "tatata.leafGradient") }
    }
  }
  // The field and the cards start fading on the tap. Switch foreground
  // contrast only as the running disclosure crosses its midpoint. This
  // also tracks a reversal without a delayed task from the previous tap.
  func syncGradientInk() {
    let enabled = travel[.gradient]?.fraction.map { $0 >= 0.5 } ?? leafGradient
    if menuColours.gradientInk != enabled { menuColours.gradientInk = enabled }
  }
  var levels: GradientLevels {
    get { menuColours.levels }
    set {
      changing(.linked, menuColours.levels.linked, newValue.linked)
      menuColours.levels = newValue
      if !measuringMenu { newValue.save(to: .standard) }
    }
  }
  var paperOpacity: Double { levels.background / 100 }
  private func syncContrast() {
    let threshold: Double
    switch plant.sku {
    case "ANA15": threshold = 0.42
    case "ANA09", "ANA17", "BEC10", "BEA11", "BEB05", "BEB12": threshold = 0.31
    default: threshold = -1
    }
    if menuColours.darkThreshold != threshold { menuColours.darkThreshold = threshold }
  }
  var darkField: Bool {
    menuColours.gradientInk && paperOpacity <= menuColours.darkThreshold
  }
  var homeInk: Color { darkField ? Tone.paper : Tone.ink }
  // An invisible, pre-laid-out article needs no live colour updates.
  var showsDetailGradient: Bool { (screen == .detail || closingDetail) && gradientDetail && leafGradient }
  // On paper, opening an already prepared article cannot change its ink.
  // Read page state only if contrast could actually switch.
  var lightDetailInk: Bool { showsDetailGradient && darkField }
  var detailInk: Color { lightDetailInk ? Tone.paper : Tone.ink }
  var gradientCards: Bool {
    get { menuColours.cards }
    set {
      guard menuColours.cards != newValue else { return }
      changing(.cards, menuColours.cards, newValue)
      menuColours.cards = newValue
      if !measuringMenu { UserDefaults.standard.set(newValue, forKey: "tatata.gradientCards") }
    }
  }
  var usesCardField: Bool { leafGradient && gradientCards }
  var cardPaperOpacity: CGFloat { CGFloat(levels.card / 100) }
  var gradientDetail: Bool {
    get { menuColours.detail }
    set {
      guard menuColours.detail != newValue else { return }
      changing(.detail, menuColours.detail, newValue)
      menuColours.detail = newValue
      if !measuringMenu { UserDefaults.standard.set(newValue, forKey: "tatata.gradientDetail") }
    }
  }
  // The deck reads strength on its next sample. Neither setting
  // needs to invalidate the whole library or rebuild the album.
  private let motionPreferences = MotionPreferences()
  var tiltStrength: TiltStrength {
    get { motionPreferences.strength }
    set {
      guard newValue != motionPreferences.strength else { return }
      motionPreferences.strength = newValue
      if !measuringMenu { UserDefaults.standard.set(newValue.rawValue, forKey: "tatata.tiltStrength") }
    }
  }
  var parallax: Bool {
    get { motionPreferences.enabled }
    set {
      guard newValue != motionPreferences.enabled else { return }
      changing(.parallax, motionPreferences.enabled, newValue)
      motionPreferences.enabled = newValue
      bridge.flow?.syncDepth()
      if !measuringMenu { UserDefaults.standard.set(newValue, forKey: "tatata.parallax") }
    }
  }
  var showSeal: Bool {
    get { menuVisibility.seal }
    set {
      guard menuVisibility.seal != newValue else { return }
      changing(.seal, menuVisibility.seal, newValue)
      menuVisibility.seal = newValue
      bridge.flow?.syncSeal()
      if !measuringMenu { UserDefaults.standard.set(newValue, forKey: "tatata.showSeal") }
    }
  }
  var stayAwake: Bool {
    get { menuVisibility.awake }
    set {
      guard menuVisibility.awake != newValue else { return }
      changing(.awake, menuVisibility.awake, newValue)
      menuVisibility.awake = newValue
      applyAwake()
      if !measuringMenu { UserDefaults.standard.set(newValue, forKey: "tatata.awake") }
    }
  }
  @Published var showingBrand = true
  private(set) var turnFromHome = true
  @Published private var preferredLeaves = UserDefaults.standard.bool(forKey: "tatata.leaves")
  private var playbackFace: Bool?
  var leaves: Bool {
    get { playbackFace ?? preferredLeaves }
    set {
      if leaves != newValue { bridge.flow?.cancelPendingOpen() }
      turnFromHome = screen == .home
      preferredLeaves = newValue
      UserDefaults.standard.set(newValue, forKey: "tatata.leaves")
      resetIdle()
    }
  }
  var potTitle: String { lang == "zh" ? "盆栽" : (lang == "it" ? "Vaso" : "Potted") }
  var leafTitle: String { lang == "zh" ? "叶片" : (lang == "it" ? "Foglie" : "Leaves") }
  // Console-only, repeatable animation measurements on the installed
  // app. Exercise the same observable properties as the actual controls.
  // Never save test settings, even if the process is killed mid-sequence.
  private var measuringMenu = false
  var replayingTour: Bool {
    let env = ProcessInfo.processInfo.environment
    return env["TATATA_RETURN_REPLAY"] == "1" && env["TATATA_TOUR_REPLAY"] == "1"
  }
  var replayingAtlas: Bool {
    let env = ProcessInfo.processInfo.environment
    return env["TATATA_RETURN_REPLAY"] == "1" && env["TATATA_ATLAS_REPLAY"] == "1"
  }
  var replayingFolio: Bool {
    let env = ProcessInfo.processInfo.environment
    return env["TATATA_RETURN_REPLAY"] == "1" && env["TATATA_FOLIO_REPLAY"] == "1"
  }
  var replayingPrint: Bool {
    let env = ProcessInfo.processInfo.environment
    return env["TATATA_RETURN_REPLAY"] == "1" && env["TATATA_PRINT_REPLAY"] == "1"
  }
  var replayingAlbum: Bool {
    let env = ProcessInfo.processInfo.environment
    return env["TATATA_RETURN_REPLAY"] == "1" && env["TATATA_ALBUM_REPLAY"] == "1"
  }
  var replayingShow: Bool { PageSample.exhibit && measuringMenu }
  // Opt-in replay, using the existing installation and no persisted settings.
  func measureReturns() async {
    let log = PageSample.shared
    let previousIdle = idleOfficial
    idleOfficial = nil
    defer { idleOfficial = previousIdle; log.stop() }
    do {
      try await Task.sleep(for:.seconds(2))
      guard active, screen == .home, !settings, interval == 0 || !presenting else { return }
      #if !targetEnvironment(macCatalyst)
      if ProcessInfo.processInfo.environment["TATATA_FLICK"] == "1" {
        measuringMenu = true
        defer { measuringMenu = false }
        print("Flick replay begin"); fflush(stdout)
        try await bridge.flow?.measureFlicks()
        print("Flick replay end"); fflush(stdout)
        return
      }
      #endif
      if ProcessInfo.processInfo.environment["TATATA_PHOTO_REPLAY"] == "1",
         let root = bridge.flow?.window?.rootViewController {
        measuringMenu = true
        defer { measuringMenu = false }
        try await PhotoReplay.run(self, root: root)
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_PLAN_REPLAY"] == "1" {
        try await replayExhibitions()
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_OFFICIAL_REPLAY"] == "1" {
        try await replayOfficial()
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_STUDIO_REPLAY"] == "1" {
        try await replayStudioOpening()
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_THEME_REPLAY"] == "1" {
        try await replayThemes()
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_SHOW_TAP_REPLAY"] == "1" {
        try await replayExhibitionExit()
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_MATERIAL_REPLAY"] == "1",
         let plant = plants.first(where: { $0.sku == "CAB01" }),
         let root = bridge.flow?.window?.rootViewController, root.presentedViewController == nil {
        let language = lang
        measuringMenu = true
        defer { lang = language; measuringMenu = false }
        let book = MaterialBook(plant: plant, page: .colours).environmentObject(self)
        let host = UIHostingController(rootView: book)
        host.modalPresentationStyle = .overFullScreen
        root.present(host, animated: true)
        for _ in 0..<350 {
          try await Task.sleep(for: .milliseconds(100))
          if root.presentedViewController == nil {
            print("MaterialReplay complete"); fflush(stdout)
            return
          }
        }
        host.dismiss(animated: false)
        return
      }
      if replayingAtlas, plants.count == 17, let root = bridge.flow?.window?.rootViewController,
         root.presentedViewController == nil {
        let language = lang
        measuringMenu = true
        defer { lang = language; measuringMenu = false }
        let atlas = StitchAtlas(sku: "CAB01", theme: .spots).environmentObject(self)
        let host = UIHostingController(rootView: atlas)
        host.modalPresentationStyle = .overFullScreen
        root.present(host, animated: true)
        for _ in 0..<420 {
          try await Task.sleep(for: .milliseconds(100))
          if root.presentedViewController == nil {
            print("AtlasReplay complete"); fflush(stdout)
            return
          }
        }
        host.dismiss(animated: false)
        return
      }
      if replayingFolio, plants.count == 17, let root = bridge.flow?.window?.rootViewController,
         root.presentedViewController == nil {
        let language = lang
        measuringMenu = true
        defer { lang = language; measuringMenu = false }
        var first = PlantArrangement(plants[0])
        first.choose("ANA17", photo: 2, at: 1)
        first.choose("BEB08", photo: 2, at: 2)
        first.rotate(2, byDegreesFromDefault: -16)
        var second = PlantArrangement(plants[8])
        second.black = true
        let gallery = ArrangementGallery(saved: [first, second, PlantArrangement(plants[13])],
          titles: [second.id: "Bosco"], cover: "", sets: .constant(ArrangementSets()), load: { _ in })
        let host = UIHostingController(rootView: gallery.environmentObject(self))
        root.present(host, animated: true)
        for _ in 0..<650 {
          try await Task.sleep(for: .milliseconds(100))
          if root.presentedViewController == nil {
            print("FolioReplay complete"); fflush(stdout)
            return
          }
        }
        host.dismiss(animated: false)
        return
      }
      if replayingPrint, let plant = plants.first(where: { $0.sku == "CAB01" }),
         let root = bridge.flow?.window?.rootViewController, root.presentedViewController == nil {
        let language = lang
        measuringMenu = true
        defer { lang = language; measuringMenu = false }
        var design = PlantArrangement(plant)
        design.choose("ANA17", photo: 2, at: 1)
        design.choose("BEB08", photo: 2, at: 2)
        design.rotate(2, byDegreesFromDefault: -16)
        design.moveLayer(0, forward: true)
        let page = ArrangementShare(design: design, title: "", saved: false).environmentObject(self)
        let host = UIHostingController(rootView: page)
        root.present(host, animated: true)
        for _ in 0..<540 {
          try await Task.sleep(for: .milliseconds(100))
          if root.presentedViewController == nil {
            print("EditionReplay complete"); fflush(stdout)
            return
          }
        }
        host.dismiss(animated: false)
        return
      }
      if replayingAlbum, let plant = plants.first(where: { $0.sku == "CAB01" }),
         let root = bridge.flow?.window?.rootViewController, root.presentedViewController == nil {
        let language = lang
        measuringMenu = true
        defer { lang = language; measuringMenu = false }
        let host = UIHostingController(rootView: ArrangementEditor(plant: plant).environmentObject(self))
        host.modalPresentationStyle = .overFullScreen
        root.present(host, animated: true)
        for _ in 0..<320 {
          try await Task.sleep(for: .milliseconds(100))
          if root.presentedViewController == nil {
            print("AlbumReplay complete"); fflush(stdout)
            return
          }
        }
        host.dismiss(animated: false)
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_GIFT_REPLAY"] == "1",
         let plant = plants.first, let root = bridge.flow?.window?.rootViewController,
         root.presentedViewController == nil {
        measuringMenu = true
        defer { measuringMenu = false }
        var card = FlowerDraft(plant: plant, language: "zh")
        card.recipient = "Ada"
        card.sender = "Lia"
        card.keepsake = GiftDay(Date(timeIntervalSince1970: 1709208000))
        card.note = "Buon viaggio,\ncon affetto."
        card.decorated = true
        let files = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: files) }
        let archive = GiftArchive(directory: files)
        let saved = try archive.save(card, name: "Viaggio")
        let copy = try archive.save(card, name: "Copia")
        try archive.remove(copy)
        guard let first = try archive.read(plants: plants).first, first.id == saved.id,
              let restored = first.recipe.restored(among: plants), GiftRecipe(restored) == GiftRecipe(card)
        else { return }
        card = restored
        print("GiftBoxReplay restored for export"); fflush(stdout)
        guard let image = await FlowerPrint.render(card) else { return }
        let review = FlowerReview(output: FlowerOutput(image: image, draft: card))
        let host = UIHostingController(rootView: review)
        root.present(host, animated: false)
        for _ in 0..<800 {
          try await Task.sleep(for: .milliseconds(100))
          if root.presentedViewController == nil {
            print("GiftReplay complete"); fflush(stdout)
            return
          }
        }
        host.dismiss(animated: false)
        return
      }
      if replayingTour || ProcessInfo.processInfo.environment["TATATA_LIGHT_REPLAY"] == "1",
         let root = bridge.flow?.window?.rootViewController, root.presentedViewController == nil {
        let language = lang
        measuringMenu = true
        defer { lang = language; measuringMenu = false }
        for sku in ["CAB01", "ANA09", "ANA17"] {
          guard active, let item = plants.first(where: { $0.sku == sku }),
                let study = StitchStudy.studies[sku] else { return }
          let reader = EmbroideryReader(plant: item, study: study).environmentObject(self)
          let host = UIHostingController(rootView: reader)
          host.modalPresentationStyle = .overFullScreen
          root.present(host, animated: true)
          for _ in 0..<(replayingTour ? 220 : 150) {
            try await Task.sleep(for: .milliseconds(100))
            if root.presentedViewController == nil { break }
          }
          guard root.presentedViewController == nil else { host.dismiss(animated: false); return }
          try await Task.sleep(for: .milliseconds(400))
        }
        print(replayingTour ? "TourReplay complete" : "ThreadLight complete"); fflush(stdout)
        return
      }
      if ProcessInfo.processInfo.environment["TATATA_CAB16"] == "1",
         let target = plants.firstIndex(where: { $0.sku == "CAB16" }) {
        let original = index
        measuringMenu = true
        defer { choose(original); measuringMenu = false }
        choose((target + 1) % plants.count)
        try await Task.sleep(for:.milliseconds(1700))
        for (route,delay) in [("quick",180),("settled",2200)] {
          choose(target)
          try await Task.sleep(for:.milliseconds(delay))
          log.begin(route)
          navigate(.detail)
          try await Task.sleep(for:.milliseconds(1700))
          log.end()
          guard screen == .detail, !flying, index == target else { return }
          print("CAB16",route,bridge.usedPreparedTarget)
          log.begin(route+"Back")
          navigate(.home)
          try await Task.sleep(for:.milliseconds(2200))
          log.end()
          guard screen == .home, !flying, bridge.flow?.arrivalFinished == true else { return }
          if route == "quick" {
            choose((target + 1) % plants.count)
            try await Task.sleep(for:.milliseconds(1500))
          }
        }
        print("CAB16 complete"); fflush(stdout)
        return
      }
      for route in ["grid","tile","detail","article"] {
        let grid = route == "grid" || route == "tile"
        if !grid { log.begin("open") }
        navigate(grid ? .grid : .detail)
        try await Task.sleep(for:.milliseconds(1100))
        if !grid { log.end(); print("PhotoGuide",bridge.usedPreparedTarget) }
        guard active, !flying, screen == (grid ? .grid : .detail) else { return }
        if route == "article" {
          bridge.scrollForReplay()
          try await Task.sleep(for:.milliseconds(220))
        }
        log.begin(route)
        if route == "tile" { bridge.selectTile(index,self) } else { navigate(.home) }
        let shared = flying
        try await Task.sleep(for:.milliseconds(2150))
        log.end()
        let ok = screen == .home && !flying && returningFrom == nil && !showingBrand && bridge.flow?.arrivalFinished == true
        print("ArrivalResult",route,shared,ok)
        fflush(stdout)
        guard ok else { return }
      }
      print("Returns complete"); fflush(stdout)
    } catch { return }
  }
  // Console-only. Use isolated storage, including the cover and custom greeting.
  private func replayExhibitions() async throws {
    guard let root = bridge.flow?.window?.rootViewController, root.presentedViewController == nil else { return }
    let old = (index, exhibitFrom, timing.delay, timing.options, timing.dwell, lang)
    let list = UserDefaults.standard.stringArray(forKey: ExhibitionList.key)
    let options = ExhibitionOptions.load(.standard)
    let source = ExhibitionSource.load(.standard)
    let userArchive = UserDefaults.standard.data(forKey: ExhibitionArchive.key)
    let suite = "tatata.replay." + UUID().uuidString
    guard let defaults = UserDefaults(suiteName: suite) else { return }
    measuringMenu = true
    replayShowDefaults = defaults
    defer {
      playPlanAfterDismissal = false
      browsingShows = false
      menu(false)
      pause()
      timing.delay = old.2
      timing.options = old.3
      timing.dwell = old.4
      lang = old.5
      choose(old.0)
      exhibitFrom = old.1
      replayShowDefaults = nil
      defaults.removePersistentDomain(forName: suite)
      measuringMenu = false
    }
    let notes = UIHostingController(rootView: AnyView(EmptyView()))
    notes.modalPresentationStyle = .overFullScreen
    root.present(notes, animated: false)
    defer { if notes.presentingViewController != nil { notes.dismiss(animated: false) } }
    for (n, plant) in plants.enumerated() {
      guard let guide = BotanicalGuide.guides[plant.sku] else { return }
      let tab = n % 3
      lang = ["zh", "it", "en"][(n / 3) % 3]
      guard let i = guide.photoIndex(tab, for: plant),
            await Resources.load(plant.botanicalPhotos[i].path, 880) != nil else { return }
      notes.rootView = AnyView(LeafNoteSample(plant: plant, guide: guide, tab: tab).environmentObject(self))
      try await Task.sleep(for: .milliseconds(210))
      guard notes.view.window != nil else { return }
    }
    for (n, plant) in plants.enumerated() {
      guard let field = FieldStudy.studies[plant.sku], let i = field.photoIndex(in: plant),
            let site = StitchTour.tours[plant.sku]?[field.stop],
            await Resources.load(plant.botanicalPhotos[i].path, 880) != nil,
            await Resources.load(plant.foliage, 880) != nil else { return }
      lang = ["zh", "en", "it"][n % 3]
      for detail in [false, true] {
        let page = FieldSample(plant: plant, field: field, photo: i, site: site, detailed: detail)
        notes.rootView = AnyView(page.environmentObject(self))
        try await Task.sleep(for: .milliseconds(detail ? 410 : 260))
        guard notes.view.window != nil else { return }
      }
    }
    print("FieldReplay habitat and paired views", plants.count); fflush(stdout)
    for (n, plant) in plants.enumerated() {
      guard let profile = PieceTraits.pieces[plant.sku] else { return }
      lang = ["zh", "it", "en"][n % 3]
      for (slot, thread) in profile.threads.enumerated() {
        let tags = TraitSelection(.thread(thread))
        let page = TraitIndex(candidates: plants, anchor: plant.sku, selection: tags)
        notes.rootView = AnyView(page.id(plant.sku + String(slot)).environmentObject(self))
        try await Task.sleep(for: .milliseconds(445))
        guard notes.view.window != nil else { return }
      }
    }
    print("TraitReplay index and stitch links", plants.count * 2); fflush(stdout)
    let codes = plants.map(\.sku)
    for (n, code) in codes.enumerated() {
      guard let start = PairedReading(code, among: codes), let guide = start.guide else { return }
      lang = ["zh", "it", "en"][n % 3]
      var loaded = false
      let page = PairReader(start: start) { left, right, shared in
        loaded = left == code && right == guide.other && shared == guide.tag
      }
      notes.rootView = AnyView(page.id(code).environmentObject(self))
      for _ in 0..<45 where !loaded { try await Task.sleep(for: .milliseconds(90)) }
      guard loaded, notes.view.window != nil else { return }
      try await Task.sleep(for: .milliseconds(395))
    }
    print("PairReplay linked photos and stitch previews", codes.count); fflush(stdout)
    translate(to: "it", reduce: false)
    try await Task.sleep(for: .milliseconds(40))
    translate(to: "zh", reduce: false)
    try await Task.sleep(for: .milliseconds(980))
    guard lang == "zh" else { return }
    notes.dismiss(animated: false)
    print("PlanReplay leaf notes", plants.count, "and rapid language"); fflush(stdout)
    timing.delay = 30
    timing.options = ExhibitionOptions()
    timing.dwell = 3
    exhibitFrom = .themed(.veins)
    menu(true)
    try await Task.sleep(for: .milliseconds(880))
    var archive = ExhibitionArchive(defaults)
    guard let plan = currentPlan, archive.save(plan, named: "Firenze") != nil,
          let saved = ExhibitionArchive(defaults).shows.first, saved.plan == plan else { return }
    for play in [false, true] {
      timing.delay = 60
      timing.dwell = 6
      exhibitFrom = .all
      browsingShows = true
      try await Task.sleep(for: .milliseconds(1250))
      guard root.presentedViewController != nil else { return }
      translate(to: play ? "en" : "it", reduce: !play)
      try await Task.sleep(for: .milliseconds(1050))
      applyPlan(saved.plan, play: play)
      try await Task.sleep(for: .milliseconds(play ? 3500 : 1250))
      guard root.presentedViewController == nil, currentPlan == plan else { return }
      if !play {
        guard settings, !presenting else { return }
        print("PlanReplay applied without playing"); fflush(stdout)
      } else {
        guard !settings, focusedShow, plant.sku == "CAB02" else { return }
        print("PlanReplay played", plant.sku); fflush(stdout)
        exitExhibition()
      }
    }
    guard ExhibitionSource.load(.standard) == source, ExhibitionOptions.load(.standard) == options,
          UserDefaults.standard.stringArray(forKey: ExhibitionList.key) == list,
          UserDefaults.standard.data(forKey: ExhibitionArchive.key) == userArchive else { return }
    print("PlanReplay complete"); fflush(stdout)
  }

  // Drive the settings preview and real exhibition timer, without saving a
  // new opening, changing the custom playlist or writing visitor preferences.
  private func sampleExhibitionBars(_ stage: String) {
    let hidden = hidesSystemBars
    #if !targetEnvironment(macCatalyst)
    if let bars = bridge.flow?.window?.windowScene?.statusBarManager {
      print("ExhibitBars", stage, "requested", hidden, "hidden", bars.isStatusBarHidden,
            "height", Int(bars.statusBarFrame.height))
      fflush(stdout)
      return
    }
    #endif
    print("ExhibitBars", stage, "requested", hidden)
    fflush(stdout)
  }

  private func replayOfficial() async throws {
    guard let root = bridge.flow?.window?.rootViewController else { return }
    let suite = "Tatata.TicketReplay." + UUID().uuidString
    guard let isolated = UserDefaults(suiteName: suite) else { return }
    let previousTickets = ticketBook
    ticketBook = TicketBook(isolated)
    defer {
      browsingTickets = false
      replayTickets = nil
      ticketBook = previousTickets
      isolated.removePersistentDomain(forName: suite)
    }
    let old = (index, exhibitFrom, timing.delay, timing.options, timing.dwell, lang, idleOfficial)
    let prefs = UserDefaults.standard
    let list = prefs.stringArray(forKey: ExhibitionList.key)
    let archive = prefs.data(forKey: ExhibitionArchive.key)
    let original = ExhibitionOptions.load(prefs)
    let stored = OfficialRun.idle(prefs)
    let draft = officialDraft
    let savedOrder = OfficialRun.draft(prefs)
    measuringMenu = true
    defer {
      officialDraft = draft
      pendingOfficial = nil
      browsingOfficial = false
      menu(false)
      pause()
      timing.delay = old.2
      timing.options = old.3
      timing.dwell = old.4
      lang = old.5
      choose(old.0)
      exhibitFrom = old.1
      idleOfficial = old.6
      measuringMenu = false
    }
    timing.delay = 30
    timing.options = ExhibitionOptions(alternate: true, focus: false)
    exhibitFrom = .themed(.veins)
    let plan = currentPlan
    idleOfficial = nil
    menu(true)
    try await Task.sleep(for: .milliseconds(880))
    var guide = ShowGuide(from: ShowPage(show: .nature, slot: 2), in: .all)!
    guide.choice = .border
    var sample = ShowTicket(guide, plants: plants)!
    sample.dated = false
    let originalTicket = CollectedTicket(sample, language: "it")
    guard ticketBook.set(originalTicket, collected: true),
          ticketBook.set(originalTicket, collected: true),
          TicketBook(isolated).tickets == [originalTicket] else { return }
    sample.green = false
    let variant = CollectedTicket(sample, language: "en")
    guard ticketBook.set(variant, collected: true),
          ticketBook.tickets.first?.restore(plants) == sample else { return }
    guard let visit = ShowGuide(from: ShowPage(show: .studio, slot: 1), in: nil),
          let photo = ShowTicket(visit, plants: plants) else { return }
    let studioTicket = CollectedTicket(photo, language: "zh")
    guard ticketBook.set(studioTicket, collected: true) else { return }
    var order = TicketOrder()
    for item in [originalTicket, studioTicket, variant] { order.toggle(item) }
    replayTickets = order
    browsingTickets = true
    try await Task.sleep(for: .milliseconds(1500))
    guard let sheet = root.presentedViewController,
          let control = ShowSurface.find(in: sheet.view)?.send else { return }
    control(.toggle)
    translate(to: "en", reduce: false)
    try await Task.sleep(for: .milliseconds(100))
    translate(to: "zh", reduce: false)
    try await Task.sleep(for: .milliseconds(1100))
    control(.step(-1))
    try await Task.sleep(for: .milliseconds(750))
    control(.step(1))
    control(.step(1))
    try await Task.sleep(for: .milliseconds(920))
    control(.toggle)
    try await Task.sleep(for: .milliseconds(5700))
    replayTickets = nil
    control(.exit)
    try await Task.sleep(for: .milliseconds(800))
    guard ShowSurface.find(in: sheet.view) == nil,
          ticketBook.tickets == [studioTicket, variant, originalTicket],
          runningOfficial == nil, idleOfficial == nil, officialDraft == draft,
          ticketBook.set(studioTicket, collected: false) else { return }
    print("ProjectionReplay returned to book with original settings"); fflush(stdout)
    guard lang == "zh", ticketBook.filtered(1).count == 2, ticketBook.filtered(2).isEmpty,
          ticketBook.set(variant, collected: false), TicketBook(isolated).tickets == [originalTicket] else { return }
    browsingTickets = false
    try await Task.sleep(for: .milliseconds(1000))
    guard root.presentedViewController == nil else { return }
    print("TicketBookReplay collect reopen duplicate copy filter remove and language"); fflush(stdout)
    browsingOfficial = true
    try await Task.sleep(for: .milliseconds(1300))
    guard root.presentedViewController != nil else { return }
    for language in ["zh", "en", "it"] {
      translate(to: language, reduce: false)
      try await Task.sleep(for: .milliseconds(language == "it" ? 1140 : 80))
    }
    guard lang == "it" else { return }
    var series = OfficialRun.all
    series.toggle(.first)
    series.toggle(.studio)
    series.move(.light, by: -1)
    editSeries(series)
    guard officialDraft.shows == [.light, .nature, .meanings] else { return }
    setIdleOfficial(.single(.meanings))
    playOfficial(.single(.nature))
    for _ in 0..<72 where officialSlot == nil { try await Task.sleep(for: .milliseconds(90)) }
    guard root.presentedViewController == nil, !settings, runningOfficial == .single(.nature),
          idleOfficial == .single(.meanings), officialSlot == 0, hidesSystemBars else { return }
    try await Task.sleep(for: .milliseconds(740))
    sampleExhibitionBars("official-nature")
    print("OfficialReplay preview and languages"); fflush(stdout)
    for _ in 0..<180 where (officialSlot ?? 0) < 2 { try await Task.sleep(for: .milliseconds(100)) }
    guard runningOfficial == .single(.nature), officialSlot == 2 else { return }
    try await Task.sleep(for: .milliseconds(810))
    guard let surface = ShowSurface.find(in: root.view), let action = surface.send else { return }
    action(.toggle)
    action(.seek(0.08, animated: false))
    action(.seek(0.94, animated: true))
    try await Task.sleep(for: .milliseconds(105))
    action(.seek(0.97, animated: false))
    try await Task.sleep(for: .milliseconds(850))
    guard officialSlot == 2, hidesSystemBars else { return }
    action(.openGuide)
    try await Task.sleep(for: .milliseconds(580))
    for stop in [StitchStop.direction, .colour, .border] {
      action(.focus(stop))
      try await Task.sleep(for: .milliseconds(140))
    }
    for language in ["zh", "en", "it", "zh"] {
      translate(to: language, reduce: false)
      try await Task.sleep(for: .milliseconds(95))
    }
    try await Task.sleep(for: .milliseconds(1150))
    guard lang == "zh", officialSlot == 2, hidesSystemBars else { return }
    action(.souvenir(true))
    try await Task.sleep(for: .milliseconds(110))
    action(.paper(false))
    action(.stamp(false))
    translate(to: "it", reduce: false)
    try await Task.sleep(for: .milliseconds(2100))
    guard lang == "it", officialSlot == 2, hidesSystemBars else { return }
    action(.souvenir(false))
    translate(to: "zh", reduce: false)
    try await Task.sleep(for: .milliseconds(1100))
    action(.read(1))
    try await Task.sleep(for: .milliseconds(700))
    action(.closeGuide)
    try await Task.sleep(for: .milliseconds(530))
    guard officialSlot == 2 else { return }
    print("OfficialReplay guide languages and return"); fflush(stdout)
    action(.toggle)
    for _ in 0..<38 where officialSlot == 2 { try await Task.sleep(for: .milliseconds(90)) }
    guard officialSlot == 3 else { return }
    action(.step(-1))
    for _ in 0..<35 where officialSlot != 2 { try await Task.sleep(for: .milliseconds(90)) }
    guard officialSlot == 2 else { return }
    try await Task.sleep(for: .milliseconds(730))
    print("OfficialReplay hold interrupt resume previous"); fflush(stdout)
    action(.exit)
    try await Task.sleep(for: .milliseconds(1200))
    guard !welcoming, !presenting, plant.sku == "CAB02" else { return }
    print("OfficialReplay nature and exit CAB02"); fflush(stdout)
    for show in [OfficialShow.first,.light,.studio] {
      menu(true)
      try await Task.sleep(for: .milliseconds(820))
      playOfficial(show == .light ? series : .single(show))
      for _ in 0..<75 where officialSlot == nil { try await Task.sleep(for: .milliseconds(90)) }
      guard displayedProgramme == show, officialSlot == 0 else { return }
      if show == .light {
        for _ in 0..<155 where (officialSlot ?? 0) < 2 { try await Task.sleep(for: .milliseconds(100)) }
        for _ in 0..<40 where !LightPreludeView.illuminated(in: root.view) {
          try await Task.sleep(for: .milliseconds(100))
        }
        guard officialSlot == 2, LightPreludeView.illuminated(in: root.view) else { return }
        for slot in show.starts.dropFirst() {
          for _ in 0..<245 where (officialSlot ?? 0) < slot { try await Task.sleep(for: .milliseconds(120)) }
          guard displayedProgramme == show, officialSlot == slot, hidesSystemBars else { return }
          print("OfficialReplay title", slot); fflush(stdout)
        }
        for _ in 0..<76 where displayedProgramme != .nature { try await Task.sleep(for: .milliseconds(100)) }
        guard runningOfficial == series, displayedProgramme == .nature, officialSlot == 0, hidesSystemBars else { return }
        sampleExhibitionBars("series-next")
        print("OfficialReplay series light to nature"); fflush(stdout)
        for _ in 0..<72 where officialSlot == 0 { try await Task.sleep(for: .milliseconds(100)) }
        guard displayedProgramme == .nature, officialSlot == 1 else { return }
        guard let input = ShowSurface.find(in: root.view)?.send else { return }
        input(.toggle)
        for part in [3, 1, 2, 0] {
          input(.chapter(part))
          try await Task.sleep(for: .milliseconds(55))
        }
        for _ in 0..<40 where officialSlot != 0 { try await Task.sleep(for: .milliseconds(90)) }
        guard displayedProgramme == .nature, officialSlot == 0 else { return }
        input(.step(-1))
        for _ in 0..<40 where displayedProgramme != .light { try await Task.sleep(for: .milliseconds(90)) }
        guard displayedProgramme == .light, officialSlot == OfficialShow.light.starts.last else { return }
        try await Task.sleep(for: .milliseconds(820))
        input(.step(1))
        input(.step(1))
        for _ in 0..<40 where displayedProgramme != .nature { try await Task.sleep(for: .milliseconds(90)) }
        guard displayedProgramme == .nature, officialSlot == 1, hidesSystemBars else { return }
        sampleExhibitionBars("series-paused")
        print("OfficialReplay chapters reverse join and return"); fflush(stdout)
        input(.openGuide)
        try await Task.sleep(for: .milliseconds(500))
        input(.read(-1))
        try await Task.sleep(for: .milliseconds(750))
        input(.visit)
        for _ in 0..<38 where displayedProgramme != .light { try await Task.sleep(for: .milliseconds(90)) }
        guard displayedProgramme == .light, officialSlot == OfficialShow.light.scenes.count - 2 else { return }
        try await Task.sleep(for: .milliseconds(710))
        input(.openGuide)
        try await Task.sleep(for: .milliseconds(540))
        input(.read(1))
        try await Task.sleep(for: .milliseconds(670))
        sampleExhibitionBars("guide")
        input(.visit)
        for _ in 0..<38 where displayedProgramme != .nature { try await Task.sleep(for: .milliseconds(90)) }
        guard displayedProgramme == .nature, officialSlot == 1, hidesSystemBars else { return }
        print("OfficialReplay guide across programmes"); fflush(stdout)
      } else if show == .studio {
        guard let input = ShowSurface.find(in: root.view)?.send else { return }
        input(.toggle)
        input(.openGuide)
        try await Task.sleep(for: .milliseconds(840))
        input(.read(2))
        try await Task.sleep(for: .milliseconds(720))
        input(.souvenir(true))
        try await Task.sleep(for: .milliseconds(1700))
        input(.souvenir(false))
        try await Task.sleep(for: .milliseconds(500))
        input(.visit)
        for _ in 0..<38 where officialSlot != 3 { try await Task.sleep(for: .milliseconds(90)) }
        guard officialSlot == 3, displayedProgramme == .studio else { return }
        print("OfficialReplay guide studio hands"); fflush(stdout)
      }
      try await Task.sleep(for: .milliseconds(900))
      leaveOfficial()
      try await Task.sleep(for: .milliseconds(900))
      guard !welcoming, plant.sku == (show == .first ? "CAB02" : "CAB01") else { return }
      if show == .light { print("OfficialReplay second show exit CAB01"); fflush(stdout) }
      print("OfficialReplay", show.rawValue); fflush(stdout)
    }
    series.move(.meanings, by: -1)
    series.move(.meanings, by: -1)
    setIdleOfficial(series)
    editSeries(.all)
    guard idleOfficial == series, officialDraft == .all else { return }
    schedule(after: 0.1)
    for _ in 0..<45 where officialSlot == nil { try await Task.sleep(for: .milliseconds(90)) }
    guard runningOfficial == series, displayedProgramme == .meanings, officialSlot == 0, hidesSystemBars else { return }
    for _ in 0..<62 where officialSlot == 0 { try await Task.sleep(for: .milliseconds(100)) }
    guard officialSlot == 1 else { return }
    try await Task.sleep(for: .milliseconds(680))
    leaveOfficial()
    try await Task.sleep(for: .milliseconds(1200))
    sampleExhibitionBars("official-exit")
    guard plant.sku == "BEB07", runningOfficial == nil, !welcoming, !presenting else { return }
    setIdleOfficial(nil)
    guard currentPlan == plan, idleOfficial == nil, OfficialRun.idle(prefs) == stored, OfficialRun.draft(prefs) == savedOrder,
          ExhibitionOptions.load(prefs) == original, list == prefs.stringArray(forKey: ExhibitionList.key),
          archive == prefs.data(forKey: ExhibitionArchive.key) else { return }
    print("OfficialReplay idle and restore"); fflush(stdout)
    print("OfficialReplay complete"); fflush(stdout)
  }

  private func replayStudioOpening() async throws {
    guard let root = bridge.flow?.window?.rootViewController else { return }
    let old = (index, exhibitFrom, timing.delay, timing.options, timing.dwell, lang)
    let list = UserDefaults.standard.stringArray(forKey: ExhibitionList.key)
    let options = ExhibitionOptions.load(.standard)
    let source = ExhibitionSource.load(.standard)
    measuringMenu = true
    defer {
      previewingStudio = false
      editingLabels = false
      previewingLight = false
      menu(false)
      pause()
      timing.delay = old.2
      timing.options = old.3
      timing.dwell = old.4
      lang = old.5
      choose(old.0)
      exhibitFrom = old.1
      measuringMenu = false
    }
    timing.delay = 30
    timing.options = ExhibitionOptions()
    timing.options.studioOpening = true
    timing.options.lightOpening = true
    timing.options.welcome = true
    timing.dwell = 3
    exhibitFrom = .themed(.veins)
    menu(true)
    try await Task.sleep(for: .milliseconds(880))
    editingLabels = true
    try await Task.sleep(for: .milliseconds(1200))
    guard root.presentedViewController != nil else { return }
    for language in ["en","it","zh"] {
      translate(to: language, reduce: false)
      try await Task.sleep(for: .milliseconds(language == "zh" ? 1080 : 80))
    }
    guard lang == "zh", timing.options.label == .original else { return }
    applyLabels(.paired, alternate: true)
    try await Task.sleep(for: .milliseconds(1000))
    guard root.presentedViewController == nil, settings, !welcoming,
          currentPlan?.options.label == .paired, exhibitOptions.alternate else { return }
    print("LabelReplay preview and languages"); fflush(stdout)
    previewingStudio = true
    try await Task.sleep(for: .milliseconds(1250))
    guard root.presentedViewController != nil else { return }
    translate(to: "it", reduce: false)
    try await Task.sleep(for: .milliseconds(50))
    translate(to: "en", reduce: false)
    try await Task.sleep(for: .milliseconds(1000))
    guard lang == "en" else { return }
    previewingStudio = false
    try await Task.sleep(for: .milliseconds(1100))
    guard root.presentedViewController == nil, settings, !welcoming else { return }
    previewingLight = true
    try await Task.sleep(for: .milliseconds(1300))
    guard let preview = root.presentedViewController, preludePlant.sku == "CAB02" else { return }
    for _ in 0..<45 where !LightPreludeView.illuminated(in: preview.view) {
      try await Task.sleep(for: .milliseconds(100))
    }
    guard LightPreludeView.illuminated(in: preview.view) else { return }
    for language in ["zh", "it", "en"] {
      translate(to: language, reduce: false)
      try await Task.sleep(for: .milliseconds(language == "zh" ? 60 : 1000))
    }
    guard lang == "en", LightPreludeView.illuminated(in: preview.view) else { return }
    previewingLight = false
    try await Task.sleep(for: .milliseconds(1100))
    guard root.presentedViewController == nil, settings, !welcoming else { return }
    print("PreludeReplay preview and languages"); fflush(stdout)
    sampleExhibitionBars("before")
    print("StudioReplay preview and languages"); fflush(stdout)
    playNow(reduce: false)
    let scenes: [ExhibitionOpening] = [.greeting] + StudioMoment.allCases.map(ExhibitionOpening.studio) + [.light]
    for (n, item) in scenes.enumerated() {
      for _ in 0..<72 where opening != item { try await Task.sleep(for: .milliseconds(100)) }
      guard opening == item, !settings, !presenting else { return }
      try await Task.sleep(for: .milliseconds(620))
      guard hidesSystemBars else { return }
      sampleExhibitionBars("opening-\(n)")
      if item == .light {
        for _ in 0..<40 where !LightPreludeView.illuminated(in: root.view) {
          try await Task.sleep(for: .milliseconds(100))
        }
        guard LightPreludeView.illuminated(in: root.view) else { return }
        print("PreludeReplay automatic", preludePlant.sku); fflush(stdout)
      } else {
        print("StudioReplay scene", n); fflush(stdout)
      }
    }
    for _ in 0..<92 where welcoming { try await Task.sleep(for: .milliseconds(100)) }
    try await Task.sleep(for: .milliseconds(1350))
    guard !welcoming, focusedShow, exhibitionOrder.first == index, plant.sku == "CAB02" else { return }
    sampleExhibitionBars("deck")
    print("StudioReplay theme", plant.sku); fflush(stdout)
    let firstFace = leaves
    guard showMessage.leaves == firstFace else { return }
    for _ in 0..<55 where leaves == firstFace { try await Task.sleep(for: .milliseconds(100)) }
    try await Task.sleep(for: .milliseconds(960))
    guard focusedShow, leaves != firstFace, showMessage.leaves == leaves, showMessage.index == index,
          showMessage.phase == 0, plant.sku == "CAB02" else { return }
    print("LabelReplay flip", plant.sku, firstFace, leaves); fflush(stdout)
    exitExhibition()
    timing.options.welcome = false
    schedule(after: 0.1, restart: true)
    try await Task.sleep(for: .milliseconds(920))
    guard opening == .studio(.needle) else { return }
    enterFromWelcome()
    try await Task.sleep(for: .milliseconds(5200))
    guard !welcoming, !presenting, screen == .home else { return }
    sampleExhibitionBars("interrupted")
    guard ExhibitionSource.load(.standard) == source, ExhibitionOptions.load(.standard) == options,
          UserDefaults.standard.stringArray(forKey: ExhibitionList.key) == list else { return }
    print("StudioReplay interrupted and preserved")
    print("StudioReplay complete"); fflush(stdout)
  }

  // Console-only. Use the actual sheet dismissal, welcome timer, deck and
  // captions. Keep device settings and the visitor's custom list unchanged.
  private func replayThemes() async throws {
    guard let root = bridge.flow?.window?.rootViewController else { return }
    let old = (index, exhibitFrom, timing.delay, timing.options, timing.dwell, lang)
    let list = UserDefaults.standard.stringArray(forKey: ExhibitionList.key)
    let source = ExhibitionSource.load(.standard)
    measuringMenu = true
    defer {
      playThemeAfterDismissal = nil
      browsingThemes = false
      menu(false)
      pause()
      timing.delay = old.2
      timing.options = old.3
      timing.dwell = old.4
      lang = old.5
      choose(old.0)
      exhibitFrom = old.1
      measuringMenu = false
    }
    timing.delay = 30
    timing.dwell = 2.5
    timing.options = ExhibitionOptions()
    timing.options.welcome = true
    choose(0)
    menu(true)
    try await Task.sleep(for: .milliseconds(950))
    browsingThemes = true
    try await Task.sleep(for: .milliseconds(1200))
    guard root.presentedViewController != nil else { return }
    translate(to: "it", reduce: false)
    translate(to: "zh", reduce: false)
    try await Task.sleep(for: .milliseconds(1080))
    guard lang == "zh" else { return }
    useTheme(.spots, play: true)
    for _ in 0..<45 where !welcoming { try await Task.sleep(for: .milliseconds(100)) }
    guard welcoming, !settings, !browsingThemes, exhibitFrom.theme == .spots else { return }
    print("ThemeReplay welcome after sheet"); fflush(stdout)
    for _ in 0..<60 where welcoming { try await Task.sleep(for: .milliseconds(100)) }
    for theme in StitchTheme.allCases {
      guard active, screen == .home else { return }
      if theme != .spots {
        timing.options.welcome = false
        exhibitFrom = .themed(theme)
        schedule(after: 0.04)
      }
      try await Task.sleep(for: .milliseconds(1520))
      let order = exhibitionOrder
      guard focusedShow, order.count > 1, index == order[0], showTitle.index == index,
            showMessage.index == index, theme.sample(plant.sku) != nil else { return }
      // Let the real dwell timer advance even when the first work was
      // already centred at the start of the show.
      for _ in 0..<45 where index == order[0] { try await Task.sleep(for: .milliseconds(100)) }
      try await Task.sleep(for: .milliseconds(1000))
      guard focusedShow, index == order[1], showMessage.index == index,
            showSeries.index == index, showTitle.index == index else { return }
      print("ThemeReplay", theme.rawValue, order.count, plants[order[0]].sku, plant.sku); fflush(stdout)
      exitExhibition()
      guard !focusedShow, !presenting else { return }
    }
    guard list == UserDefaults.standard.stringArray(forKey: ExhibitionList.key),
          source == ExhibitionSource.load(.standard) else { return }
    print("ThemeReplay complete"); fflush(stdout)
  }

  // Console-only, on the mounted window. Use hit testing and the same exit
  // and tap handlers as visitors. No saved exhibition choices are changed.
  private func replayExhibitionExit() async throws {
    guard let flow = bridge.flow, let window = flow.window else { return }
    let old = (index, exhibitFrom, timing.delay, timing.options, timing.dwell)
    measuringMenu = true
    defer {
      pause()
      timing.delay = old.2
      timing.options = old.3
      timing.dwell = old.4
      choose(old.0)
      exhibitFrom = old.1
      measuringMenu = false
    }
    timing.delay = 30
    timing.dwell = 5
    timing.options = ExhibitionOptions(alternate: true)
    exhibitFrom = .all
    choose(0)
    try await Task.sleep(for: .milliseconds(650))
    for (name, delay) in [("glide", 120), ("still", 1550), ("flip", 380), ("reverse", 1300), ("settled", 1350)] {
      guard active, screen == .home, !settings else { return }
      schedule(after: 0.03)
      if name == "flip" || name == "reverse" {
        try await Task.sleep(for: .milliseconds(1350))
        schedule(after: 0.03)
      }
      try await Task.sleep(for: .milliseconds(delay))
      let selection = index
      let centre = CGPoint(x: flow.bounds.midX, y: flow.bounds.midY)
      let spot = flow.convert(centre, to: window)
      sampleExhibitionBars("playing-" + name)
      guard focusedShow, let overlay = window.hitTest(spot, with: nil),
            overlay.accessibilityActivate(), !focusedShow, screen == .home else {
        print("ExitTap first failed", name, focusedShow, window.hitTest(spot, with: nil) as Any)
        return
      }
      let wait = name == "settled" ? 1100 : name == "reverse" ? 305 : 165
      try await Task.sleep(for: .milliseconds(wait))
      guard let hit = window.hitTest(spot, with: nil), hit === flow || hit.isDescendant(of: flow) else {
        print("ExitTap second blocked", name, window.hitTest(spot, with: nil) as Any)
        return
      }
      let point = flow.convert(spot, from: window)
      let projected = flow.card(at: point, in: flow) ?? -1
      let visit = detailVisit
      flow.pressCard(at: point)
      try await Task.sleep(for: .milliseconds(300))
      guard index == selection, screen == .detail, detailVisit == visit &+ 1 else {
        print("ExitTap visit failed", name, index, screen, detailVisit, visit)
        return
      }
      sampleExhibitionBars("detail-" + name)
      print("ExitTap", name, plants[selection].sku, "projected", projected, "detail once")
      fflush(stdout)
      try await Task.sleep(for: .milliseconds(790))
      navigate(.home)
      try await Task.sleep(for: .milliseconds(1450))
    }
    // Check an ordinary automatic cycle and an independently fullscreen
    // session. Neither should inherit the previous exhibition's request.
    let wasFullscreen = immersive
    defer { immersive = wasFullscreen }
    timing.options.focus = false
    timing.options.alternate = false
    schedule(after: 0.03)
    try await Task.sleep(for: .milliseconds(1240))
    guard presenting, !focusedShow, hidesSystemBars == wasFullscreen else { return }
    sampleExhibitionBars("ordinary")
    pause()
    immersive = true
    timing.options.focus = true
    schedule(after: 0.03)
    try await Task.sleep(for: .milliseconds(1240))
    guard focusedShow else { return }
    exitExhibition()
    try await Task.sleep(for: .milliseconds(720))
    guard !presenting, hidesSystemBars else { return }
    sampleExhibitionBars("fullscreen-exit")
    immersive = wasFullscreen
    try await Task.sleep(for: .milliseconds(720))
    sampleExhibitionBars("restored")
    print("ExitTap complete"); fflush(stdout)
  }
  func measureExhibit() async {
    try? await Task.sleep(for: .seconds(2))
    guard active, !Task.isCancelled, screen == .home, !settings else { return }
    let old = (index, exhibitFrom, timing.delay, timing.options, timing.dwell, leafGradient)
    let log = PageSample.shared
    measuringMenu = true
    defer {
      log.stop()
      pause()
      timing.delay = old.2
      timing.options = old.3
      timing.dwell = old.4
      leafGradient = old.5
      choose(old.0)
      exhibitFrom = old.1
      measuringMenu = false
      print("ExhibitReplay restored")
      fflush(stdout)
    }
    leafGradient = false
    timing.delay = 30
    timing.dwell = 1
    timing.options = ExhibitionOptions(alternate: true)
    timing.options.webPair = true
    timing.options.messagingPair = true
    exhibitFrom = .all
    choose(0)
    do {
      try await Task.sleep(for: .seconds(1))
      guard active, screen == .home, !settings else { return }
      log.begin("exhibit")
      schedule(after: 0.05)
      try await Task.sleep(for: .seconds(9))
      log.stop()
      print("ExhibitReplay", focusedShow, index)
      guard active, focusedShow, let root = bridge.flow?.window?.rootViewController,
            root.presentedViewController == nil else { return }
      pause()
      let partner = ProcessInfo.processInfo.environment["TATATA_MIXED_REPLAY"] == "1" ? plants[4].sku : nil
      let editor = UIHostingController(rootView: ArrangementEditor(plant: plant, replayPartner: partner).environmentObject(self))
      editor.modalPresentationStyle = .overFullScreen
      root.present(editor, animated: true)
      defer { editor.dismiss(animated: true) }
      try await Task.sleep(for: .seconds(8))
    } catch { return }
  }
  func measureMenuSequence() async {
    try? await Task.sleep(for: .milliseconds(1800))
    guard active, !Task.isCancelled, !settings, screen == .home, !measuringMenu else { return }
    measuringMenu = true
    let initial = (interval, parallax, showSeal, stayAwake, immersive)
    let colours = (leafGradient, gradientCards, gradientDetail, levels)
    defer {
      menu(false)
      interval = initial.0
      parallax = initial.1
      showSeal = initial.2
      stayAwake = initial.3
      immersive = initial.4
      leafGradient = colours.0
      gradientCards = colours.1
      gradientDetail = colours.2
      levels = colours.3
      measuringMenu = false
      print("TatataSequence restored")
      fflush(stdout)
    }
    func wait(_ ms: Int) async throws {
      try await Task.sleep(for: .milliseconds(ms))
      guard active, screen == .home else { throw CancellationError() }
    }
    func cycle(_ key: ReferenceWritableKeyPath<Studio, Bool>) async throws {
      for _ in 0..<2 {
        guard settings else { throw CancellationError() }
        self[keyPath: key].toggle()
        try await wait(680)
      }
    }
    interval = 0
    leafGradient = false
    gradientCards = true
    do {
      try await wait(650)
      if PageSample.enabled {
        let sample = PageSample.shared
        defer { sample.stop() }
        sample.begin("idle")
        try await wait(450)
        for _ in 0..<2 {
          sample.begin("open")
          openStory()
          try await Task.sleep(for: .milliseconds(1320))
          sample.end()
          try await Task.sleep(for: .milliseconds(300))
          guard screen == .story else { return }
          sample.begin("close")
          closeStory()
          try await wait(1340)
          sample.end()
          try await wait(300)
        }
        let quick = ProcessInfo.processInfo.environment["TATATA_DIRECT_CARD"] == "1"
        sample.begin("cardVisit")
        navigate(.detail)
        try await Task.sleep(for: .milliseconds(quick ? 820 : 2300))
        guard screen == .detail else { return }
        sample.cardFinished = false
        sample.begin("card")
        NotificationCenter.default.post(name: .init("TatataMeasureCard"), object: nil)
        // Keep the editor alive through a slow first keyboard connection.
        for _ in 0..<235 {
          try await Task.sleep(for: .milliseconds(100))
          if sample.cardFinished { break }
        }
        try await Task.sleep(for: .milliseconds(600))
        if screen == .detail { navigate(.home) }
        return
      }
      #if !targetEnvironment(macCatalyst)
        if ProcessInfo.processInfo.environment["TATATA_LANGUAGE_SEQUENCE"] == "1" {
          guard UIDevice.current.userInterfaceIdiom == .phone else { return }
          let original = lang
          defer {
            languageGeneration &+= 1
            pendingLanguage = nil
            letterPhase = 0
            lang = original
          }
          lang = "zh"
          for tilt in [false, true] {
            parallax = tilt
            try await wait(600)
            for _ in 0..<2 {
              for (language, delay) in [("it", 0), ("en", 55), ("zh", 235)] {
                if language == "en" {
                  translate(to: "zh", reduce: false)
                  try await wait(35)
                }
                translate(to: language, reduce: false)
                if delay > 0 { try await wait(delay) }
                revealProbe?.reset()
                footerPositions.removeAll(keepingCapacity: true)
                menu(true)
                try await wait(880)
                guard settings, lang == language, letterPhase == 0,
                      let footer = menuFooterMarker, let window = footer.window,
                      !footerPositions.isEmpty else { return }
                let y = footer.convert(footer.bounds, to: window).minY
                let peak = footerPositions.map { abs($0 - y) }.max() ?? .infinity
                revealProbe?.report()
                print("TatataLanguage", language, delay, tilt, footerPositions.count, peak)
                fflush(stdout)
                menu(false)
                try await wait(480)
              }
            }
          }
          return
        }
        if ProcessInfo.processInfo.environment["TATATA_HANDOFF_SEQUENCE"] == "1" {
          parallax = true
          try await wait(400)
          try await bridge.flow?.measureHandoffs()
          try await bridge.measureClippedReturn(self)
          try await wait(480)
          menu(true)
          try await wait(850)
          // Separate the warm undo window from normal, longer dwell times.
          for hold in [1450, 2100, 1750, 2300] {
            guard settings else { return }
            try await wait(hold)
            parallax = false
            try await wait(550)
            parallax = true
          }
          try await wait(750)
          for hold in [1450, 2100, 1750, 2300] {
            guard settings else { return }
            interval = lastDelay
            try await wait(hold)
            interval = 0
            try await wait(800)
          }
          menu(false)
          try await wait(600)
          return
        }
      #endif
      if ProcessInfo.processInfo.environment["TATATA_SCREEN_SEQUENCE"] == "1" {
        // A separate run keeps interrupted transitions out of the 24-action reference.
        for round in 1...3 {
          menu(true)
          try await wait(790)
          guard settings else { return }
          immersive = true
          try await wait(130)
          immersive = false
          try await wait(65)
          immersive = true
          try await wait(600)
          guard settings else { return }
          immersive = false
          try await wait(35)
          menu(false)
          try await wait(65)
          guard !settings, !flying else { return }
          let began = CACurrentMediaTime()
          navigate(.detail)
          let elapsed = (CACurrentMediaTime() - began) * 1000
          let reused = bridge.usedPreparedTarget
          let started = flying
          try await Task.sleep(for: .milliseconds(850))
          guard active, screen == .detail, !flying else { return }
          navigate(.home)
          try await wait(820)
          guard returningFrom == nil, !flying, !settings, !immersive else { return }
          print("TatataDetailStart", round, reused ? "prepared" : "cold", elapsed)
          print("TatataScreenRoute", round, "home", started ? "flight" : "fade")
          fflush(stdout)
        }
        return
      }
      for _ in 0..<2 {
        menu(true)
        try await wait(840)
        menu(false)
        try await wait(520)
      }
      menu(true)
      try await wait(900)
      try await cycle(\.immersive)
      for delay in [lastDelay, 0] {
        interval = delay
        try await wait(720)
      }
      try await cycle(\.parallax)
      try await cycle(\.showSeal)
      try await cycle(\.stayAwake)
      leafGradient = true
      try await wait(740)
      try await cycle(\.gradientDetail)
      try await cycle(\.levels.linked)
      try await cycle(\.gradientCards)
      leafGradient = false
      try await wait(740)
      menu(false)
      try await wait(500)
    } catch { return }
  }
  private static let motionLog = OSLog(subsystem: "com.tatatastudio.botanical.library",
                                       category: .pointsOfInterest)
  weak var titleMarker: UIView?
  weak var menuRowMarker: UIView?
  weak var menuAwakeMarker: UIView?
  let revealProbe: MenuRevealProbe? =
    ProcessInfo.processInfo.environment["TATATA_LANGUAGE_SEQUENCE"] == "1" ? MenuRevealProbe() : nil
  weak var menuFooterMarker: UIView?
  var footerPositions: [CGFloat] = []
  var scheduleHeight: CGFloat = 0
  weak var settingsScroll: UIScrollView?
  weak var menuClock: MenuMotionClock?
  let travel: [MenuAction: MenuTravel] = [
    .exhibition: MenuTravel(), .codes: MenuTravel(), .parallax: MenuTravel(),
    .gradient: MenuTravel(), .cards: MenuTravel(), .fullscreen: MenuTravel(),
  ]
  private func changing(_ action: MenuAction, _ old: Bool, _ new: Bool) {
    guard old != new, settings, active, screen == .home else { return }
    menuMotionUntil = CACurrentMediaTime() + action.duration
    menuClock?.beginSwitch(action, enabled: new)
  }
  private(set) var menuMotionUntil = 0.0
  func menu(_ open: Bool) {
    guard open != settings else { return }
    if open {
      os_signpost(.event, log: Self.motionLog, name: "SettingsOpen")
    } else {
      os_signpost(.event, log: Self.motionLog, name: "SettingsClose")
    }
    // Keep the live tilt indicator out of the menu's entrance animation.
    menuMotionUntil = CACurrentMediaTime() + (open ? PanelStage.opening : PanelStage.closing)
    if open { bridge.flow?.cancelPendingOpen() }
    bridge.flow?.prepareMenuWashes(open: open)
    menuVisibility.open = open
    resetIdle()
  }
  // Only the system bars, header, gallery transform and fullscreen button
  // observe this flag on phones. Avoid republishing the whole catalogue.
  var immersive: Bool {
    get { menuVisibility.immersive }
    set {
      guard menuVisibility.immersive != newValue else { return }
      changing(.fullscreen, menuVisibility.immersive, newValue)
      menuVisibility.immersive = newValue
    }
  }
  var active = false
  var automatic = false
  private var timer: Task<Void, Never>?
  init(_ book: Catalog) {
    catalog = book
    layouts = LeafLayouts(count: book.plants.count)
    let defaults = UserDefaults.standard
    comparisonLibrary = SavedComparisons(ids: book.plants.map(\.id), defaults: defaults)
    let remembered = defaults.string(forKey: "tatata.plant") ?? "ana09"
    let first = book.plants.firstIndex { $0.id == remembered } ?? 0
    selection = CoverSelection(first)
    progressSelection = CoverSelection(first)
    let preferred = defaults.string(forKey: "tatata.language") ?? "en"
    lang = ["zh", "en", "it"].contains(preferred) ? preferred : "en"
    timing.dwell = Exhibition.savedDwell(defaults.double(forKey: "tatata.dwell"))
    let saved = defaults.integer(forKey: "tatata.interval")
    let migrated = Exhibition.savedDelay(saved)
    timing.delay = migrated
    let previous = Exhibition.savedDelay(defaults.integer(forKey: "tatata.lastDelay"))
    timing.lastDelay = migrated > 0 ? migrated : (previous > 0 ? previous : 30)
    if migrated > 0 { defaults.set(migrated, forKey: "tatata.lastDelay") }
    if saved != migrated { defaults.set(migrated, forKey: "tatata.interval") }
    syncContrast()
    validateExhibition()
  }
  func wording(_ zh: String, _ en: String, _ it: String) -> String {
    lang == "zh" ? zh : (lang == "it" ? it : en)
  }
  func text(_ l: Translation) -> String { l[lang] ?? l["en"] ?? "" }
  func t(_ k: String) -> String { text(catalog.ui[k] ?? [:]) }
  func choose(_ i: Int, auto: Bool = false) {
    bridge.flow?.cancelPendingOpen()
    interruptTracking()
    automatic = auto
    let next = wrap(i, plants.count)
    if next != index {
      // The grid's selected tile travels home with its original background.
      if screen == .home && leafGradient { layouts.change(next) }
      index = next
    }
    if !auto { resetIdle() }
  }
  func beginInteraction() {
    bridge.flow?.cancelPendingOpen()
    interruptTracking()
    pause()
    if screen == .detail { bridge.articleMarker?.stop(visit: detailVisit) }
  }
  // The live pages already reached the endpoint. Don't run the button
  // transition or mount a second travelling photograph on release.
  func completeInteraction(_ next: Screen) {
    articleReturn = false
    screen = next
    resetIdle()
  }
  func navigate(_ next: Screen, selectedTile: Bool = false) {
    if screen == .story {
      if next == .home { closeStory() }
      return
    }
    if next == .story { openStory(); return }
    guard next != screen, returningFrom == nil else { return }
    if screen == .home && flying { return }
    let requested = CACurrentMediaTime()
    if next == .detail, PageSample.tracingEntry {
      print("DetailOpen", detailVisit &+ 1, requested)
    }
    interruptTracking()
    if next == .detail, screen == .home, !settings,
       bridge.flow?.waitForSelectedFace() == true { return }
    bridge.flow?.cancelPendingOpen()
    if menuVisibility.open { menuVisibility.open = false }
    automatic = false
    let reduce = UIAccessibility.isReduceMotionEnabled
    let reversing = flying
    if next == .detail || screen == .detail {
      bridge.begin(self, opening: next == .detail, requested: requested)
    }
    #if !targetEnvironment(macCatalyst)
    // Let the compositor submit the live photo before the album fades in.
    // The flight already owns touch input. Never delay a missing target or a reversal.
    if next == .detail, screen == .home,
       flying, bridge.usedPreparedTarget, !reduce {
      let visit = detailVisit
      let startIndex = index
      let lead = UIDevice.current.userInterfaceIdiom == .phone ? 23 : 32
      Task { @MainActor [weak self] in
        try? await Task.sleep(for:.milliseconds(lead))
        guard let self, self.detailVisit == visit, self.screen == .home else { return }
        guard self.active, self.index == startIndex, self.returningFrom == nil else {
          self.bridge.finish(self, immediately:true)
          return
        }
        // Publish visibility and ownership together after the first commit.
        self.flying = self.bridge.launchingPhoto
        withAnimation(.smooth(duration:0.38)) { self.screen = .detail }
        self.resetIdle()
      }
      return
    }
    #endif
    commitNavigation(next, selectedTile:selectedTile, reduce:reduce, reversing:reversing)
  }
  private func commitNavigation(_ next: Screen, selectedTile: Bool, reduce: Bool, reversing: Bool) {
    // Keep the live scroll position and all visible sections through the return flight.
    let returning = next == .home && !reduce
    let previous = screen
    let returningPhoto = previous == .detail && next == .home && bridge.returningPhoto
    if returning && (previous == .grid || previous == .detail) {
      let shared = previous == .detail ? returningPhoto : flying
      bridge.flow?.stageReturn(dismissGrid: previous == .grid && !selectedTile, shared: shared)
    }
    articleReturn = returning && previous == .detail && !returningPhoto
    let timing: Animation
    if articleReturn {
      timing = .linear(duration: PhotoTravel.returnDuration)
    } else if returning && previous == .grid {
      timing = .linear(duration: GridLayer.duration)
    } else {
      timing = .smooth(duration: returning ? 0.42 : 0.40)
    }
    // Only the grid needs to track SwiftUI completion. Photo handoff
    // and article cleanup already have their own bounded lifetimes.
    if returning && previous == .grid {
      withAnimation(timing) {
        returningFrom = .grid
        screen = next
      } completion: {
        self.returningFrom = nil
      }
    } else if returningPhoto && returning && !reversing && UIDevice.current.userInterfaceIdiom == .pad {
      // Start the photo and the outgoing sections now. Let SwiftUI commit
      // those before switching the home tree and its accessibility state.
      // Keep input locked and cleanup tied to the original flight.
      let visit = detailVisit
      withAnimation(timing) {
        flying = true
        returningFrom = .detail
      }
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .milliseconds(18))
        guard let self, self.detailVisit == visit, self.screen == .detail, self.closingDetail else { return }
        withAnimation(self.active && self.flying ? timing : nil) { self.screen = .home }
      }
    } else {
      withAnimation(reduce ? .easeOut(duration: 0.12) : timing) {
        if returningPhoto { flying = true }
        if returning { returningFrom = previous }
        screen = next
      }
    }
    if returning && previous == .detail {
      // An interrupted scrollTo can keep SwiftUI's animation transaction open.
      // Bound the outgoing page's lifetime to the photo return. Home also
      // checks flying, so the real card must be visible before it accepts taps.
      let visit = detailVisit
      let lifetime = bridge.returnDuration
      Task { [weak self] in
        try? await Task.sleep(for: .seconds(lifetime))
        guard let self, self.detailVisit == visit, self.closingDetail else { return }
        // Removing the transparent article is bookkeeping, not a second
        // animation. Leave the live home page exactly where the fade ended.
        var cleanup = Transaction(animation: nil)
        cleanup.disablesAnimations = true
        withTransaction(cleanup) { self.returningFrom = nil }
      }
    }
    resetIdle()
  }
  // A single pass from the comparison shelf never edits the saved idle show.
  private var previewOrder: [Int]?
  func previewGroup(_ ids: [String]) {
    guard screen == .grid, returningFrom == nil, !flying, active,
      let group = comparisonLibrary.restore(ids, ids: plants.map(\.id)), group.order.count > 1,
      let first = group.order.first else { return }
    choose(first)
    bridge.flow?.sync(first)
    navigate(.home)
    previewOrder = group.order
    let entrance = UIAccessibility.isReduceMotionEnabled ? 0.12 : GridLayer.duration
    schedule(after: entrance + dwell)
  }
  var playable: Bool {
    let count = exhibitionOrder.count
    if count == 1, case .custom = exhibitFrom { return true }
    if count == 1, case .collection = exhibitFrom { return true }
    return count > 1 || (count == 1 && exhibitOptions.alternate)
  }
  private var hasIdleShow: Bool { interval > 0 && (idleOfficial != nil || playable) }
  private var canExhibit: Bool {
    tracking.sample == nil && !showingBrand && active && screen == .home && !settings
      && (previewOrder != nil || hasIdleShow)
  }
  func playNow(reduce: Bool) {
    guard settings, interval > 0, playable else { return }
    menu(false)
    // Share the idle timer so tapping, dragging or reopening the panel cancels this start.
    schedule(after: reduce ? 0.14 : PanelStage.closing + 0.05, restart: true)
  }
  func exitExhibition() {
    guard focusedShow, screen == .home else { return }
    resetIdle()
    bridge.flow?.resumeAfterExhibition()
  }
  func enterFromWelcome() {
    guard welcoming, screen == .home else { return }
    // Reset the deck while the opaque greeting is still covering it.
    bridge.flow?.replayArrival()
    resetIdle()
  }
  func pause() {
    previewOrder = nil
    if welcoming {
      displayedProgramme = nil
      officialSlot = nil
      withAnimation(.easeOut(duration: UIAccessibility.isReduceMotionEnabled ? 0.14 : 0.32)) {
        runningOfficial = nil
        opening = nil
      }
    }
    captionTask?.cancel()
    captionTask = nil
    if presenting {
      objectWillChange.send()
      presenting = false
      for line in [showSeries, showTitle, showMessage] where line.phase != 0 { line.phase = 0 }
      if progressSelection.index != index { progressSelection.index = index }
    }
    if playbackFace != nil { playbackFace = nil }
    secondFace = false
    queue = ExhibitionQueue()
    timer?.cancel()
    timer = nil
    automatic = false
  }
  func resetIdle() {
    pause()
    lastActivity = CACurrentMediaTime()
    if canExhibit || canReturn { schedule(after: Double(interval)) }
    if canExhibit && exhibitOptions.focus && exhibitOptions.webPair {
      Self.prepareCodes()
    }
  }
  private static let prepareCodesOnce: Void = {
    Resources.decoding.addOperation {
      _ = StudioCode.image(.flat)
      _ = StudioCode.image(.flat, instagram: true)
    }
  }()
  private static func prepareCodes() { _ = prepareCodesOnce }
  private var canReturn: Bool {
    active && screen != .home && !settings && hasIdleShow
  }
  // An idle return never dismisses an editor, system sheet or photo viewer.
  // Keep the timeout measured from the visitor's last gesture.
  var visitorTouching = false
  var lastActivity = CACurrentMediaTime()
  private func returnIfIdle() {
    let left = Double(interval) - (CACurrentMediaTime() - lastActivity)
    guard left <= 0, !flying, returningFrom == nil,
          let window = bridge.flow?.window, window.rootViewController?.presentedViewController == nil,
          !visitorTouching else {
      schedule(after: left > 0 ? left : 1)
      return
    }
    if screen == .story { closeStory(resumeShow: true); return }
    navigate(.home)
    schedule(after: max(1.05, bridge.returnDuration + 0.12), restart: true)
  }
  // Chain the next timer to the actual end of the spring, including Reduce Motion.
  func settled(_ card: Int) {
    guard automatic, canExhibit, card == index else { return }
    automatic = false
    schedule(after: dwell)
  }
  private func schedule(after seconds: Double, restart: Bool = false) {
    timer?.cancel()
    timer = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
      guard !Task.isCancelled, let self else { return }
      self.timer = nil
      if self.canReturn { self.returnIfIdle(); return }
      guard self.canExhibit else { return }
      if self.visitorTouching { self.resetIdle(); return }
      if let preview = self.previewOrder {
        guard let slot = preview.firstIndex(of: self.index), slot + 1 < preview.count else {
          self.resetIdle()
          return
        }
        self.choose(preview[slot + 1], auto: true)
        return
      }
      if let show = self.idleOfficial {
        self.beginOfficial(show)
        return
      }
      let order = self.exhibitionOrder
      let initial = !self.presenting
      // Share a single cancellable timer with the greeting and deck. A
      // touch, scene change or idle reset cancels all remaining pages.
      if initial, let next = self.exhibitOptions.nextOpening(after: self.opening) {
        let duration = UIAccessibility.isReduceMotionEnabled ? 0.16 : 0.48
        withAnimation(.easeInOut(duration: duration)) { self.opening = next }
        self.schedule(after: next.seconds, restart: restart)
        return
      }
      if initial {
        if self.welcoming {
          let duration = UIAccessibility.isReduceMotionEnabled ? 0.16 : 0.48
          withAnimation(.easeInOut(duration: duration)) { self.opening = nil }
        }
        self.showMessage.leaves = self.leaves
        self.showSeries.index = self.index
        self.showTitle.index = self.index
        if self.showMessage.index != self.index { self.showMessage.index = self.index }
        self.firstCaption = true
        self.presenting = true
      }
      if !initial && self.exhibitOptions.alternate && !self.secondFace {
        self.secondFace = true
        self.turnFromHome = true
        // The invisible form must not relayout its previews during a turn.
        if !self.focusedShow { self.objectWillChange.send() }
        self.playbackFace = !self.leaves
        if self.focusedShow {
          self.bridge.flow?.sync(self.index)
          if self.exhibitOptions.label == .paired { self.shiftCaptions(to: self.index, faceOnly: true) }
        }
        let travel = UIAccessibility.isReduceMotionEnabled ? 0 : CardTurn.duration
        self.schedule(after: travel + self.dwell)
        return
      }
      self.secondFace = false
      // A curated show always opens with its first work, even after idle.
      let fromStart: Bool
      switch self.exhibitFrom {
      case .custom, .themed: fromStart = initial
      default: fromStart = restart && self.exhibitFrom != .all
      }
      guard let next = self.queue.next(in: order, after: self.index,
          shuffled: self.exhibitOptions.shuffled, restart: fromStart)
      else { self.resetIdle(); return }
      if next == self.index {
        // A themed show can start on the card already in the centre.
        // No movement means no deck completion callback to advance it.
        if self.exhibitOptions.alternate || (initial && order.count > 1) {
          self.schedule(after: self.dwell)
        }
      } else {
        self.choose(next, auto: true)
      }
    }
  }
  func applyAwake() { UIApplication.shared.isIdleTimerDisabled = active && stayAwake }
  func setActive(_ value: Bool) {
    if !value {
      visitorTouching = false
      story.discardCapture()
      bridge.flow?.cancelPendingOpen()
      interruptTracking()
      bridge.finish(self)
    }
    active = value
    bridge.flow?.syncDepth()
    applyAwake()
    resetIdle()
  }
}

enum LanguageMotion {
  static func exit(_ reduce: Bool) -> Animation {
    reduce ? .linear(duration: 0.10) : .timingCurve(0.38, 0.08, 0.67, 0.98, duration: 0.39)
  }
  static func enter(_ reduce: Bool) -> Animation {
    reduce ? .linear(duration: 0.13) : .timingCurve(0.23, 0.04, 0.42, 0.98, duration: 0.61)
  }
}

// Explicit console-only performance route. No user text or preferences are logged.
@MainActor final class PageSample: NSObject {
  static let shared = PageSample()
  static let tracingEntry = ProcessInfo.processInfo.environment["TATATA_RETURN_REPLAY"] == "1"
  static let exhibit = ProcessInfo.processInfo.environment["TATATA_EXHIBIT_REPLAY"] == "1"
  var cardFinished = false
  var replay: ((Double) -> Void)?
  static let enabled = ProcessInfo.processInfo.environment["TATATA_PAGE_SEQUENCE"] == "1"
  private var clock: CADisplayLink?
  private var times = [Double]()
  private var label = ""
  func begin(_ name: String) {
    if clock == nil {
      let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
      let hz = Float(UIScreen.main.maximumFramesPerSecond)
      link.preferredFrameRateRange = .init(minimum: min(60,hz), maximum: hz, preferred: hz)
      link.add(to: .main, forMode: .common)
      clock = link
    }
    end()
    label = name
    times = [CACurrentMediaTime()]
  }
  @objc private func tick(_ link: CADisplayLink) {
    if !label.isEmpty { times.append(CACurrentMediaTime()) }
    replay?(link.timestamp)
  }
  func end() {
    guard !label.isEmpty else { return }
    let gaps = zip(times.dropFirst(), times).map { Int((($0 - $1) * 1000).rounded()) }
    print("PageSample", label, gaps.count, Int(((times.last! - times.first!) * 1000).rounded()), gaps.map(String.init).joined(separator: ","))
    fflush(stdout)
    label = ""
  }
  func stop() { replay = nil; end(); clock?.invalidate(); clock = nil }
}

// Keep the fitted preview visible while the current viewport resolves.
// Removing a cell cancels queued work. In-flight decodes only retain their
// compressed source and cannot write into a reused page.
final class DetailTiles: UIView {
  private final class Cell: CALayer {
    var job: Operation?
    func discard() {
      job?.cancel()
      removeFromSuperlayer()
    }
  }
  // Decode directly into an opaque display buffer owned by this tile.
  private nonisolated static func decodeTile(_ jpeg: Data) -> CGImage? {
    autoreleasepool {
      guard let source = UIImage(data: jpeg),
            let image = source.preparingForDisplay()?.cgImage ?? source.cgImage,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(data: nil, width: image.width, height: image.height,
              bitsPerComponent: 8, bytesPerRow: 0, space: space,
              bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)
      else { return nil }
      context.setBlendMode(.copy)
      context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
      return context.makeImage()
    }
  }
  private var cells: [Int: Cell] = [:]
  private var path = ""
  private var pack: PhotoTiles?
  private struct Coverage: Equatable {
    let image: CGRect
    let level: Int
    let window: PhotoTiles.Level.Window
  }
  private var coverage: Coverage?
  // Keep a short return path when the drag changes direction.
  private var recent: [(key: Int, cell: Cell)] = []

  func clear() {
    guard !path.isEmpty || !cells.isEmpty || !recent.isEmpty else { return }
    // Core Animation can keep detached layers until the transaction drains.
    // Drop their backing images now, after the last visible frame.
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for cell in cells.values {
      cell.discard()
      cell.contents = nil
    }
    for entry in recent { entry.cell.contents = nil }
    CATransaction.commit()
    cells.removeAll()
    recent.removeAll()
    coverage = nil
    pack = nil
    path = ""
  }

  func show(_ path: String, size: CGSize, zoom: CGFloat, shift: CGSize, scale: CGFloat, limit: Int = 24) {
    let width = max(size.width, size.height * 0.75)
    let image = CGRect(x: (size.width - width) / 2, y: (size.height - width / 0.75) / 2,
                       width: width, height: width / 0.75)
    let visibleSize = CGSize(width: size.width / zoom, height: size.height / zoom)
    let visible = CGRect(x: (size.width - visibleSize.width) / 2 - shift.width / zoom,
                         y: (size.height - visibleSize.height) / 2 - shift.height / zoom,
                         width: visibleSize.width, height: visibleSize.height)
    show(path, image: image, viewport: visible, pixels: image.height * zoom * scale, limit: limit)
  }

  func show(_ source: String, image: CGRect, viewport: CGRect, pixels: CGFloat, limit: Int = 24) {
    guard pixels > 1950, source.hasSuffix(".jpg"), !viewport.isEmpty else {
      clear()
      return
    }
    if path != source {
      clear()
      path = source
      if let url = Resources.file(String(source.dropLast(4)) + ".tiles") {
        pack = PhotoTiles(url)
      }
    }
    guard let pack else { return }
    // Stay near display density, even on large iPads. Bound live layer
    // storage to 24 x 768² RGBA pixels per viewport, usually far fewer.
    var selected: (PhotoTiles.Level, PhotoTiles.Level.Window)?
    for level in pack.levels {
      let window = level.window(in: image, viewport: viewport)
      if window.count > limit { break }
      selected = (level, window)
      if CGFloat(level.height) >= pixels * 0.78 { break }
    }
    guard let (level, window) = selected else { clear(); return }
    // UIScrollView already moves the layers. Only rebuild at tile boundaries.
    let next = Coverage(image: image, level: level.start, window: window)
    guard coverage != next else { return }
    if coverage?.level != next.level { recent.removeAll() }
    let returning = coverage?.level == next.level
    coverage = next
    let frames = level.frames(in: image, window: window)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    for i in cells.keys where frames[i] == nil {
      guard let cell = cells.removeValue(forKey: i) else { continue }
      cell.discard()
      if returning && cell.contents != nil { recent.append((i, cell)) }
    }
    for (i, rect) in frames {
      if let cell = cells[i] {
        if cell.frame != rect { cell.frame = rect }
        continue
      }
      guard pack.offsets[i] != pack.offsets[i+1] else { continue }
      if let index = recent.firstIndex(where: { $0.key == i }) {
        let cell = recent.remove(at: index).cell
        cell.frame = rect
        layer.addSublayer(cell)
        cells[i] = cell
        continue
      }
      let cell = Cell()
      cell.frame = rect
      layer.addSublayer(cell)
      cells[i] = cell
      let op = BlockOperation()
      op.addExecutionBlock { [weak op, weak cell] in
        guard op?.isCancelled == false,
              let bitmap = DetailTiles.decodeTile(pack.jpeg(i)),
              op?.isCancelled == false else { return }
        DispatchQueue.main.async { [weak cell] in
          guard let cell, cell.superlayer != nil else { return }
          CATransaction.begin()
          CATransaction.setDisableActions(true)
          cell.contents = bitmap
          cell.job = nil
          CATransaction.commit()
        }
      }
      cell.job = op
      Resources.decoding.addOperation(op)
    }
    let budget = min(4, limit - cells.count)
    if recent.count > budget { recent.removeFirst(recent.count - budget) }
  }
}

struct MagnifiedDetail: UIViewRepresentable {
  let path: String
  let size: CGSize
  let zoom: CGFloat
  let shift: CGSize
  @Environment(\.displayScale) private var scale

  func makeUIView(context: Context) -> DetailTiles {
    let view = DetailTiles()
    view.isUserInteractionEnabled = false
    view.clipsToBounds = true
    return view
  }
  func updateUIView(_ view: DetailTiles, context: Context) {
    view.show(path, size: size, zoom: zoom, shift: shift, scale: scale)
  }
  static func dismantleUIView(_ view: DetailTiles, coordinator: ()) { view.clear() }
}

private struct LeafNoteSample: View {
  let plant: Plant
  let guide: BotanicalGuide
  let tab: Int
  @Namespace private var space
  var body: some View {
    ScrollView {
      BotanicalNotes(plant: plant, guide: guide, lightbox: space, openPhoto: { _ in }, tab: .constant(tab))
        .frame(maxWidth: 720).padding(20)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
  }
}

private struct FieldSample: View {
  let plant: Plant
  let field: FieldStudy
  let photo: Int
  let site: StitchSite
  let detailed: Bool
  @Namespace private var space
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        FieldSpread(plant: plant, field: field, site: site, photo: photo, lightbox: space,
                    detailed: .constant(detailed), openPhoto: { _ in }, inspect: { _ in })
        HabitatNote(plant: plant, field: field)
      }.frame(maxWidth: 720).padding(20)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
  }
}
