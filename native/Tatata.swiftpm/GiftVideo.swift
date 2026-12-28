import SwiftUI
import CoreImage
import AVFoundation
import AVKit
import UniformTypeIdentifiers

// The player and all export routes use one finished, local, silent movie.
// A cancelled job owns its file too. Releasing it removes the partial output.
final class GiftMovie {
  let url = FileManager.default.temporaryDirectory
    .appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
  deinit { try? FileManager.default.removeItem(at: url) }

  @MainActor static func make(_ request: GiftRequest, card: FlowerDraft,
                              progress: @escaping @MainActor (Double) -> Void) async throws -> GiftPrint {
    let size = request.size(card)
    let turn = GiftTurn(size: size, height: card.height)
    let scale = ceil(turn.stock.width / 360)
    guard let front = await FlowerPrint.render(request.face(card, back: false), scale: scale),
          let back = await FlowerPrint.render(request.face(card, back: true), scale: scale),
          let desk = await Resources.render([("paper-light.png", 1600)], scale: 3,
              size: CGSize(width: size.width / 3, height: size.height / 3), opaque: true, content: {
                DeskBlend(animatableData: .init(card.desk == .loom ? 1 : 0, card.desk == .cotton ? 1 : 0),
                          reduced: true, paper: Resources.image("paper-light.png", 1600))
                  .frame(width: size.width / 3, height: size.height / 3)
                  .environment(\.colorScheme, .light)
              }), let first = front.cgImage, let second = back.cgImage, let surface = desk.cgImage else {
      throw CocoaError(.fileWriteUnknown)
    }
    try Task.checkCancellation()
    let movie = GiftMovie()
    let scene = MovieScene(turn: turn, front: CIImage(cgImage: first), back: CIImage(cgImage: second),
                           desk: CIImage(cgImage: surface))
    try await scene.write(to: movie.url, progress: progress)
    try Task.checkCancellation()
    let asset = AVURLAsset(url: movie.url)
    guard let track = try await asset.loadTracks(withMediaType: .video).first,
          try await track.load(.naturalSize) == size,
          abs(try await asset.load(.duration).seconds - Double(GiftTurn.seconds)) < 0.04 else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return GiftPrint(request: request, first: front, movie: movie)
  }
}

private struct MovieScene {
  let turn: GiftTurn
  let front, back, desk: CIImage

  private func frame(_ pose: GiftTurn.Pose) -> CIImage {
    let p = pose.corners.map { CIVector(cgPoint: $0) }
    let stock = (pose.reverse ? back : front).applyingFilter("CIPerspectiveTransform", parameters: [
      "inputTopLeft": p[0], "inputTopRight": p[1], "inputBottomRight": p[2], "inputBottomLeft": p[3]
    ])
    // Blur only a reduced alpha silhouette. Keep both printable faces sharp.
    let zero = CIVector(x: 0, y: 0, z: 0, w: 0)
    let shadow = stock.transformed(by: .init(scaleX: 0.25, y: 0.25))
      .applyingFilter("CIColorMatrix", parameters: [
        "inputRVector": zero, "inputGVector": zero, "inputBVector": zero,
        "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0.25 - 0.075 * pose.lift)
      ])
      .applyingGaussianBlur(sigma: 2.8 + pose.lift * 5.2)
      .transformed(by: .init(a: 4, b: 0, c: 0, d: 4, tx: 7 + 11 * pose.lift, ty: -13 - 32 * pose.lift))
    let lit = stock.applyingFilter("CIColorMatrix", parameters: [
      "inputRVector": CIVector(x: pose.light, y: 0, z: 0, w: 0),
      "inputGVector": CIVector(x: 0, y: pose.light, z: 0, w: 0),
      "inputBVector": CIVector(x: 0, y: 0, z: pose.light, w: 0)
    ])
    return lit.composited(over: shadow.composited(over: desk)).cropped(to: desk.extent)
  }

  // Run the writer on the cooperative executor. Hold still frames by
  // reusing an immutable surface. Bound the rotating frames in flight.
  func write(to url: URL, progress: @escaping @MainActor (Double) -> Void) async throws {
    let width = Int(turn.size.width), height = Int(turn.size.height)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
      AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 10_000_000, AVVideoExpectedSourceFrameRateKey: GiftTurn.fps,
        AVVideoMaxKeyFrameIntervalKey: GiftTurn.fps, AVVideoAllowFrameReorderingKey: false
      ]
    ])
    guard writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
      kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
    ])
    writer.add(input)
    guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    defer { if writer.status == .writing { writer.cancelWriting() } }
    writer.startSession(atSourceTime: .zero)
    guard let pool = adaptor.pixelBufferPool else { throw CocoaError(.fileWriteUnknown) }
    let context = CIContext(options: [.cacheIntermediates: false])
    let colors = CGColorSpace(name: CGColorSpace.sRGB)!
    var still: CVPixelBuffer?
    let limit = [kCVPixelBufferPoolAllocationThresholdKey as String: 8] as CFDictionary
    func time(_ i: Int) -> CMTime { CMTime(value: Int64(i), timescale: Int32(GiftTurn.fps)) }
    for i in 0..<GiftTurn.frames {
      try Task.checkCancellation()
      let moving = i > GiftTurn.liftOff && i < GiftTurn.landing
      if moving { still = nil }
      var pixel = still
      let deadline = ContinuousClock.now + .seconds(12)
      while true {
        guard writer.status == .writing, ContinuousClock.now < deadline else {
          throw writer.error ?? CocoaError(.fileWriteUnknown)
        }
        if input.isReadyForMoreMediaData {
          if pixel != nil { break }
          let status = CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(nil, pool, limit, &pixel)
          if status == kCVReturnSuccess { break }
          guard status == kCVReturnWouldExceedAllocationThreshold else { throw CocoaError(.fileWriteUnknown) }
        }
        try await Task.sleep(for: .milliseconds(3))
      }
      guard let pixel else { throw CocoaError(.fileWriteUnknown) }
      if still == nil {
        autoreleasepool {
          context.render(frame(turn.pose(i)), to: pixel, bounds: CGRect(origin: .zero, size: turn.size),
                         colorSpace: colors)
        }
        if !moving { still = pixel }
      }
      guard adaptor.append(pixel, withPresentationTime: time(i)) else {
        throw writer.error ?? CocoaError(.fileWriteUnknown)
      }
      if i % 8 == 0 { await progress(Double(i) / Double(GiftTurn.frames)) }
    }
    writer.endSession(atSourceTime: time(GiftTurn.frames))
    input.markAsFinished()
    await writer.finishWriting()
    guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
  }
}

struct GiftMovieShare: Transferable {
  let movie: GiftMovie
  let filename: String
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .mpeg4Movie) {
      try Data(contentsOf: $0.movie.url, options: .mappedIfSafe)
    }.suggestedFileName { $0.filename }
  }
}

struct GiftMoviePlayer: UIViewControllerRepresentable {
  let movie: GiftMovie
  let autoplay: Bool
  func makeUIViewController(context: Context) -> AVPlayerViewController {
    let controller = AVPlayerViewController()
    controller.allowsPictureInPicturePlayback = false
    let player = AVPlayer(url: movie.url)
    player.isMuted = true
    player.preventsDisplaySleepDuringVideoPlayback = false
    controller.player = player
    if autoplay { player.play() }
    return controller
  }
  func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}
  static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
    controller.player?.pause()
    controller.player = nil
  }
}
