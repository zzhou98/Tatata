import SwiftUI
import CoreImage
import AVFoundation
import AVKit
import UniformTypeIdentifiers

// One opaque paper sleeve, laid out once at movie resolution. The reverse
// and the personal text never appear on the sleeve.
private struct GiftSleeve: View {
  let stock: CGSize
  let leaf: UIImage
  var body: some View {
    let width = stock.width / 3 + 16
    let height = stock.height / 3 + 16
    let seal = width * 0.32
    let thread = Color(red: 0.87, green: 0.78, blue: 0.54)
    ZStack {
      Tone.paper
      Image(uiImage: Resources.image("paper-light.png", 1600)).resizable().scaledToFill()
        .saturation(0.55).opacity(0.8).frame(width: width, height: height)
      LinearGradient(colors: [.white.opacity(0.26), .clear, .brown.opacity(0.1)],
                     startPoint: .topLeading, endPoint: .bottomTrailing)
      RoundedRectangle(cornerRadius: 7).strokeBorder(Tone.ink.opacity(0.28), lineWidth: 0.65).padding(10)
      StoryMark().foregroundStyle(Tone.ink).frame(width: width * 0.29, height: 24).offset(y: -height * 0.29)
      ZStack {
        Tone.ink
        Rectangle().strokeBorder(thread, style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
          .padding(.vertical, 4).padding(.horizontal, -4)
      }.frame(height: seal * 0.46).shadow(color: .black.opacity(0.17), radius: 2, y: 2)
      Circle().fill(Tone.paper)
        .overlay { Circle().strokeBorder(thread, lineWidth: 1.6) }
        .overlay { Circle().strokeBorder(Tone.ink.opacity(0.52), lineWidth: 0.5).padding(5) }
        .overlay { Image(uiImage: leaf).resizable().scaledToFit().padding(seal * 0.12) }
        .frame(width: seal, height: seal)
        .shadow(color: .black.opacity(0.23), radius: 4, x: 1, y: 3)
      Capsule().fill(Tone.ink.opacity(0.6)).frame(width: 26, height: 1.4).offset(y: height * 0.29)
    }.frame(width: width, height: height).clipShape(RoundedRectangle(cornerRadius: 12))
      .shadow(color: .black.opacity(0.23), radius: 7, x: 2, y: 5)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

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
    var sleeve: CIImage?
    if request.reveal {
      let file = "leaf-" + card.plant.sku + ".png"
      guard let image = await Resources.render([(file, 480), ("paper-light.png", 1600)], scale: 3,
          size: CGSize(width: size.width / 3, height: size.height / 3), content: {
            GiftSleeve(stock: turn.stock, leaf: Resources.image(file, 480))
              .frame(width: size.width / 3, height: size.height / 3).environment(\.colorScheme, .light)
          })?.cgImage, image.width == Int(size.width), image.height == Int(size.height) else {
        throw CocoaError(.fileWriteUnknown)
      }
      sleeve = CIImage(cgImage: image)
    }
    let movie = GiftMovie()
    let scene = MovieScene(turn: turn, front: CIImage(cgImage: first), back: CIImage(cgImage: second),
                           desk: CIImage(cgImage: surface), sleeve: sleeve)
    try await scene.write(to: movie.url, progress: progress)
    try Task.checkCancellation()
    let asset = AVURLAsset(url: movie.url)
    guard let track = try await asset.loadTracks(withMediaType: .video).first,
          try await track.load(.naturalSize) == size,
          abs(try await track.load(.nominalFrameRate) - Float(GiftTurn.fps)) < 0.01,
          abs(try await asset.load(.duration).seconds - Double(request.movieSeconds)) < 0.5 / Double(GiftTurn.fps) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return GiftPrint(request: request, first: front, movie: movie)
  }
}

private struct MovieScene {
  let turn: GiftTurn
  let front, back, desk: CIImage
  let sleeve: CIImage?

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
        AVVideoAverageBitRateKey: 16_000_000, AVVideoExpectedSourceFrameRateKey: GiftTurn.fps,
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
    let opening = sleeve == nil ? 0 : GiftTurn.openingFrames
    let frameCount = opening + GiftTurn.frames
    let start = frame(turn.pose(0))
    for i in 0..<frameCount {
      try Task.checkCancellation()
      let local = i - opening
      let moving = local < 0 || (local > GiftTurn.liftOff && local < GiftTurn.landing)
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
          let surface: CIImage
          if local < 0, let sleeve {
            let progress = GiftTurn.opening(i)
            let travel = (turn.size.height + turn.stock.height) / 2 + 120
            let angle = -0.035 * sin(.pi * progress)
            let center = CGPoint(x: turn.size.width / 2, y: turn.size.height / 2)
            let transform = CGAffineTransform(translationX: center.x, y: center.y - progress * travel)
              .rotated(by: angle).translatedBy(x: -center.x, y: -center.y)
            surface = sleeve.transformed(by: transform).composited(over: start).cropped(to: desk.extent)
          } else {
            surface = local <= GiftTurn.liftOff ? start : frame(turn.pose(local))
          }
          context.render(surface, to: pixel, bounds: CGRect(origin: .zero, size: turn.size),
                         colorSpace: colors)
        }
        if !moving { still = pixel }
      }
      guard adaptor.append(pixel, withPresentationTime: time(i)) else {
        throw writer.error ?? CocoaError(.fileWriteUnknown)
      }
      if i % 8 == 0 { await progress(Double(i) / Double(frameCount)) }
    }
    writer.endSession(atSourceTime: time(frameCount))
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
