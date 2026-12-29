import SwiftUI
import ImageIO
import UniformTypeIdentifiers
#if !targetEnvironment(macCatalyst)
import Photos
#endif

// Build the three reusable transparent ink masks once, never during a flip.
enum StudioCode {
  // Version 2-M for FlowerDraft.site. Keep the four-module quiet zone transparent.
  // Avoid GPU-dependent L8 readback on iOS, including during offscreen export.
  private static let rows: [UInt32] = [
    0b1111111011011110011111111,
    0b1000001001000010101111001,
    0b1011101011100110000001101,
    0b1011101011011101011011111,
    0b1011101010111111111110100,
    0b1000001010110010100011011,
    0b1111111001000100101010111,
    0b0000000010101001100011000,
    0b1001011011011111111110100,
    0b1010110110110001001110001,
    0b1011011111111111111111011,
    0b1101000110100100110101010,
    0b0011101101111101111110111,
    0b1010100111101010011100001,
    0b1000101110001111101001011,
    0b0100010001101100100100010,
    0b1011111000010111101111100,
    0b0000000010001011100000000,
    0b1111111010101010101111111,
    0b1000001011001001001000001,
    0b1011101011100100101011101,
    0b1011101011100111101011101,
    0b1011101010101001101011101,
    0b1000001000000011101000001,
    0b1111111000001000101111111,
  ]
  // Version 3-M, https://instagram.com/tatatastudio (same as Story).
  private static let socialRows: [UInt32] = [
    0b11111110110011110001101111111,
    0b10000010100111001110001000001,
    0b10111010010000001000101011101,
    0b10111010100110110101001011101,
    0b10111010011000101101101011101,
    0b10000010001111011001101000001,
    0b11111110101010101010101111111,
    0b00000000111000011110000000000,
    0b10110111000101011110001001011,
    0b01000000100011110001111110001,
    0b10001011011101001110000100110,
    0b00101101101010010000111100001,
    0b00110111000000100101000101100,
    0b11011101111000111101001000111,
    0b01001110011001000001111110111,
    0b10101001101100110001001010010,
    0b01100010010100110010110011010,
    0b01111000000100110010110101110,
    0b10000011000011110000010000100,
    0b00100001100101101101001010100,
    0b01011010010101101110111111100,
    0b00000000101100001010100011111,
    0b11111110110110101101101011010,
    0b10000010100101100011100011000,
    0b10111010010100011100111110110,
    0b10111010101100011111110111001,
    0b10111010101011001100100100101,
    0b10000010001010011000110111010,
    0b11111110101010101011110110010,
  ]
  private static func make(_ radius: CGFloat, _ eye: CGFloat, _ gap: CGFloat, _ rows: [UInt32] = StudioCode.rows) -> UIImage? {
    let n = rows.count
    let scale = 16, side = (n + 8) * scale
    guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                              bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.translateBy(x: 0, y: CGFloat(side))
    ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    ctx.translateBy(x: 4, y: 4)
    ctx.setFillColor(gray: 0, alpha: 1)
    func mark(_ r: CGRect, _ corner: CGFloat) {
      ctx.addPath(CGPath(roundedRect: r, cornerWidth: corner, cornerHeight: corner, transform: nil))
    }
    let eyes = [(0, 0), (n - 7, 0), (0, n - 7)]
    for (x, y) in eyes {
      let box = CGRect(x: x, y: y, width: 7, height: 7)
      mark(box, eye)
      mark(box.insetBy(dx: 1, dy: 1), eye * 0.62)
      mark(box.insetBy(dx: 2, dy: 2), eye * 0.50)
      ctx.fillPath(using: .evenOdd)
    }
    for y in 0..<n {
      for x in 0..<n where rows[y] & (1 << (n - 1 - x)) != 0 {
        if eyes.contains(where: { x >= $0.0 && x < $0.0 + 7 && y >= $0.1 && y < $0.1 + 7 }) { continue }
        mark(CGRect(x: x, y: y, width: 1, height: 1).insetBy(dx: gap, dy: gap), radius)
      }
    }
    ctx.fillPath()
    guard let image = ctx.makeImage() else { return nil }
    return UIImage(cgImage: image)
  }
  private static let flat = make(0.08, 0.48, 0)
  private static let textile = make(0.26, 1.25, 0.005)
  private static let paper = make(0.21, 1.05, 0.01)
  private static let socialFlat = make(0.08, 0.48, 0, socialRows)
  private static let socialTextile = make(0.26, 1.25, 0.005, socialRows)
  private static let socialPaper = make(0.21, 1.05, 0.01, socialRows)
  static func image(_ collection: CardCollection, instagram: Bool = false) -> UIImage? {
    if instagram {
      switch collection {
      case .flat: return socialFlat
      case .textile: return socialTextile
      case .paper: return socialPaper
      }
    }
    switch collection {
    case .flat: return flat
    case .textile: return textile
    case .paper: return paper
    }
  }
}

// A small seamless weave, shared by the controls, preview and full-size PNG.
// Sampling the same thread pattern on every frame keeps the cloth still.
private enum Weave {
  static let tile: CGImage = {
    let n = 384
    var bytes = [UInt8]()
    bytes.reserveCapacity(n * n)
    var seed: UInt32 = 1207
    for y in 0..<n {
      for x in 0..<n {
        seed = seed &* 1664525 &+ 1013904223
        let warp = ((x / 8 + y / 8) % 2 == 0)
        let i = (warp ? x : y) % 8
        let j = (warp ? y : x) % 8
        let thread = [67, 116, 165, 190, 178, 149, 108, 76][i]
        let end = [28, 12, 4, 0, 0, 5, 12, 25][j]
        bytes.append(UInt8(clamping: thread - end + Int(seed >> 26) - 25))
      }
    }
    let provider = CGDataProvider(data: Data(bytes) as CFData)!
    return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 8,
                   bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(),
                   bitmapInfo: [], provider: provider, decode: nil, shouldInterpolate: true,
                   intent: .defaultIntent)!
  }()
}

private extension FabricStyle {
  var cloth: Color {
    switch self {
    case .linen: return Color(red: 0.53, green: 0.54, blue: 0.33)
    case .forest: return Color(red: 0.17, green: 0.23, blue: 0.13)
    case .arch: return Color(red: 0.42, green: 0.45, blue: 0.21)
    case .cross: return Color(red: 0.98, green: 0.82, blue: 0.76)
    case .hills: return Color(red: 0.97, green: 0.88, blue: 0.68)
    }
  }
  var thread: Color {
    switch self {
    case .linen: return Color(red: 0.47, green: 0.38, blue: 0.18)
    case .forest: return Color(red: 0.89, green: 0.79, blue: 0.54)
    case .arch: return Color(red: 0.59, green: 0.42, blue: 0.17)
    case .cross: return Color(red: 0.61, green: 0.19, blue: 0.22)
    case .hills: return Color(red: 0.54, green: 0.34, blue: 0.12)
    }
  }
}

private struct EmbroideredHill: Shape {
  let rising: Bool
  func path(in r: CGRect) -> Path {
    var p = Path()
    let w = r.width, h = r.height
    p.move(to: CGPoint(x: 0, y: h * (rising ? 0.76 : 0.28)))
    p.addCurve(to: CGPoint(x: w, y: h * (rising ? 0.13 : 0.86)),
               control1: CGPoint(x: w * 0.40, y: h * (rising ? 0.73 : -0.02)),
               control2: CGPoint(x: w * 0.64, y: h * (rising ? 0.20 : 0.80)))
    p.addLine(to: CGPoint(x: w, y: h))
    p.addLine(to: CGPoint(x: 0, y: h))
    p.closeSubpath()
    return p
  }
}

private struct GiftSignoff: View {
  let sender: String
  let day: GiftDay?
  let language: String
  let phase: Double
  let size: CGFloat
  var body: some View {
    HStack(spacing: 0.6 * size) {
      if !sender.isEmpty {
        Text(verbatim: sender).font(.system(size: size, weight: .medium, design: .serif).italic())
      }
      if let day {
        if !sender.isEmpty { Rectangle().frame(width: 0.9 * size, height: 0.06 * size).opacity(0.5) }
        Text(verbatim: day.label(language)).font(.system(size: size * 0.84, design: .serif))
          .opacity(0.85).translating(phase).layoutPriority(1)
      }
    }.lineLimit(1).minimumScaleFactor(0.47).allowsTightening(true)
  }
}

private extension FlowerDraft {
  func signoff(_ size: CGFloat, _ phase: Double) -> some View {
    GiftSignoff(sender: sender, day: keepsake, language: language, phase: phase, size: size)
      .frame(height: 1.24 * size)
  }
}

private struct FabricPrint: View {
  let draft: FlowerDraft
  let back: Bool
  let unit: CGFloat
  let exporting: Bool
  let phase: Double
  private var style: FabricStyle { draft.fabric }
  private var cream: Color { Color(red: 1, green: 0.965, blue: 0.87) }
  private var ink: Color { style == .forest ? cream : Color(red: 0.17, green: 0.19, blue: 0.10) }

  private func cloth(_ color: Color, strength: Double = 0.42) -> some View {
    color.overlay {
      Image(decorative: Weave.tile, scale: 5 / unit)
        .resizable(resizingMode: .tile).blendMode(.overlay).opacity(strength)
    }.compositingGroup()
  }
  private var stitch: StrokeStyle {
    StrokeStyle(lineWidth: 1.15 * unit, lineCap: .round, dash: [4 * unit, 3.6 * unit])
  }
  private var border: some View {
    let shape = RoundedRectangle(cornerRadius: (style == .linen ? 21 : 8) * unit)
    return shape.strokeBorder(style.thread.opacity(0.94), style: stitch)
      .shadow(color: .black.opacity(0.34), radius: 0.45 * unit, y: 0.7 * unit)
      .padding((style == .linen ? 26 : 12) * unit)
  }
  private func hill(_ rising: Bool, _ color: Color) -> some View {
    let shape = EmbroideredHill(rising: rising)
    return cloth(color, strength: 0.66).clipShape(shape)
      .overlay { shape.stroke(cream.opacity(0.85), style: stitch).offset(y: 5 * unit).clipped() }
      .shadow(color: .black.opacity(0.26), radius: 2 * unit, y: -1 * unit)
      .frame(height: 46 * unit)
  }
  private var surface: some View {
    ZStack {
      cloth(style.cloth, strength: 0.62)
      if style == .linen {
        cloth(cream, strength: 0.26)
          .clipShape(RoundedRectangle(cornerRadius: 28 * unit))
          .shadow(color: .black.opacity(0.38), radius: 4 * unit, x: 1 * unit, y: 5 * unit)
          .padding(19 * unit)
      }
      LinearGradient(colors: [.white.opacity(0.13), .clear, .black.opacity(0.08)],
                     startPoint: .topLeading, endPoint: .bottomTrailing)
      if style == .linen || style == .forest { border }
      ornaments
    }
  }
  @ViewBuilder private func label(_ value: String) -> some View {
    if exporting { Text(value) } else { Text(value).translating(phase) }
  }
  private var leaf: some View {
    Image(uiImage: Resources.image("stitch-" + draft.plant.sku + ".png", exporting ? 2754 : 1920))
      .resizable().interpolation(.high).scaledToFit()
      .shadow(color: .white.opacity(0.8), radius: 0.45 * unit, x: -0.7 * unit, y: -1 * unit)
      .shadow(color: .black.opacity(0.38), radius: 1 * unit, x: 0.8 * unit, y: 1.6 * unit)
      .shadow(color: .black.opacity(0.26), radius: 4.5 * unit, x: 2.5 * unit, y: 6 * unit)
      .rotationEffect(.degrees(reversed ? 13 : -12))
  }
  private var u: CGFloat { unit }
  private var plant: Plant { draft.plant }
  private var reversed: Bool { style == .forest || style == .cross }
  private func face(_ size: CGFloat, strong: Bool = false) -> Font {
    let zh = strong ? "STSongti-SC-Bold" : "STSongti-SC-Regular"
    return .custom(draft.language == "zh" ? zh : (strong ? "Baskerville-SemiBoldItalic" : "Baskerville-Italic"), fixedSize: size * u)
  }
  private func petals(_ i: Int, _ span: CGFloat) -> some View {
    Image(uiImage: Resources.image("needle-\(i).png", exporting ? 1152 : 600))
      .resizable().interpolation(.high).frame(width: span * u, height: span * u)
      .shadow(color: .black.opacity(0.35), radius: 1.1 * u, y: 1.6 * u)
  }
  private var crosses: some View {
    Canvas { context, size in
      for i in 0..<20 {
        let x = size.width * (CGFloat(i) + 0.5) / 20
        var p = Path()
        for sign: CGFloat in [-1, 1] {
          p.move(to: CGPoint(x: x - 3.2 * u, y: (5 - sign * 3.2) * u))
          p.addLine(to: CGPoint(x: x + 3.2 * u, y: (5 + sign * 3.2) * u))
        }
        context.stroke(p, with: .color(i.isMultiple(of: 3) ? style.thread : ink),
                       style: StrokeStyle(lineWidth: 1.35 * u, lineCap: .round))
      }
    }.frame(height: 10 * u).padding(.horizontal, 12 * u)
      .shadow(color: .white.opacity(0.9), radius: 0.35 * u, y: 1 * u)
  }
  @ViewBuilder private var ornaments: some View {
    switch style {
    case .linen:
      petals(0, 124).position(x: 69 * u, y: 68 * u)
    case .forest:
      Image(uiImage: Resources.image("paper-light.png", 1600))
        .resizable().blendMode(.multiply).opacity(0.6)
      petals(1, 120).rotationEffect(.degrees(90)).position(x: 295 * u, y: 66 * u)
    case .hills:
      petals(2, 119).position(x: 64 * u, y: 66 * u)
      Circle().fill(Color(red: 0.93, green: 0.59, blue: 0.13))
        .overlay { Circle().strokeBorder(cream, style: stitch).padding(3 * u) }
        .frame(width: 33 * u, height: 33 * u).position(x: 313 * u, y: 40 * u)
      VStack(spacing: 0) {
        Spacer()
        ZStack(alignment: .bottom) {
          hill(false, Color(red: 0.67, green: 0.61, blue: 0.31))
          hill(true, Color(red: 0.30, green: 0.37, blue: 0.16))
        }
      }
    case .arch:
      let arch = UnevenRoundedRectangle(topLeadingRadius: 145 * u, bottomLeadingRadius: 9 * u,
                                        bottomTrailingRadius: 9 * u, topTrailingRadius: 145 * u)
      cloth(cream, strength: 0.32).clipShape(arch)
        .overlay { arch.strokeBorder(style.thread, style: stitch).padding(6 * u) }
        .shadow(color: .black.opacity(0.27), radius: 3 * u, y: 4 * u).padding(15 * u)
      petals(3, 119).position(x: 64 * u, y: 64 * u)
      petals(3, 104).rotationEffect(.degrees(90)).position(x: 303 * u, y: 57 * u)
    case .cross:
      VStack { crosses; Spacer(); crosses }.padding(.vertical, 10 * u)
      petals(4, 97).rotationEffect(.degrees(90)).position(x: 306 * u, y: 74 * u)
    }
  }
  private var header: some View {
    VStack(spacing: 5 * u) {
      StoryMark().frame(width: 76 * u, height: 19 * u)
      Text("BOTANICAL  •  " + plant.sku).tracking(1.45 * u)
        .font(.system(size: 7.6 * u, weight: .medium))
    }.position(x: 180 * u, y: 56 * u)
  }
  private var swatches: some View {
    HStack(spacing: 3 * u) {
      ForEach(plant.palette.indices, id: \.self) { i in
        Capsule().fill(Color(uiColor: plant.palette[i].uiColor))
          .overlay { Capsule().strokeBorder(ink.opacity(0.22), lineWidth: 0.45 * u) }
          .frame(width: 16 * u, height: 5 * u)
      }
    }
  }
  private var front: some View {
    ZStack {
      leaf.frame(width: 146 * u, height: 181 * u)
        .position(x: (reversed ? 261 : 99) * u, y: 182 * u)
      VStack(spacing: 5 * u) {
        label(draft.copy.name).font(face(19, strong: true))
          .lineLimit(3).minimumScaleFactor(0.56).frame(height: 53 * u, alignment: .bottom)
        swatches
        label(draft.copy.symbolism).font(face(23, strong: true))
          .lineLimit(2).minimumScaleFactor(0.54).frame(height: 38 * u)
        label(draft.textileBlessing).font(face(13)).lineSpacing(2 * u)
          .lineLimit(6).minimumScaleFactor(0.55).frame(height: 70 * u, alignment: .top)
      }.multilineTextAlignment(.center).frame(width: 135 * u, height: 182 * u)
        .position(x: (reversed ? 102 : 258) * u, y: 183 * u)
    }
  }
  private var note: some View {
    VStack(spacing: (draft.signed ? 4 : 6) * u) {
      VStack(spacing: 3 * u) {
        leaf.frame(width: 56 * u, height: (draft.signed ? 34 : 57) * u)
        label(draft.copy.name).font(face(17, strong: true))
          .lineLimit(1).minimumScaleFactor(0.48).frame(width: 232 * u, height: 21 * u)
        label(draft.copy.symbolism).font(face(13)).lineLimit(1).minimumScaleFactor(0.54)
          .frame(height: 16 * u)
        swatches
      }.frame(width: 252 * u, height: (draft.signed ? 85 : 108) * u)
      if !draft.cleanName.isEmpty {
        label(draft.text("致 ", "To ", "A ") + draft.cleanName).font(face(14, strong: true))
          .lineLimit(1).minimumScaleFactor(0.5)
      }
      label(String(draft.cleanNote.prefix(FlowerDraft.limit)))
        .font(face(16)).lineSpacing(1.4 * u).minimumScaleFactor(0.4)
        .multilineTextAlignment(.center).frame(maxHeight: .infinity)
      if draft.signed { draft.signoff(12 * u, phase).padding(.bottom, 5 * u) }
    }.animation(exporting ? nil : .smooth(duration: 0.28), value: !draft.cleanName.isEmpty)
      .frame(width: 252 * u, height: 193 * u).position(x: 180 * u, y: 174 * u)
  }
  private var footer: some View {
    HStack(spacing: 6 * u) {
      VStack(alignment: .leading, spacing: 4 * u) {
        label(plant.genus)
          .font(face(13, strong: true)).lineLimit(1).minimumScaleFactor(0.75)
        Text("MADE IN ITALY").tracking(1.6 * u).font(.system(size: 8 * u, weight: .medium))
      }
      Spacer(minLength: 0)
      if draft.code, let qr = StudioCode.image(.textile, instagram: draft.instagram) {
        Image(uiImage: qr).renderingMode(.template).resizable().interpolation(.high)
          .foregroundStyle(ink).frame(width: 48 * u, height: 48 * u)
      }
    }.frame(width: 264 * u, height: 48 * u).position(x: 180 * u, y: (style == .hills ? 291 : 304) * u)
  }
  var body: some View {
    ZStack {
      surface
      header
      if back { note } else { front }
      footer
    }.frame(width: 360 * u, height: 360 * u)
      .foregroundStyle(ink).clipped().environment(\.colorScheme, .light)
  }
}

// Only the embroidery redraws during stitching. Each replacement owns its clock,
// so an outgoing layer cannot reset the next one or change a shared image.
private struct InitialTrim: EnvironmentKey {
  static let defaultValue: PaperTrim? = nil
}
private extension EnvironmentValues {
  var initialCardTrim: PaperTrim? {
    get { self[InitialTrim.self] }
    set { self[InitialTrim.self] = newValue }
  }
}
private struct ThreadPass: View {
  let trim: PaperTrim
  let u: CGFloat
  let exporting: Bool
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var complete = false
  @Environment(\.initialCardTrim) private var initial
  var body: some View {
    StitchedBorder(trim: trim, u: u, exporting: exporting,
                   time: exporting || reduce || complete || initial == trim ? 1 : 0)
      .onAppear {
        if initial == trim { complete = true; return }
        guard !exporting, !reduce, !complete else { return }
        withAnimation(.linear(duration: StitchProgress.duration)) { complete = true }
      }
  }
}

private struct StitchedBorder: View, Animatable {
  let trim: PaperTrim
  let u: CGFloat
  let exporting: Bool
  var time: CGFloat
  var animatableData: CGFloat {
    get { time }
    set { time = newValue }
  }
  private var width: CGFloat { 260 * u }
  private var height: CGFloat { 416 * u }
  private var olive: Color { Color(red: 0.44, green: 0.43, blue: 0.24) }
  private var thread: Color {
    [olive, Color(red: 0.63, green: 0.46, blue: 0.19),
     Color(red: 0.33, green: 0.42, blue: 0.24)][trim.thread]
  }
  private func frameLine(_ inset: CGFloat, _ radius: CGFloat) -> Path {
    let a = inset * u, r = radius * u, b = width - a, c = height - a
    var p = Path()
    p.move(to: CGPoint(x: a + r, y: a))
    p.addLine(to: CGPoint(x: b - r, y: a))
    p.addQuadCurve(to: CGPoint(x: b, y: a + r), control: CGPoint(x: b - r, y: a + r))
    p.addLine(to: CGPoint(x: b, y: c - r))
    p.addQuadCurve(to: CGPoint(x: b - r, y: c), control: CGPoint(x: b - r, y: c - r))
    p.addLine(to: CGPoint(x: a + r, y: c))
    p.addQuadCurve(to: CGPoint(x: a, y: c - r), control: CGPoint(x: a + r, y: c - r))
    p.addLine(to: CGPoint(x: a, y: a + r))
    p.addQuadCurve(to: CGPoint(x: a + r, y: a), control: CGPoint(x: a + r, y: a + r))
    return p
  }
  private var progress: StitchProgress { StitchProgress(time) }
  private var edging: some View {
    ZStack {
      frameLine(11, 12).trimmedPath(from: 0, to: progress.outer)
        .stroke(thread, style: StrokeStyle(lineWidth: 0.95 * u, lineCap: .round))
        .shadow(color: .white, radius: 0.4 * u, y: 0.85 * u)
      frameLine(15, 10).trimmedPath(from: 0, to: progress.inner)
        .stroke(thread, style: StrokeStyle(lineWidth: 0.65 * u, lineCap: .round,
                                           dash: [trim.dash * u, 2 * u]))
    }
  }
  private func bloom(_ index: Int, size: CGFloat, amount: CGFloat, fromStem: Bool) -> some View {
    // The lower spray is rotated below. Its long stem meets the descending thread first.
    let radius = size * u * (1.62 * amount + 0.001)
    return Image(uiImage: Resources.image("paper-bloom-\(index).png", exporting ? 960 : 520))
      .resizable().interpolation(.high).scaledToFit()
      .frame(width: size * u, height: size * u)
      .mask {
        RadialGradient(colors: [.white, .clear], center: fromStem ? .bottomLeading : .topLeading,
                       startRadius: radius * 0.89, endRadius: radius)
      }
      .opacity(amount == 0 ? 0 : 1)
      .shadow(color: .black.opacity(0.33), radius: 0.52 * u, x: 0.35 * u, y: 0.8 * u)
      .shadow(color: .brown.opacity(0.36), radius: 1.55 * u, x: 1 * u, y: 2 * u)
  }
  var body: some View {
    ZStack {
      edging
      bloom(trim.upper, size: trim.size, amount: progress.upper, fromStem: false)
        .position(x: (trim.size / 2 + 5) * u, y: (trim.size / 2 + 5) * u)
      bloom(trim.lower, size: 89, amount: progress.lower, fromStem: true)
        .rotationEffect(.degrees(180))
        .position(x: width - 48 * u, y: height - 109 * u)
    }
  }
}

// Keep the paper treatment out of the album and the textile collection.
private struct PaperLeafTone: ViewModifier {
  let sku: String
  func body(content: Content) -> some View {
    switch sku {
    case "ANA15":
      content.brightness(0.036).saturation(1.06)
    case "ANA09", "ANA17", "BEC10":
      content.brightness(0.018)
    case "CAB02", "CAB14", "ALA04", "BEB13":
      content.brightness(-0.02).saturation(1.05)
    default:
      content
    }
  }
}

private struct PaperPrint: View {
  let draft: FlowerDraft
  let back: Bool
  let unit: CGFloat
  let format: CGFloat
  let exporting: Bool
  let phase: Double

  private var plant: Plant { draft.plant }
  private var archive: Bool { draft.paper == .archive }
  private var specimen: Bool { draft.paper == .specimen }
  private var ink: Color { Color(red: 0.095, green: 0.215, blue: 0.145) }
  private var olive: Color { Color(red: 0.44, green: 0.43, blue: 0.24) }
  private var stock: Color { Color(red: 0.99, green: 0.955, blue: 0.923) }
  private var u: CGFloat { unit * 360 / 260 }
  private var width: CGFloat { 260 * u }
  private var height: CGFloat { 416 * u }
  private var rule: some View { ink.opacity(0.52).frame(height: 0.52 * u) }
  private var texture: some View {
    Image(uiImage: Resources.image("paper-light.png", 1600)).resizable().interpolation(.high)
  }
  private func type(_ size: CGFloat) -> Font {
    let face = size >= 12.5 ? "STSongti-SC-Bold" : "STSongti-SC-Regular"
    return .custom(draft.language == "zh" ? face : "Baskerville", fixedSize: size * u)
  }
  @ViewBuilder private func label(_ value: String) -> some View {
    if exporting { Text(value) } else { Text(value).translating(phase) }
  }
  private var heading: some View {
    StoryMark().frame(width: 78 * u, height: 19 * u).frame(maxWidth: .infinity)
  }
  private var footer: some View {
    HStack(spacing: 5 * u) {
      VStack(alignment: .leading, spacing: 3 * u) {
        label(back ? "Tatata Studio" : draft.copy.name).font(type(13)).tracking(0.7 * u)
          .lineLimit(1).minimumScaleFactor(0.54)
        Text(back ? "PLANTS   /   LIFE   /   GIFTS" : plant.sku + "   /   TATATA STUDIO")
          .tracking(1.1 * u).font(.system(size: 7.2 * u))
      }
      Spacer(minLength: 0)
      if draft.code, let qr = StudioCode.image(draft.collection, instagram: draft.instagram) {
        Image(uiImage: qr).renderingMode(.template).resizable().interpolation(.high).foregroundStyle(ink).frame(width: 42 * u, height: 42 * u)
      }
    }.frame(height: 42 * u)
  }
  private var illustration: some View {
    ZStack {
      if archive { Circle().fill(olive.opacity(0.14)) }
      Image(uiImage: Resources.image("paper-leaf/" + plant.sku, exporting ? 1920 : 960))
        .resizable().interpolation(.high).scaledToFit()
        .modifier(PaperLeafTone(sku: plant.sku))
        .shadow(color: .black.opacity(0.23), radius: 0.7 * u, x: 0.6 * u, y: 1.4 * u)
        .shadow(color: .brown.opacity(0.15), radius: 2 * u, x: 2 * u, y: 4 * u)
        .padding(archive ? 10 * u : 0)
    }
  }
  private var meaning: some View {
    VStack(spacing: 5 * u) {
      label(draft.copy.symbolism).font(type(specimen ? 21 : 28)).tracking(2 * u)
        .lineLimit(1).minimumScaleFactor(0.36)
      HStack(spacing: 5 * u) {
        ForEach(Array(plant.palette.prefix(3).indices), id: \.self) { i in
          let rgb = plant.palette[i].rgb
          Capsule().fill(Color(red: Double(rgb >> 16 & 255) / 255,
                               green: Double(rgb >> 8 & 255) / 255,
                               blue: Double(rgb & 255) / 255))
            .frame(width: 19 * u, height: 4 * u)
        }
      }
    }
  }
  private var blessing: some View {
    let message = draft.paperBlessing
    return label(message).font(type(specimen ? 11.6 : 12.4))
      .tracking((specimen ? 0.35 : 1.05) * u).lineSpacing((specimen ? 2 : 1.6) * u)
      .multilineTextAlignment(.center).lineLimit(5).minimumScaleFactor(0.54)
  }
  private func entry(_ title: String, _ detail: String) -> some View {
    VStack(spacing: 0) {
      rule
      HStack {
        label(title).font(.system(size: 8 * u, weight: .medium))
        Spacer(minLength: 6 * u)
        label(detail).font(type(11))
      }.padding(.trailing, draft.decorated ? 10 * u : 0).lineLimit(1).minimumScaleFactor(0.52).frame(height: 22 * u)
    }
  }
  private var records: some View {
    VStack(spacing: 0) {
      entry(draft.text("编号   SKU", "NUMBER", "CODICE"), plant.sku)
      entry(draft.text("叶片   LEAVES", "LEAVES", "FOGLIE"), String(plant.leafCount))
      entry(draft.text("系列   COLLECTION", "COLLECTION", "COLLEZIONE"), plant.collection)
      rule
    }
  }
  private var front: some View {
    VStack(spacing: 0) {
      if specimen {
        rule
        HStack(spacing: 10 * u) {
          illustration.frame(width: 96 * u, height: 160 * u)
          ink.opacity(0.4).frame(width: 0.5 * u)
          VStack(spacing: 10 * u) { meaning; blessing }
        }.padding(.vertical, 12 * u)
        records
      } else {
        illustration.frame(height: 145 * u).padding(.top, 14 * u)
        meaning.frame(height: 57 * u)
        blessing.frame(height: 70 * u)
        Spacer(minLength: 0)
      }
    }
  }
  private var reverse: some View {
    VStack(alignment: .leading, spacing: 0) {
      rule
      label(draft.copy.name).font(type(21)).lineLimit(1).minimumScaleFactor(0.48)
        .frame(height: 42 * u)
      label(draft.language == "zh" ? plant.copy("en").name.uppercased() : plant.family.uppercased()).tracking(1.3 * u)
        .font(.system(size: 7.8 * u)).lineLimit(1).minimumScaleFactor(0.56)
        .padding(.bottom, 12 * u)
      label(draft.copy.introduction).font(type(10.5)).tracking(0.42 * u).lineSpacing(2.4 * u).lineLimit(5).minimumScaleFactor(0.5)
        .frame(height: (draft.signed ? 60 : 77) * u, alignment: .topLeading)
      records
      Spacer(minLength: 6 * u)
      VStack(alignment: .leading, spacing: 5 * u) {
        label(draft.cleanName.isEmpty ? draft.copy.symbolism : draft.cleanName)
          .font(type(13)).lineLimit(1).minimumScaleFactor(0.52)
        label(String(draft.cleanNote.prefix(FlowerDraft.limit)))
          .font(type(11)).lineSpacing(2.6 * u).lineLimit(9).minimumScaleFactor(0.4)
        if draft.signed {
          draft.signoff(9.5 * u, phase).frame(maxWidth: .infinity, alignment: .trailing)
        }
      }.padding(8 * u).padding(.trailing, draft.decorated ? 12 * u : 0)
        .frame(maxWidth: .infinity, maxHeight: (draft.signed ? 98 : 81) * u, alignment: .leading)
        .background(olive.opacity(0.105), in: RoundedRectangle(cornerRadius: 6 * u))
        .layoutPriority(1)
      Spacer(minLength: 6 * u)
    }
  }
  private var board: some View {
    let edge = RoundedRectangle(cornerRadius: 15 * u, style: .continuous)
    return ZStack {
      edge.fill(Color(red: 0.73, green: 0.65, blue: 0.54)).offset(y: 3.2 * u)
        .shadow(color: .black.opacity(0.28), radius: 2.2 * u, x: 0.8 * u, y: 2.6 * u)
        .shadow(color: Color(red: 0.24, green: 0.17, blue: 0.09).opacity(0.46),
                radius: 8.5 * u, x: 5 * u, y: 11 * u)
      ForEach(0..<4, id: \.self) { layer in
        edge.fill(Color(red: 0.92, green: 0.865, blue: 0.79))
          .overlay { edge.strokeBorder(.brown.opacity(0.46), lineWidth: 0.28 * u) }
          .offset(y: CGFloat(4 - layer) * 0.72 * u)
      }
    }
  }
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 15 * u, style: .continuous)
    ZStack {

      ZStack {
        stock.overlay {
          texture.scaleEffect(1.38, anchor: UnitPoint(x: 0.22, y: 0.8))
            .saturation(0.45).contrast(1.04).opacity(0.72)
        }
        LinearGradient(colors: [.white.opacity(0.16), .clear, .brown.opacity(0.052)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
        if !draft.decorated {
          RoundedRectangle(cornerRadius: 9 * u)
            .strokeBorder(ink.opacity(0.32), lineWidth: 0.55 * u).padding(10 * u)
        }
        VStack(spacing: 7 * u) {
          heading
          if back { reverse } else { front }
          rule
          footer
        }.padding(.horizontal, 26 * u).padding(.top, 28 * u).padding(.bottom, 20 * u)
      }.frame(width: width, height: height)
        // Clip the paper, edge and thread in one pass at print resolution.
        .overlay { shape.strokeBorder(.white.opacity(0.9), lineWidth: 1 * u) }
        .overlay {
          if draft.decorated {
            ThreadPass(trim: draft.trim, u: u, exporting: exporting)
              .id(draft.trim)
              .transition(.opacity)
              .allowsHitTesting(false).accessibilityHidden(true)
          }
        }
        .clipShape(shape)
        .background { if !exporting { board } }
    }.frame(width: width, height: height)
      .foregroundStyle(ink).environment(\.colorScheme, .light)
  }
}

// Work in 360-point design units, laying out type and strokes at display
// size. Export keeps the original design dimensions and a 6x renderer.
struct FlowerPrint: View {
  let draft: FlowerDraft
  let back: Bool
  private var plant: Plant { draft.plant }
  private var copy: Message { draft.copy }
  var unit: CGFloat = 1
  var format: CGFloat = 0
  private func metric(_ compact: CGFloat, _ portrait: CGFloat) -> CGFloat {
    (compact + (portrait - compact) * format) * unit
  }
  var exporting = false
  var phase = 0.0
  @ViewBuilder private func lettering(_ string: String) -> some View {
    if exporting { Text(string) } else { Text(string).translating(phase) }
  }
  private var style: FlowerStyle { draft.style }
  private var ink: Color {
    switch style {
    case .moon: return Color(red: 1, green: 0.94, blue: 0.77)
    case .post: return Color(red: 0.43, green: 0.16, blue: 0.09)
    case .garden: return Color(red: 0.10, green: 0.21, blue: 0.16)
    case .sunrise: return Color(red: 0.29, green: 0.10, blue: 0.19)
    case .classic: return Tone.ink
    }
  }
  private var leaf: Image {
    Image(uiImage: Resources.image("leaf-" + plant.sku + ".png", exporting ? 2754 : 1920))
  }
  private var signature: some View {
    StoryMark().frame(width: 88 * unit, height: 23 * unit).frame(maxWidth: .infinity)
  }
  private var foot: some View {
    HStack(spacing: 10 * unit) {
      // Fit once in a fixed column. Only the transform varies during a
      // format change, so the two-line fit cannot switch at pixel boundaries.
      let column: CGFloat = draft.code ? 228 : 286
      let density: CGFloat = exporting ? 1 : 2
      VStack(alignment: .leading, spacing: 4 * density) {
        lettering(copy.name).font(Tone.title(15 * density)).lineLimit(2).minimumScaleFactor(0.8)
        Text(plant.sku + "   /   TATATA STUDIO").tracking(1.3 * density)
          .font(.system(size: 9 * density, weight: .semibold)).opacity(0.76)
      }.multilineTextAlignment(.leading)
        .frame(width: column * density, height: 54 * density, alignment: .leading)
        .scaleEffect(unit / density, anchor: .leading)
        .frame(width: column * unit, height: 54 * unit, alignment: .leading)
      Spacer(minLength: 0)
      if draft.code, let qr = StudioCode.image(draft.collection, instagram: draft.instagram) {
        Image(uiImage: qr).renderingMode(.template).resizable().interpolation(.high).foregroundStyle(ink).frame(width: 48 * unit, height: 48 * unit)
      }
    }.frame(height: 54 * unit)
  }
  private var illustration: some View {
    leaf.resizable().interpolation(.high).scaledToFit()
  }
  private var swatches: some View {
    HStack(spacing: 4 * unit) {
      ForEach(plant.palette.indices, id: \.self) { i in
        Capsule().fill(Color(uiColor: plant.palette[i].uiColor))
          .frame(width: 15 * unit, height: 4 * unit)
      }
    }
  }
  @ViewBuilder private var stationery: some View {
    switch style {
    case .classic:
      Tone.paper
      if let color = plant.palette.first {
        Color(uiColor: color.uiColor).opacity(back ? 0.035 : 0.085)
      }
    case .moon:
      LinearGradient(colors: [Color(red: 0.045, green: 0.115, blue: 0.17), Tone.ink],
                     startPoint: .topLeading, endPoint: .bottomTrailing)
    case .post:
      Color(red: 1, green: 0.95, blue: 0.84)
      VStack {
        ForEach(0..<2, id: \.self) { i in
          HStack(spacing: 8 * unit) {
            ForEach(0..<23, id: \.self) { n in
              Rectangle().fill(n.isMultiple(of: 2) ? Color(red: 0.78, green: 0.26, blue: 0.19) : Tone.ink)
                .frame(width: 8 * unit, height: 6 * unit).rotationEffect(.degrees(-28))
            }
          }
          if i == 0 { Spacer() }
        }
      }
    case .garden:
      Color(red: 0.87, green: 0.91, blue: 0.78)
      Rectangle().strokeBorder(ink.opacity(0.55), lineWidth: 0.65 * unit).padding(14 * unit)
      Rectangle().strokeBorder(ink.opacity(0.26), lineWidth: 0.65 * unit).padding(18 * unit)
    case .sunrise:
      LinearGradient(colors: [Color(red: 1, green: 0.79, blue: 0.68),
                              Color(red: 1, green: 0.93, blue: 0.80),
                              Color(red: 0.94, green: 0.80, blue: 0.82)],
                     startPoint: .topLeading, endPoint: .bottomTrailing)
    }
  }
  @ViewBuilder private var artwork: some View {
    switch style {
    case .classic:
      illustration
    case .moon:
      illustration.rotationEffect(.degrees(-12))
    case .post:
      ZStack {
        Rectangle().fill(Tone.paper)
        Rectangle().strokeBorder(ink.opacity(0.48), style: StrokeStyle(lineWidth: 1.4 * unit, dash: [2 * unit, 3 * unit])).padding(4 * unit)
        illustration.padding(8 * unit)
        Circle().stroke(ink.opacity(0.66), lineWidth: 1 * unit)
          .overlay { Text("MILANO").font(.system(size: 7 * unit, weight: .bold)).tracking(0.6 * unit) }
          .frame(width: 47 * unit, height: 47 * unit).rotationEffect(.degrees(-12))
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 28 * unit, y: 1 * unit)
      }.aspectRatio(0.85, contentMode: .fit).rotationEffect(.degrees(5))
    case .garden:
      GeometryReader { geo in
        let group = GardenLeaf.group(for: plant)
        let span = min(geo.size.width, geo.size.height * 1.18)
        ZStack {
          ForEach(group.indices, id: \.self) { i in
            let pose = group[i]
            illustration.frame(width: span * pose.width)
              .scaleEffect(x: pose.mirrored ? -1 : 1, y: 1)
              .rotationEffect(.degrees(pose.angle))
              .shadow(color: .black.opacity(i == group.count - 1 ? 0.24 : 0.12),
                      radius: span * 0.014, y: span * 0.015)
              .offset(x: span * pose.x, y: span * pose.y)
          }
        }.frame(width: geo.size.width, height: geo.size.height)
      }.frame(maxWidth: 292 * unit)
    case .sunrise:
      illustration.rotationEffect(.degrees(14)).padding(3 * unit)
    }
  }
  @ViewBuilder private func title(_ size: CGFloat) -> some View {
    let name = lettering(copy.symbolism).font(Tone.title(size)).lineLimit(1).minimumScaleFactor(0.6)
    if style == .post || style == .sunrise { name.italic() } else { name }
  }
  var body: some View {
    if draft.collection == .paper {
      PaperPrint(draft: draft, back: back, unit: unit, format: format, exporting: exporting, phase: phase)

    } else if draft.collection == .textile {
      FabricPrint(draft: draft, back: back, unit: unit, exporting: exporting, phase: phase)
        .clipShape(RoundedRectangle(cornerRadius: 14 * unit, style: .continuous))
    } else {
      flatPrint.clipShape(RoundedRectangle(cornerRadius: exporting ? 0 : 14 * unit))
    }
  }
  private var flatPrint: some View {
    VStack(spacing: 0) {
      signature
      if back {
        artwork.frame(height: draft.signed ? metric(98, 154) : metric(122, 178)).padding(.top, metric(17, 28))
        title(metric(28, 36))
        swatches.padding(.vertical, metric(7, 16))
        VStack(spacing: 6 * unit) {
          if !draft.cleanName.isEmpty {
            lettering(draft.text("致 ", "To ", "A ") + draft.cleanName)
              .font(.system(size: 16 * unit, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.55)
          }
          lettering(String(draft.cleanNote.prefix(FlowerDraft.limit))).font(Tone.title(21 * unit))
            .lineSpacing(3 * unit).minimumScaleFactor(0.46).allowsTightening(true)
          if draft.signed { draft.signoff(14 * unit, phase) }
        }.multilineTextAlignment(.center).frame(maxHeight: .infinity)
          .padding(.bottom, metric(7, 23))
      } else {
        if style == .garden || style == .sunrise {
          title(metric(38, 48)).padding(.top, metric(12, 36))
        }
        artwork.frame(maxHeight: .infinity).padding(.vertical, metric(9, 22))
        if style != .garden && style != .sunrise { title(metric(38, 48)) }
        swatches.padding(.top, 10 * unit).padding(.bottom, metric(20, 32))
      }
      Rectangle().frame(height: 0.6 * unit).opacity(0.3)
      foot.padding(.top, 6 * unit)
    }
    .padding(.horizontal, 32 * unit).padding(.top, 30 * unit).padding(.bottom, 22 * unit)
    .frame(width: 360 * unit, height: metric(FlowerDraft.shortHeight, FlowerDraft.tallHeight))
    .foregroundStyle(ink)
    .background { stationery }
    .overlay {
      if style == .classic || style == .moon {
        RoundedRectangle(cornerRadius: 9 * unit).inset(by: 12 * unit)
          .stroke(ink.opacity(0.42), style: StrokeStyle(lineWidth: 0.8 * unit, dash: style == .classic ? [3 * unit, 3 * unit] : []))
      }
    }
    .clipped()
    .environment(\.colorScheme, .light)
  }
  static func assets(_ draft: FlowerDraft) -> [(String, Int)] {
    let sku = draft.plant.sku
    var files: [(String, Int)] = []
    switch draft.collection {
    case .paper:
      files.append(("paper-light.png", 1600))
      if !draft.back { files.append(("paper-leaf/" + sku, 1920)) }
      if draft.decorated {
        for index in [draft.trim.upper, draft.trim.lower] {
          files.append(("paper-bloom-\(index).png", 960))
        }
      }
    case .textile:
      let needle: Int
      switch draft.fabric {
      case .linen: needle = 0
      case .forest: needle = 1; files.append(("paper-light.png", 1600))
      case .hills: needle = 2
      case .arch: needle = 3
      case .cross: needle = 4
      }
      files += [("needle-\(needle).png", 1152), ("stitch-" + sku + ".png", 2754)]
    case .flat:
      files.append(("leaf-" + sku + ".png", 2754))
    }
    return files
  }
  @MainActor static func render(_ draft: FlowerDraft, scale: CGFloat = FlowerDraft.scale) async -> UIImage? {
    guard draft.valid, !draft.code || StudioCode.image(draft.collection, instagram: draft.instagram) != nil else { return nil }
    return await Resources.render(assets(draft), scale: scale,
        size: CGSize(width: 360, height: draft.height), opaque: draft.collection == .flat) {
      FlowerPrint(draft: draft, back: draft.back, format: draft.tall ? 1 : 0, exporting: true)
    }
  }
}

// Both faces read the same presentation value. A second tap can reverse the
// turn immediately without displaying a mirrored label or two intersecting faces.
extension FlowerPrint: Equatable {
  static func == (lhs: Self, rhs: Self) -> Bool {
    let a = lhs.draft, b = rhs.draft
    guard lhs.back == rhs.back, lhs.unit == rhs.unit, lhs.format == rhs.format,
          lhs.phase == rhs.phase, lhs.exporting == rhs.exporting,
          a.plant.sku == b.plant.sku,
          a.collection == b.collection, a.designID == b.designID,
          a.decorated == b.decorated, a.trim == b.trim, a.code == b.code, a.instagram == b.instagram else { return false }
    // The hidden face can wait until the next flip to lay out new copy.
    // Always update it at the start of a turn, before it rotates into view.
    if !lhs.exporting, lhs.back != a.back, rhs.back != b.back { return true }
    guard a.back == b.back, a.language == b.language else { return false }
    return !lhs.back || (a.recipient == b.recipient && a.note == b.note && a.occasion == b.occasion &&
                         a.sender == b.sender && a.keepsake == b.keepsake)
  }
}

private struct FlowerTurn: ViewModifier, Animatable {
  var progress: Double
  let back: Bool
  let reduce: Bool
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  func body(content: Content) -> some View {
    let t = min(1, max(0, progress))
    let visible = back ? t : 1 - t
    content
      .opacity(reduce ? visible : (back == (t >= 0.5) ? 1 : 0))
      .rotation3DEffect(.degrees(reduce ? 0 : (progress - (back ? 1 : 0)) * 180),
                        axis: (x: 0, y: 1, z: 0), perspective: 0.38)
      .scaleEffect(reduce ? 1 : 1 - 0.055 * sin(.pi * t))
  }
}

// Keep each live paper face separate. Core Animation can finish a turn
// while UIKit is synchronously attaching the first iPad keyboard.
private struct TabletPaperTurn: UIViewControllerRepresentable {
  let input: FlowerEditor.Input
  let draft: FlowerDraft
  let unit: CGFloat
  let phase: Double
  let ready: Bool

  struct Face: View {
    let print: FlowerPrint
    let trim: PaperTrim?
    let motion: Animation?
    var body: some View {
      print.equatable()
        .environment(\.initialCardTrim, trim)
        .animation(motion, value: print.phase)
        .animation(motion, value: print.draft.trim)
        .animation(motion, value: print.draft.decorated)
        .environment(\.colorScheme, .light)
    }
  }

  final class Deck: UIViewController {
    private var faces: [UIHostingController<Face>] = []
    private var back: Bool?
    private var lastWidth: CGFloat = 0
    private var scheduledIntro: CFTimeInterval?
    var introQueued: Bool {
      scheduledIntro != nil && faces.count == 2 && faces.allSatisfy {
        $0.view.window != nil && $0.view.layer.animation(forKey: "intro") != nil
      }
    }

    override func loadView() {
      let surface = UIView()
      surface.backgroundColor = .clear
      surface.isUserInteractionEnabled = false
      surface.accessibilityElementsHidden = true
      view = surface
    }
    override func viewDidLayoutSubviews() {
      super.viewDidLayoutSubviews()
      let size = view.bounds.size
      guard size.width > 0 else { return }
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      for (index, child) in faces.enumerated() {
        child.view.bounds = CGRect(origin: .zero, size: size)
        child.view.center = CGPoint(x: size.width / 2, y: size.height / 2)
        if lastWidth != size.width {
          child.view.layer.transform = pose(back == true ? 1 : 0, index)
        }
      }
      lastWidth = size.width
      CATransaction.commit()
    }

    private func pose(_ t: CGFloat, _ index: Int) -> CATransform3D {
      var camera = CATransform3DIdentity
      camera.m34 = -0.38 / max(view.bounds.width, 1)
      let turn = CATransform3DRotate(camera, (t - CGFloat(index)) * .pi, 0, 1, 0)
      let scale = 1 - 0.055 * sin(.pi * t)
      return CATransform3DScale(turn, scale, scale, scale)
    }

    private func rotation(from start: CGFloat, to target: CGFloat, face: Int) -> CAKeyframeAnimation {
      let animation = CAKeyframeAnimation(keyPath: "transform")
      animation.values = (0...60).map { frame in
        NSValue(caTransform3D: pose(start + (target - start) * CGFloat(frame) / 60, face))
      }
      animation.duration = 0.86 * Double(sqrt(abs(target - start)))
      animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.31, 0.04, 0.22, 1)
      return animation
    }

    // Send both faces to the render server before the optional synchronous
    // UIKit query. The logical face stays unchanged until the usual deadline.
    func scheduleIntro(at time: CFTimeInterval) {
      let now = CACurrentMediaTime()
      guard back == false, faces.count == 2, scheduledIntro == nil,
            view.window != nil, lastWidth > 0, time - now > 0.09,
            !UIAccessibility.isReduceMotionEnabled else { return }
      scheduledIntro = time
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      for (index, child) in faces.enumerated() {
        let layer = child.view.layer
        let move = rotation(from: 0, to: 1, face: index)
        move.beginTime = layer.convertTime(time, from: nil)
        move.fillMode = .forwards
        move.isRemovedOnCompletion = false
        layer.add(move, forKey: "intro")
      }
      CATransaction.commit()
      if PageSample.enabled { print("CardIntroArmed", now, time) }
    }

    private func liveTurn() -> CGFloat? {
      guard let front = faces.first?.view.layer,
            front.animation(forKey: "turn") != nil || front.animation(forKey: "intro") != nil,
            let matrix = front.presentation()?.transform else { return nil }
      return min(1, max(0, atan2(abs(matrix.m13), matrix.m11) / .pi))
    }

    func cancelIntro() {
      guard let scheduledIntro else { return }
      let progress = CACurrentMediaTime() >= scheduledIntro ? liveTurn() ?? 0 : 0
      self.scheduledIntro = nil
      // Input can arrive while the render server is already turning the
      // card and UIKit has not yet returned control to SwiftUI.
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      for (index, child) in faces.enumerated() {
        let layer = child.view.layer
        layer.removeAnimation(forKey: "intro")
        if progress > 0.001, view.window != nil, !UIAccessibility.isReduceMotionEnabled {
          layer.add(rotation(from: progress, to: 0, face: index), forKey: "turn")
        }
      }
      CATransaction.commit()
    }

    func display(_ card: TabletPaperTurn, motion: Animation?) {
      let target: CGFloat = card.draft.back ? 1 : 0
      let previous: CGFloat = back == true ? 1 : 0
      let turning = back != nil && previous != target
      let planned = turning && target == 1 ? scheduledIntro : nil
      // An adopted animation retains its original time origin. A manual
      // reversal instead starts at the angle already visible on screen.
      let start = turning && planned == nil ? liveTurn() ?? previous : previous
      if let planned, PageSample.enabled {
        let angle = faces.first?.view.layer.presentation()?.transform
        let progress = angle.map { atan2(abs($0.m13), $0.m11) / .pi } ?? 0
        print("CardIntroAdopted", CACurrentMediaTime(), planned, Double(progress))
      }
      if turning { scheduledIntro = nil }
      back = card.draft.back
      let count = card.ready || card.draft.back ? 2 : 1
      for index in 0..<count {
        let side = index == 1
        let paper = FlowerPrint(draft: card.draft, back: side, unit: card.unit,
                                phase: side == card.draft.back ? card.phase : 0)
        let face = Face(print: paper, trim: card.ready ? nil : card.draft.trim, motion: motion)
        let inserted = faces.count == index
        if inserted {
          let host = UIHostingController(rootView: face)
          host.safeAreaRegions = []
          addChild(host)
          host.view.backgroundColor = .clear
          host.view.layer.isDoubleSided = false
          view.addSubview(host.view)
          host.didMove(toParent: self)
          faces.append(host)
          view.setNeedsLayout()
        } else if faces[index].rootView.print != paper || faces[index].rootView.trim != face.trim {
          faces[index].rootView = face
        }
        guard turning || inserted else { continue }
        let layer = faces[index].view.layer
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.removeAnimation(forKey: "intro")
        layer.removeAnimation(forKey: "turn")
        layer.transform = pose(target, index)
        if turning, view.window != nil, abs(target - start) > 0.001 {
          let animation = rotation(from: start, to: target, face: index)
          // Continue at the scheduled time. A late state update must not
          // replay frame zero, even if the whole rotation already elapsed.
          if let planned { animation.beginTime = layer.convertTime(planned, from: nil) }
          if planned.map({ CACurrentMediaTime() - $0 < animation.duration }) ?? true {
            layer.add(animation, forKey: "turn")
          }
        }
        CATransaction.commit()
      }
      if turning, PageSample.enabled { print("TabletPaperTurn", start, target, faces.count) }
    }
  }

  func makeUIViewController(context: Context) -> Deck { Deck() }
  func updateUIViewController(_ deck: Deck, context: Context) {
    input.deck = deck
    deck.display(self, motion: context.transaction.animation)
  }
}

// Animate the two fitted rectangles together, even when one is limited by
// width and the other by height. Both faces share one interruptible timeline.
private struct FlowerCanvas: View, Animatable {
  let input: FlowerEditor.Input
  let draft: FlowerDraft
  let bounds: CGSize
  let ready: Bool
  let phase: Double
  let reduce: Bool
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }
  var body: some View {
    let t = min(1, max(0, progress))
    let short = min(bounds.width / 360, bounds.height / FlowerDraft.shortHeight)
    let tall = min(bounds.width / 360, bounds.height / FlowerDraft.tallHeight)
    let paper = min(bounds.width / 360, bounds.height / 576)
    let square = min(bounds.width, bounds.height) / 360
    let unit = draft.collection == .paper ? paper : (draft.collection == .textile ? square : short * (1 - t) + tall * t)
    let format = tall * t / unit
    let shape = RoundedRectangle(cornerRadius: 14 * unit)
    if UIDevice.current.userInterfaceIdiom == .pad && draft.collection == .paper && !reduce {
      TabletPaperTurn(input: input, draft: draft, unit: unit, phase: phase, ready: ready)
        .frame(width: 360 * unit, height: 576 * unit)
        .id(draft.designID)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .allowsHitTesting(false)
    } else {
      ZStack {
        ForEach(ready || draft.back ? [false, true] : [false], id: \.self) { side in
          FlowerPrint(draft: draft, back: side, unit: unit, format: format, phase: side == draft.back ? phase : 0)
            .equatable()
            .background {
              if draft.collection != .paper {
                shape.fill(Tone.paper).shadow(color: Tone.ink.opacity(0.14), radius: 14 * unit, y: 9 * unit)
              }
            }
            .id(draft.designID).transition(reduce ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            .modifier(FlowerTurn(progress: draft.back ? 1 : 0, back: side, reduce: reduce))
            .accessibilityHidden(side != draft.back)
        }
      }
    }
  }
}

// The desk belongs to the editor and review, never to the printable face.
// Keep the three surfaces mounted. A new selection retargets the two
// weights at their current presentation values, even during a reversal.
struct CardDesk: View {
  let surface: DeskSurface
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    DeskBlend(animatableData: .init(surface == .loom ? 1 : 0, surface == .cotton ? 1 : 0),
              reduced: reduce, paper: Resources.image("paper-light.png", 1600))
      .animation(reduce ? .easeInOut(duration: 0.19) :
        .timingCurve(0.32, 0.05, 0.22, 1, duration: 0.76), value: surface)
      .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
  }
}

struct DeskBlend: View, Animatable {
  var animatableData: AnimatablePair<Double, Double>
  let reduced: Bool
  let paper: UIImage

  private func texture(loom: Bool) -> some View {
    ZStack {
      loom ? Color(red: 0.88, green: 0.89, blue: 0.79) : Color(red: 0.95, green: 0.91, blue: 0.85)
      Image(uiImage: paper).resizable().interpolation(.high).saturation(0.42)
        .opacity(loom ? 0.35 : 0.86)
      if loom {
        Image(decorative: Weave.tile, scale: 4)
          .resizable(resizingMode: .tile).blendMode(.overlay).opacity(0.36)
      }
      LinearGradient(colors: [.white.opacity(0.2), .clear, .brown.opacity(0.07)],
                     startPoint: .topLeading, endPoint: .bottomTrailing)
    }.compositingGroup()
  }

  var body: some View {
    let linen = min(1, max(0, animatableData.first))
    let leaves = min(1 - linen, max(0, animatableData.second))
    // Linen is drawn over leaves. Compensate for the area it covers so
    // switching between the textures never reveals the ivory underneath.
    let _ = DeskTrace.observe?(linen, leaves)
    let lower = linen < 1 ? leaves / (1 - linen) : 0
    ZStack {
      Tone.paper
      texture(loom: false)
        .scaleEffect(reduced ? 1 : 1 + (1 - leaves) * 0.036, anchor: .topTrailing)
        .opacity(lower)
      texture(loom: true).opacity(linen)
    }.clipped().transaction { $0.animation = nil }
  }
}


// Opt-in transition samples from the editor, without recording card text.
@MainActor private enum DeskTrace {
  static var observe: ((Double, Double) -> Void)?
}

// Keep typing local to the two fields, the printed face and validation.
// Read the same live values for export, including the final committed edit.
@MainActor @Observable private final class CardWriting {
  var recipient = "" { didSet { schedulePreview() } }
  var note: String? { didSet { schedulePreview() } }
  private(set) var displayed = Input()
  struct Input: Equatable {
    var recipient = ""
    var note: String?
  }
  @ObservationIgnored private var updating = false
  // Bound the number of full reverse-face layouts during a burst of input.
  // The actual field, validation and export snapshot always read live input.
  private func schedulePreview() {
    guard !updating else { return }
    updating = true
    Task { @MainActor [weak self] in
      try? await Task.sleep(for: .milliseconds(100))
      guard let self else { return }
      self.displayed = Input(recipient: self.recipient, note: self.note)
      self.updating = false
    }
  }
  func restore(_ draft: FlowerDraft) {
    recipient = draft.recipient
    note = draft.note
    displayed = Input(recipient: recipient, note: note)
  }
  func applying(to base: FlowerDraft, preview: Bool = false) -> FlowerDraft {
    let input = preview ? displayed : Input(recipient: recipient, note: note)
    var copy = base
    copy.recipient = input.recipient
    copy.note = input.note
    return copy
  }
}

private struct WrittenCard<Content: View>: View {
  let base: FlowerDraft
  let writing: CardWriting
  var preview = false
  @ViewBuilder let content: (FlowerDraft) -> Content
  var body: some View { content(writing.applying(to: base, preview: preview)) }
}

// The phase changes twice per selection. Subscribe at the label, not at
// the editor's scroll view, keyboard accessory or background.
@MainActor @Observable final class CardLanguage {
  var progress = 0.0
  var pending: String?
  var generation = 0
  func change(to language: String, from current: String, reduce: Bool,
              apply: @escaping (String) -> Void) {
    let phase = self
    guard language != (phase.pending ?? current) else { return }
    if language == current {
      phase.generation += 1
      phase.pending = nil
      withAnimation(.easeOut(duration: 0.16)) { phase.progress = 0 }
      return
    }
    let exiting = phase.pending != nil
    phase.pending = language
    guard !exiting else { return }
    phase.generation += 1
    let token = phase.generation
    withAnimation(LanguageMotion.exit(reduce)) { phase.progress = -1 } completion: {
      guard phase.generation == token, let next = phase.pending else { return }
      withAnimation(reduce ? nil : Tone.resize) {
        apply(next)
        phase.pending = nil
      }
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(16))
        guard phase.generation == token else { return }
        withAnimation(LanguageMotion.enter(reduce)) { phase.progress = 0 }
      }
    }
  }
}

private struct CardLabelMotion: ViewModifier {
  let phase: CardLanguage
  func body(content: Content) -> some View { content.translating(phase.progress) }
}

private extension View {
  func translating(_ phase: CardLanguage) -> some View { modifier(CardLabelMotion(phase: phase)) }
}

struct CardLanguageStrip: View {
  let phase: CardLanguage
  let language: String
  let select: (String) -> Void
  var body: some View {
    LanguageOptions(selected: phase.pending ?? language, select: select)
  }
}

// Keep the edit private until Apply. Calendar dates follow the card's
// language, while names and custom messages always retain their own text.
private struct GiftSignature: View {
  let card: FlowerDraft
  let apply: (String, GiftDay?, String) -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @FocusState private var writing: Bool
  @State private var language: String
  @State private var phase = CardLanguage()
  @State private var sender: String
  @State private var dated: Bool
  @State private var day: GiftDay

  init(card: FlowerDraft, apply: @escaping (String, GiftDay?, String) -> Void) {
    self.card = card
    self.apply = apply
    _language = State(initialValue: card.language)
    _sender = State(initialValue: card.sender)
    _dated = State(initialValue: card.keepsake != nil)
    _day = State(initialValue: card.keepsake ?? GiftDay(.now, zone: .current))
  }
  private var preview: FlowerDraft {
    var draft = card
    draft.language = language
    draft.sender = sender.trimmingCharacters(in: .whitespacesAndNewlines)
    draft.keepsake = dated ? day : nil
    return draft
  }
  private var valid: Bool { FlowerDraft.validSender(preview.sender) }
  private func text(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  private func changeLanguage(_ code: String) {
    phase.change(to: code, from: language, reduce: reduce) { language = $0 }
  }
  private func confirm() {
    guard valid, phase.pending == nil else { return }
    apply(preview.sender, preview.keepsake, language)
    dismiss()
  }
  private var header: some View {
    HStack(spacing: 8) {
      Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 42, height: 44) }
        .keyboardShortcut(.cancelAction).accessibilityLabel(text("取消", "Cancel", "Annulla"))
      Text(text("落款与日期", "Signature & date", "Firma e data"))
        .font(Tone.title(21)).lineLimit(1).minimumScaleFactor(0.58).translating(phase)
      Spacer(minLength: 0)
      CardLanguageStrip(phase: phase, language: language, select: changeLanguage)
    }.padding(.horizontal, 12).padding(.vertical, 8)
  }
  private var sample: some View {
    VStack(spacing: 12) {
      Shot("leaf-" + card.plant.sku + ".png", size: 240, fill: false)
        .frame(width: 62, height: 72).accessibilityHidden(true)
      Text(verbatim: String(preview.cleanNote.prefix(FlowerDraft.limit)))
        .font(Tone.title(18)).multilineTextAlignment(.center).lineSpacing(3)
        .lineLimit(7).minimumScaleFactor(0.52).frame(height: 106)
        .translating(card.note == nil ? phase.progress : 0)
      preview.signoff(17, phase.progress)
    }.padding(20).frame(maxWidth: .infinity)
      .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 16))
      .overlay { RoundedRectangle(cornerRadius: 13).inset(by: 6).strokeBorder(Tone.ink.opacity(0.14)) }
  }
  private var fields: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        TextField("", text: $sender).focused($writing).submitLabel(.done).onSubmit { writing = false }
          .accessibilityLabel(text("落款", "Signature", "Firma"))
          .overlay(alignment: .leading) {
            if sender.isEmpty {
              Text(text("落款（选填）", "Signature (optional)", "Firma (facoltativa)"))
                .foregroundStyle(.secondary).translating(phase).lineLimit(1).minimumScaleFactor(0.7)
                .allowsHitTesting(false).accessibilityHidden(true)
            }
          }
        if !sender.isEmpty {
          Button { sender = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 32, height: 42) }
            .accessibilityLabel(text("清除落款", "Clear signature", "Cancella firma"))
        }
        Text("\(preview.sender.count) / \(FlowerDraft.nameLimit)").font(.footnote.monospacedDigit())
          .foregroundStyle(valid ? Tone.ink.opacity(0.65) : Color.red)
      }.frame(minHeight: 44)
      Divider()
      HStack(spacing: 8) {
        Text(text("纪念日期", "Date", "Data")).translating(phase)
          .lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 0)
        if dated {
          DatePicker("", selection: Binding(get: { day.date ?? .now }, set: { day = GiftDay($0) }),
                     displayedComponents: .date)
            .datePickerStyle(.compact).labelsHidden()
            .accessibilityLabel(text("选择日期", "Choose date", "Scegli data"))
            .environment(\.locale, GiftDay.locale(language))
            .environment(\.calendar, GiftDay.calendar).environment(\.timeZone, .gmt)
            .translating(phase).transition(.opacity)
        }
        Toggle("", isOn: $dated).labelsHidden().toggleStyle(.switch).fixedSize()
          .accessibilityLabel(text("显示纪念日期", "Include date", "Includi data"))
          .onChange(of: dated) { _, _ in writing = false }
      }.frame(minHeight: 44).animation(reduce ? .easeOut(duration: 0.15) : Tone.resize, value: dated)
    }.padding(.horizontal, 16).padding(.vertical, 10)
      .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 16))
  }
  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      ScrollView {
        VStack(spacing: 16) {
          sample
          fields
          Text(valid ? text("只印在赠言面。可单独使用落款或日期。", "Only on the note side. Use either or both.",
                            "Solo sul retro. Puoi usare la firma, la data o entrambe.")
                     : text("落款限一行，最多 22 字。", "Use one line of up to 22 characters.",
                            "Usa una sola riga di massimo 22 caratteri."))
            .translating(phase).foregroundStyle(valid ? Tone.ink.opacity(0.68) : Color.red)
            .font(.footnote).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.76)
        }.frame(maxWidth: 450).padding(18).frame(maxWidth: .infinity)
      }.scrollDismissesKeyboard(.interactively)
      Button(action: confirm) {
        Text(text("应用到礼卡", "Apply to card", "Applica al biglietto"))
          .translating(phase).font(.headline).frame(maxWidth: .infinity, minHeight: 48)
          .background(Tone.gold, in: Capsule())
      }.disabled(!valid || phase.pending != nil).opacity(valid ? 1 : 0.45)
        .frame(maxWidth: 450).padding(.horizontal, 18).padding(.vertical, 12)
    }.frame(maxWidth: 520, maxHeight: 710)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
      .background(Tone.paper).preferredColorScheme(.light)
      .onDisappear { phase.generation += 1 }
      .task {
        guard PageSample.enabled, ProcessInfo.processInfo.environment["TATATA_IDEAS_REPLAY"] == "1" else { return }
        try? await Task.sleep(for: .milliseconds(650))
        writing = true
        sender = "  Lia  "
        changeLanguage("en")
        changeLanguage("it")
        try? await Task.sleep(for: .milliseconds(1150))
        guard language == "it", preview.sender == "Lia", writing else { return }
        writing = false
        day = GiftDay(Date(timeIntervalSince1970: 1709208000))
        dated = true
        try? await Task.sleep(for: .milliseconds(620))
        guard preview.keepsake?.day == 29, preview.keepsake?.month == 2 else { return }
        confirm()
      }
  }
}

private enum GiftChoice: Equatable {
  case original, idea(GiftOccasion), personal
}

// Keep the selection and language local until the sender confirms.
private struct GiftIdeas: View {
  let plant: Plant
  let personal: String?
  let apply: (GiftChoice, String) -> Void
  @State var language: String
  @State var selection: GiftChoice
  @State private var phase = CardLanguage()
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce

  private func text(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  private func changeLanguage(_ value: String) {
    phase.change(to: value, from: language, reduce: reduce) { language = $0 }
  }
  private func choose(_ choice: GiftChoice) {
    withAnimation(reduce ? .easeOut(duration: 0.14) : Tone.resize) { selection = choice }
  }
  private func confirm() {
    guard phase.pending == nil else { return }
    apply(selection, language)
    dismiss()
  }
  private var header: some View {
    HStack(spacing: 8) {
      Button { dismiss() } label: {
        Image(systemName: "xmark").frame(width: 42, height: 44)
      }.keyboardShortcut(.cancelAction).accessibilityLabel(text("取消", "Cancel", "Annulla"))
      Text(text("赠言灵感", "Note ideas", "Dediche")).font(Tone.title(22))
        .translating(phase).lineLimit(1).minimumScaleFactor(0.65)
      Spacer(minLength: 0)
      CardLanguageStrip(phase: phase, language: language, select: changeLanguage)
    }.padding(.horizontal, 12).padding(.vertical, 8)
  }
  private func row(_ choice: GiftChoice, title: String) -> some View {
    func message(_ code: String) -> String {
      if case .idea(let occasion) = choice, let line = occasion.message(for: plant.sku, in: code) {
        return line
      }
      return plant.copy(code).flowerMessage
    }
    let selected = selection == choice
    return Button { choose(choice) } label: {
      HStack(spacing: 10) {
        VStack(alignment: .leading, spacing: 5) {
          Text(title).font(.subheadline.weight(.semibold)).translating(phase)
          if choice == .personal, let personal {
            if personal.isEmpty {
              Text(text("留空", "Blank", "Vuoto")).translating(phase).foregroundStyle(.secondary)
            } else {
              Text(verbatim: personal).lineLimit(4)
            }
          } else {
            // Reserve the tallest translation without moving the scroll anchor.
            ZStack(alignment: .topLeading) {
              ForEach(["zh", "en", "it"], id: \.self) { code in
                Text(verbatim: message(code)).hidden().accessibilityHidden(true)
              }
              Text(verbatim: message(language)).translating(phase)
            }.fixedSize(horizontal: false, vertical: true)
          }
        }.font(.callout).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
          .font(.title3).opacity(selected ? 1 : 0.28).accessibilityHidden(true)
      }.padding(14).contentShape(Rectangle())
        .background(selected ? Tone.gold.opacity(0.25) : .white.opacity(0.68),
                    in: RoundedRectangle(cornerRadius: 16))
    }.accessibilityAddTraits(selected ? .isSelected : [])
  }
  private var choices: some View {
    VStack(spacing: 10) {
      HStack(spacing: 14) {
        Shot("leaf-" + plant.sku + ".png", size: 200, fill: false).frame(width: 56, height: 64)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(plant.copy(language).name).font(Tone.title(21))
          Text(plant.copy(language).symbolism).font(.subheadline).foregroundStyle(.secondary)
        }.lineLimit(1).minimumScaleFactor(0.65).translating(phase)
      }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 4)
      if personal != nil {
        row(.personal, title: text("我的手写赠言", "My own note", "La mia dedica"))
      }
      ForEach(GiftOccasion.allCases, id: \.self) { occasion in
        row(.idea(occasion), title: occasion.title(language))
      }
      row(.original, title: text("花语原文", "Original note", "Dedica originale"))
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      ScrollView {
        choices.frame(maxWidth: 480).padding(.horizontal, 18).padding(.vertical, 14)
          .frame(maxWidth: .infinity)
      }
      .overlay(alignment: .bottom) {
        LinearGradient(colors: [Tone.paper.opacity(0), Tone.paper], startPoint: .top, endPoint: .bottom)
          .frame(height: 14).allowsHitTesting(false)
      }
      VStack(spacing: 10) {
        Text(text("选句随语言切换，手写内容保留原文。",
                  "Ideas follow the card language. Your edits stay as written.",
                  "La lingua cambia solo per le dediche non modificate."))
          .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
          .lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8).translating(phase)
        Button(action: confirm) {
          Text(text("用这句", "Use this note", "Usa la dedica") + "  ·  " + language.uppercased())
            .font(.headline).translating(phase).frame(maxWidth: .infinity, minHeight: 48)
            .background(Tone.gold, in: Capsule())
        }.disabled(phase.pending != nil)
      }.frame(maxWidth: 480).padding(.horizontal, 22).padding(.top, 10).padding(.bottom, 16)
    }.frame(maxWidth: 540, maxHeight: 840)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
      .background(Tone.paper).preferredColorScheme(.light)
      .task {
        guard PageSample.enabled, ProcessInfo.processInfo.environment["TATATA_IDEAS_REPLAY"] == "1" else { return }
        try? await Task.sleep(for: .milliseconds(650))
        guard !Task.isCancelled else { return }
        if selection == .personal {
          choose(.idea(.gratitude))
          choose(.idea(.encouragement))
          changeLanguage("en")
          changeLanguage("it")
        } else if personal != nil {
          choose(.personal)
        }
        try? await Task.sleep(for: .milliseconds(1100))
        if !Task.isCancelled { confirm() }
      }
  }
}

private struct GiftShelfRequest: Identifiable {
  let id = UUID()
  let saving: Bool
  let leaveAfterSave: Bool
}

private struct GiftCover: View {
  let draft: FlowerDraft
  @State private var cover: UIImage?
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 12).fill(Tone.ink.opacity(0.045))
      if let cover {
        Image(uiImage: cover).resizable().scaledToFit().padding(8)
          .shadow(color: .black.opacity(0.14), radius: 3, y: 2)
      } else {
        ProgressView().controlSize(.small)
      }
    }
    .accessibilityHidden(true)
    .task(id: GiftRecipe(draft)) {
      var front = draft
      front.back = false
      front.recipient = ""
      front.sender = ""
      front.keepsake = nil
      front.note = nil
      let image = await FlowerPrint.render(front, scale: 0.75)
      guard !Task.isCancelled else { return }
      cover = image
    }
  }
}

private struct GiftShelf: View {
  let plants: [Plant]
  let archive: GiftArchive
  let current: FlowerDraft
  let replay: Bool
  let dirty: Bool
  @Binding var active: SavedGift?
  let apply: (FlowerDraft, SavedGift?, Bool) -> Void
  let saved: (SavedGift) -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var phase = CardLanguage()
  @State var language: String
  @State var saving: Bool
  @State var name: String
  @State private var cards: [SavedGift] = []
  @State private var pendingOpen: SavedGift?
  @State private var pendingDelete: SavedGift?
  @State private var failed = false
  @State private var readFailed = false
  @FocusState private var naming: Bool

  private func text(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  private func changeLanguage(_ value: String) {
    phase.change(to: value, from: language, reduce: reduce) { language = $0 }
  }
  private func load() {
    do {
      cards = try archive.read(plants: plants)
      readFailed = false
    } catch { readFailed = true }
  }
  private func save(copy: Bool) {
    do {
      let card = try archive.save(current, name: name, replacing: copy ? nil : active)
      saved(card)
      dismiss()
    } catch { failed = true }
  }
  private func remove(_ card: SavedGift) {
    do {
      try archive.remove(card)
      if active?.id == card.id { active = nil }
      withAnimation(reduce ? .easeOut(duration: 0.16) : Tone.resize) {
        cards.removeAll { $0.id == card.id }
      }
    } catch { load(); failed = true }
  }
  private func open(_ card: SavedGift, styleOnly: Bool) {
    if styleOnly {
      apply(card.recipe.styled(on: current), active, true)
    } else if let loaded = card.recipe.restored(among: plants) {
      apply(loaded, card, false)
    } else { failed = true; return }
    dismiss()
  }
  private func describe(_ draft: FlowerDraft) -> String {
    let kind: String
    switch draft.collection {
    case .paper: kind = text("纸卡", "Paper", "Carta")
    case .textile: kind = text("刺绣", "Textile", "Tessuto")
    case .flat: kind = text("平面", "Flat", "Grafica")
    }
    return kind + "  ·  " + draft.language.uppercased()
  }
  // Driven only by the isolated desk replay, with a temporary archive.
  private func replayShelf() async throws {
    try await Task.sleep(for: .milliseconds(880))
    if saving {
      naming = true
      name = "Primavera"
      changeLanguage("en")
      changeLanguage("it")
      try await Task.sleep(for: .milliseconds(1250))
      guard language == "it", name == "Primavera" else { return }
      naming = false
      save(copy: false)
    } else if let card = cards.first {
      changeLanguage("it")
      changeLanguage("zh")
      try await Task.sleep(for: .milliseconds(960))
      guard language == "zh" else { return }
      open(card, styleOnly: current.language == "en")
    }
  }
  private var header: some View {
    HStack(spacing: 8) {
      Button { dismiss() } label: {
        Image(systemName: "xmark").frame(width: 42, height: 44)
      }.keyboardShortcut(.cancelAction).accessibilityLabel(text("关闭", "Close", "Chiudi"))
      Text(saving ? text("保存礼卡", "Save card", "Salva biglietto")
                  : text("我的礼卡", "My cards", "I miei biglietti"))
        .font(Tone.title(22)).translating(phase).lineLimit(1).minimumScaleFactor(0.63)
      Spacer(minLength: 0)
      CardLanguageStrip(phase: phase, language: language, select: changeLanguage)
    }.padding(.horizontal, 12).padding(.vertical, 8)
  }
  private var form: some View {
    VStack(alignment: .leading, spacing: 16) {
      GiftCover(draft: current).frame(height: 182)
      HStack {
        Text(current.plant.copy(language).name).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
        Spacer()
        Text(describe(current)).translating(phase)
      }.font(.subheadline)
      VStack(alignment: .leading, spacing: 7) {
        HStack {
          Text(text("礼卡名称", "Card name", "Nome del biglietto")).translating(phase)
          Spacer()
          Text("\(name.count)/24").monospacedDigit().foregroundStyle(.secondary)
        }.font(.subheadline)
        TextField("", text: $name)
          .focused($naming).submitLabel(.done).onSubmit { naming = false }
          .accessibilityLabel(text("礼卡名称", "Card name", "Nome del biglietto"))
          .onChange(of: name) { _, value in
            if value.count > 24 { name = String(value.prefix(24)) }
          }
          .padding(.horizontal, 14).frame(height: 48)
          .background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 11))
      }
      Text(text("礼卡、收件人、赠言、落款和日期都保存在本机。礼卡名称不会印在卡面上。",
                "This device saves the card, recipient, note, signature and date. The card name stays off the print.",
                "Biglietto, destinatario, dedica, firma e data restano sul dispositivo. Il nome del biglietto non si stampa."))
        .translating(phase).font(.footnote).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true).frame(minHeight: 66, alignment: .topLeading)
      VStack(spacing: 6) {
        Button { save(copy: false) } label: {
          Text(active == nil ? text("存到本机", "Save to device", "Salva qui")
                             : text("保存修改", "Save changes", "Salva modifiche"))
            .translating(phase).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
            .background(Tone.gold, in: Capsule())
        }
        if active != nil {
          Button { save(copy: true) } label: {
            Label(text("另存为新礼卡", "Save as new card", "Salva come nuovo"), systemImage: "plus.square.on.square")
              .translating(phase).frame(maxWidth: .infinity, minHeight: 46)
          }
        }
      }.disabled(PlantArrangement.cleanTitle(name).isEmpty)
    }
  }
  private func row(_ card: SavedGift, _ draft: FlowerDraft) -> some View {
    VStack(spacing: 6) {
      Button {
        if dirty { pendingOpen = card } else { open(card, styleOnly: false) }
      } label: {
        HStack(spacing: 14) {
          GiftCover(draft: draft).frame(width: 86, height: 106)
          VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: card.name).font(Tone.title(21)).lineLimit(2)
            Text(draft.plant.copy(language).name).translating(phase).font(.subheadline)
              .lineLimit(1).minimumScaleFactor(0.7)
            Text(describe(draft)).translating(phase).font(.caption).foregroundStyle(.secondary)
          }.multilineTextAlignment(.leading)
          Spacer(minLength: 0)
          Image(systemName: active?.id == card.id ? "checkmark.circle" : "chevron.right")
            .font(.subheadline)
        }.contentShape(Rectangle())
      }.accessibilityHint(text("打开编辑", "Open to edit", "Apri per modificare"))
      HStack {
        Button { open(card, styleOnly: true) } label: {
          Label(text("只用样式", "Use style only", "Usa solo lo stile"), systemImage: "paintbrush")
            .translating(phase).font(.subheadline).frame(minHeight: 44)
        }
        Spacer()
        Button { pendingDelete = card } label: {
          Image(systemName: "trash").frame(width: 44, height: 44)
        }.accessibilityLabel(text("删除", "Delete", "Elimina") + " " + card.name)
      }
      Divider()
    }
  }
  private var library: some View {
    LazyVStack(alignment: .leading, spacing: 16) {
      if readFailed {
        Button(action: load) {
          Text(text("无法读取，请重试", "Couldn’t load cards. Retry", "Lettura non riuscita. Riprova"))
            .translating(phase).frame(minHeight: 44)
        }
      } else if cards.isEmpty {
        GiftCover(draft: current).frame(height: 184)
        Text(text("保存第一张礼卡，下次从这里继续。", "Save your first card to keep editing it here.",
                  "Salva il primo biglietto per ritrovarlo qui."))
          .translating(phase).fixedSize(horizontal: false, vertical: true)
        Button { withAnimation(reduce ? .easeOut(duration: 0.16) : Tone.resize) { saving = true } } label: {
          Text(text("保存当前礼卡", "Save this card", "Salva questo biglietto")).translating(phase)
            .frame(maxWidth: .infinity, minHeight: 48).background(Tone.gold, in: Capsule())
        }
      } else {
        Text(text("点礼卡继续编辑。「只用样式」会保留当前植物、语言、赠言和二维码设置。",
                  "Tap a card to edit it. “Use style only” keeps your plant, language, message and QR settings.",
                  "Tocca un biglietto per modificarlo. «Usa solo lo stile» mantiene pianta, lingua, messaggio e opzioni QR attuali."))
          .translating(phase).font(.footnote).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true).frame(minHeight: 66, alignment: .topLeading)
        ForEach(cards) { card in
          if let draft = card.recipe.restored(among: plants) { row(card, draft) }
        }
      }
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      ScrollView {
        Group {
          if saving { form } else { library }
        }.frame(maxWidth: 480).padding(22).frame(maxWidth: .infinity)
      }.scrollDismissesKeyboard(.interactively)
    }
    .frame(maxWidth: 540, maxHeight: 840)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
    .background(Tone.paper).preferredColorScheme(.light)
    .onAppear { if !saving { load() } }
    .task { if replay { try? await replayShelf() } }
    .alert(text("打开这张礼卡？", "Open this card?", "Aprire il biglietto?"),
           isPresented: Binding(get: { pendingOpen != nil }, set: { if !$0 { pendingOpen = nil } }),
           presenting: pendingOpen) { card in
      Button(text("放弃修改并打开", "Discard and open", "Scarta e apri"), role: .destructive) {
        open(card, styleOnly: false)
      }
      Button(text("取消", "Cancel", "Annulla"), role: .cancel) {}
    } message: { _ in
      Text(text("当前未保存的修改将丢失。", "Unsaved edits will be lost.", "Le modifiche non salvate andranno perse."))
    }
    .alert(text("删除这张礼卡？", "Delete this card?", "Eliminare il biglietto?"),
           isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
           presenting: pendingDelete) { card in
      Button(text("删除", "Delete", "Elimina"), role: .destructive) { remove(card) }
      Button(text("取消", "Cancel", "Annulla"), role: .cancel) {}
    } message: { card in Text(verbatim: card.name) }
    .alert(text("无法完成操作", "Couldn’t complete the action", "Operazione non riuscita"),
           isPresented: $failed) { Button("OK") {} } message: {
      Text(text("请重新打开「我的礼卡」或另存为新礼卡。", "Reopen My cards or save a new copy.",
                "Riapri I miei biglietti o salva una copia."))
    }
  }
}

struct FlowerEditor: View {
  #if !targetEnvironment(macCatalyst)
  // The editor is the only owner of the input session. Browsing or
  // leaving a plant must never trigger keyboard or Writing Tools setup.
  @MainActor private enum TabletInput {
    // The first selection in a nonempty note needs the system's word
    // boundaries. Prime just the Foundation dictionaries with fixed text.
    // This task never sees a text field, keyboard, clipboard or user draft.
    private static let words = Task.detached(priority: .utility) {
      let start = CACurrentMediaTime()
      // Document context is read backwards from the insertion point.
      // Cover both tokenizer units with fixed samples, never the draft.
      for (language, text) in [("zh-Hans", "送给你一片刚刚展开的新叶"),
                               ("en", "A new leaf in the garden"),
                               ("it", "Una nuova foglia in giardino")] {
        let sample = text as CFString
        let range = CFRange(location: 0, length: CFStringGetLength(sample))
        // The system first identifies the selection's language, even if a
        // locale was used to lay out the field. Keep that cold work here.
        _ = CFStringTokenizerCopyBestStringLanguage(sample, range)
        let locale = NSLocale(localeIdentifier: language) as CFLocale
        for (unit, hint) in [(kCFStringTokenizerUnitWordBoundary, locale),
                             (kCFStringTokenizerUnitWord, nil as CFLocale?)] {
          if let tokenizer = CFStringTokenizerCreate(nil, sample, range, unit, hint) {
            _ = CFStringTokenizerGoToTokenAtIndex(tokenizer, range.length - 1)
          }
        }
      }
      if ProcessInfo.processInfo.environment["TATATA_PAGE_SEQUENCE"] == "1" {
        print("CardWordBoundaries", Int((CACurrentMediaTime() - start) * 1000))
      }
    }
    // Only the user's actual field may start a keyboard session. Keep the
    // one-time UIKit capability check separate from TextKit and focus.
    private static var checkedWritingSupport = false
    static func prepare(_ input: Input, while current: @MainActor () -> Bool) async {
      _ = words
      let clock = ContinuousClock()
      let start = clock.now
      do { try await clock.sleep(until: start.advanced(by: .milliseconds(135))) }
      catch { return }
      guard current(), let host = input.host, host.idle,
            clock.now < start.advanced(by: .milliseconds(225)) else {
        if PageSample.enabled { print("CardInputSkip", "window", CACurrentMediaTime()) }
        return
      }
      guard host.prepareNoteLayout() else { return }
      guard #available(iOS 18.2, *), !checkedWritingSupport else { return }
      // Give Core Animation several display cycles to commit the original
      // turn while the user can still cancel it by interacting with the card.
      do { try await clock.sleep(until: start.advanced(by: .milliseconds(245))) }
      catch { return }
      if current(), input.host === host, host.idle, let deadline = input.introDeadline {
        input.deck?.scheduleIntro(at: deadline)
      }
      // Allow the whole controls fade and at least 75 ms for the
      // scheduled layers to reach the render server. Never start UIKit
      // work on a late frame just before the turn or during a gesture.
      let now = CACurrentMediaTime()
      let earliest = max(now + 0.075, (input.controlsShown ?? now) + 0.285)
      let checkAt = max(start.advanced(by: .milliseconds(355)),
                        clock.now.advanced(by: .seconds(earliest - now)))
      do { try await clock.sleep(until: checkAt) }
      catch { return }
      guard !checkedWritingSupport, current(), input.host === host, host.idle,
            let shown = input.controlsShown, CACurrentMediaTime() - shown >= 0.280,
            input.deck?.introQueued == true,
            let deadline = input.introDeadline, deadline - CACurrentMediaTime() > 0.225,
            clock.now < start.advanced(by: .milliseconds(485)) else {
        if PageSample.enabled { print("CardSupportSkipped", CACurrentMediaTime()) }
        return
      }
      checkedWritingSupport = true
      let began = CACurrentMediaTime()
      if PageSample.enabled { print("CardWritingBegin", began) }
      _ = UIWritingToolsCoordinator.isWritingToolsAvailable
      if PageSample.enabled {
        let ended = CACurrentMediaTime()
        print("CardWritingMS", ended, Int(((ended - began) * 1000).rounded()))
      }
    }
  }

  fileprivate struct InputPreparation: UIViewRepresentable {
    let input: Input

    func makeUIView(context: Context) -> Host {
      let host = Host()
      host.isUserInteractionEnabled = false
      host.accessibilityElementsHidden = true
      host.input = input
      return host
    }
    func updateUIView(_ view: Host, context: Context) {}

    final class Host: UIView {
      private static var prepared = false
      static func didFocus() { prepared = true }
      weak var input: Input?

      override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { input?.host = self }
        else if input?.host === self { input?.host = nil }
      }

      private func busy(_ view: UIView) -> Bool {
        if view.isFirstResponder || (view as? UIControl)?.isTracking == true { return true }
        if let scroll = view as? UIScrollView,
           scroll.isTracking || scroll.isDragging || scroll.isDecelerating { return true }
        return view.subviews.contains(where: busy)
      }

      var idle: Bool {
        guard !Task.isCancelled, !Self.prepared, let input, !input.started, input.generation == 0,
              input.focus?.wrappedValue == nil, !input.active,
              let window, window.isKeyWindow, window.windowScene?.activationState == .foregroundActive,
              !UIAccessibility.isVoiceOverRunning, !UIAccessibility.isSwitchControlRunning,
              !busy(window) else { return false }
        if UIDevice.current.userInterfaceIdiom == .pad {
          var top = window.rootViewController
          while let overlay = top?.presentedViewController { top = overlay }
          guard let top, !top.isBeingDismissed, let visible = top.viewIfLoaded,
                isDescendant(of: visible) else { return false }
        }
        return true
      }

      private static var measuredNote = false
      func prepareNoteLayout() -> Bool {
        guard !Self.measuredNote else {
          if PageSample.enabled { print("CardInputSkip", "measured", CACurrentMediaTime()) }
          return false
        }
        let start = CACurrentMediaTime()
        let note = UITextView(usingTextLayoutManager: true)
        if #available(iOS 18.0, *) { note.writingToolsBehavior = .none }
        note.isScrollEnabled = false
        note.font = .preferredFont(forTextStyle: .body, compatibleWith: traitCollection)
        note.textContainerInset = .zero
        note.textContainer.lineFragmentPadding = 0
        let width = min(398, max(1, (window?.bounds.width ?? 398) - 40))
        note.frame.size = CGSize(width: max(1, width - 40), height: ceil((note.font?.lineHeight ?? 20) * 3))
        note.text = "一片新叶。A new leaf. Una foglia"
        // Resolve the tablet's assistant and input mode without attaching
        // a responder, changing keyboard traits or recording its language.
        _ = note.inputAssistantItem
        _ = note.textInputMode
        UIView.performWithoutAnimation {
          note.layoutIfNeeded()
          let end = note.endOfDocument
          let backward = UITextDirection(rawValue: UITextStorageDirection.backward.rawValue)
          // At the document end the range can be empty. Exercise the
          // preceding words as well, as the first selection does on iPad.
          var cursor = end
          for _ in 0..<3 {
            guard let next = note.tokenizer.rangeEnclosingPosition(cursor, with: .word,
                                                        inDirection: backward)?.start
                    ?? note.tokenizer.position(from: cursor, toBoundary: .word, inDirection: backward),
                  note.compare(next, to: cursor) == .orderedAscending else { break }
            cursor = next
          }
          _ = note.caretRect(for: end)
        }
        Self.measuredNote = true
        if PageSample.enabled {
          print("CardInputLayout", start, CACurrentMediaTime())
          print("CardInputSkip", "userFocus", CACurrentMediaTime())
        }
        return true
      }

      // Keep the existing phone preparation separate. In particular, a
      // tablet window changing size must never select this path.
      func preparePhoneIfIdle(while current: @MainActor () -> Bool) {
        guard UIDevice.current.userInterfaceIdiom == .phone, current(), idle else { return }
        let start = CACurrentMediaTime()
        let field = UITextField()
        field.inputView = UIView(frame: .zero)
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.isAccessibilityElement = false
        addSubview(field)
        defer { field.removeFromSuperview() }
        let laidOut = CACurrentMediaTime()
        if PageSample.enabled { print("CardInputLayout", start, laidOut) }
        guard current(), idle else { return }
        let attach = CACurrentMediaTime()
        if PageSample.enabled { print("CardInputConnect", attach) }
        UIView.performWithoutAnimation {
          if field.becomeFirstResponder() { Self.prepared = field.resignFirstResponder() }
        }
        if PageSample.enabled {
          let session = CACurrentMediaTime() - attach
          print("CardInputStage", "editor", CACurrentMediaTime())
          print("CardInputParts", Int((laidOut - start) * 1000), Int(session * 1000))
          print("CardInputReady", Self.prepared, Int((laidOut - start + session) * 1000))
        }
      }
    }
  }
  #endif
  @MainActor static func prepare(_ sku: String) async {
    let files = [("paper-light.png", 1600), ("paper-leaf/" + sku, 960),
                 ("paper-leaf/" + sku, 120)] + (0..<3).map { ("paper-bloom-\($0).png", 520) }
    _ = StudioCode.image(.paper)
    for (name, size) in files {
      guard !Task.isCancelled else { return }
      _ = await Resources.load(name, size)
    }
  }
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var draft: FlowerDraft
  @State private var writing = CardWriting()
  @State private var printing: FlowerDraft?
  @State private var dismissingKeyboard = false
  @State private var requestedCollection: CardCollection?
  @State private var phase = CardLanguage()
  private func changeLanguage(_ language: String) {
    guard language != (phase.pending ?? draft.language) else { return }
    started = true
    phase.change(to: language, from: draft.language, reduce: reduce) { draft.language = $0 }
  }
  // This flag only cancels the introduction. Publishing a change to the
  // entire editor on first focus would lay out both printed faces again.
  private var started: Bool {
    get { input.started }
    nonmutating set {
      if newValue { input.deck?.cancelIntro() }
      input.started = newValue
    }
  }
  @State private var ready = false
  @State private var workspace: CGSize = .zero
  @State private var preview: FlowerOutput?
  @State private var failed = false
  fileprivate enum Field { case name, note }
  // Keep the focus binding in the two-field subtree. Editing a note should
  // not ask the full-screen cover and both sides of the card to update.
  @MainActor @Observable fileprivate final class Input {
    var active = false
    @ObservationIgnored var started = false
    @ObservationIgnored var presentingKeyboard = false
    @ObservationIgnored var blockVisible = false
    @ObservationIgnored var adjusted = false
    @ObservationIgnored var generation = 0
    #if !targetEnvironment(macCatalyst)
    @ObservationIgnored weak var host: InputPreparation.Host?
    #endif
    @ObservationIgnored weak var deck: TabletPaperTurn.Deck?
    @ObservationIgnored var introDeadline: CFTimeInterval?
    @ObservationIgnored var controlsShown: Double?
    @ObservationIgnored var replayFocus: Double?
    @ObservationIgnored var focus: FocusState<Field?>.Binding?
  }
  @State private var input = Input()
  private var editing: Field? {
    get { input.focus?.wrappedValue }
    nonmutating set { input.focus?.wrappedValue = newValue }
  }

  private struct Fields<Content: View>: View {
    let input: Input
    @ViewBuilder let content: (FocusState<Field?>.Binding) -> Content
    @FocusState private var field: Field?

    var body: some View {
      content($field)
        .onAppear { input.focus = $field }
        .onChange(of: field != nil) { _, active in
          input.active = active
          #if !targetEnvironment(macCatalyst)
          if active { InputPreparation.Host.didFocus() }
          #endif
          input.generation += 1
          input.adjusted = false
          if !active { input.presentingKeyboard = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { event in
          if PageSample.enabled {
            let frame = event.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            print("CardKeyboardWillShow", field != nil, Int(frame?.height ?? 0))
            if let request = input.replayFocus {
              print("KeyboardRequested", Int(((CACurrentMediaTime() - request) * 1000).rounded()))
            }
          }
          // On iPad willShow can precede the SwiftUI focus binding. Freeze
          // only the artwork height. The live scroll view still follows UIKit.
          if (field != nil || UIDevice.current.userInterfaceIdiom == .pad) && !input.adjusted {
            input.presentingKeyboard = true
          }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
          // A temporary empty session can resign before either real field
          // has focus. It must not cancel the first turn.
          guard field != nil || input.active || input.presentingKeyboard else { return }
          input.generation += 1
          input.presentingKeyboard = false
          input.adjusted = false
        }
        .onDisappear {
          input.generation += 1
          input.presentingKeyboard = false
          input.focus = nil
          input.active = false
        }
    }
  }
  let plants: [Plant]
  let archive: GiftArchive
  @State private var replayArchive: GiftArchive?
  @State private var initialGift: GiftRecipe
  @State private var activeGift: SavedGift?
  @State private var shelf: GiftShelfRequest?
  @State private var confirmExit = false
  @State private var leaving = false
  init(plant: Plant, language: String, plants: [Plant], archive: GiftArchive = GiftArchive()) {
    self.plants = plants
    self.archive = archive
    let initial = FlowerDraft(plant: plant, language: language)
    _draft = State(initialValue: initial)
    _initialGift = State(initialValue: GiftRecipe(initial))
  }
  private func text(_ zh: String, _ en: String, _ it: String) -> String {
    draft.text(zh, en, it)
  }
  private var flip: Animation {
    reduce ? .easeInOut(duration: 0.19) : .timingCurve(0.31, 0.04, 0.22, 1, duration: 0.86)
  }
  private func turn(_ back: Bool) {
    started = true
    if !back { editing = nil }
    guard draft.back != back else { return }
    showFace(back)
  }
  private func showFace(_ back: Bool) {
    // The tablet paper deck already animates both layers from their live
    // angle. Keep the focus fields out of that 860 ms SwiftUI transaction.
    if tabletKeyboard && draft.collection == .paper && !reduce {
      draft.back = back
    } else {
      withAnimation(flip) { draft.back = back }
    }
  }
  private func hasEdits(_ live: FlowerDraft) -> Bool {
    var comparable = live
    let baseline = activeGift?.recipe ?? initialGift
    comparable.back = baseline.back
    return GiftRecipe(comparable) != baseline
  }
  private func close() {
    started = true
    let live = writing.applying(to: draft)
    let written = live.note != nil || live.occasion != nil || !live.recipient.isEmpty || live.signed
    if !PageSample.enabled && hasEdits(live) && (activeGift != nil || written) {
      editing = nil
      confirmExit = true
    } else { leave() }
  }
  private func leave() {
    phase.generation += 1
    dismiss()
  }
  @State private var signing = false
  private func presentSignature() {
    started = true
    editing = nil
    signing = true
  }
  private func sign(_ sender: String, _ day: GiftDay?, _ language: String) {
    draft.sender = sender
    draft.keepsake = day
    turn(true)
    changeLanguage(language)
  }
  private var signatureRow: some View {
    Button(action: presentSignature) {
      HStack(spacing: 9) {
        Image(systemName: "signature")
        Text(text("落款与日期", "Signature & date", "Firma e data"))
          .translating(phase).lineLimit(1).minimumScaleFactor(0.75)
        Spacer(minLength: 0)
        if draft.signed {
          draft.signoff(14, phase.progress).frame(maxWidth: 170, alignment: .trailing)
        }
        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
      }.font(.subheadline).padding(.horizontal, 16).frame(minHeight: 46)
        .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 14))
    }.disabled(phase.pending != nil || requestedCollection != nil || printing != nil)
  }
  @State private var showingIdeas = false
  // Only for the current editing session. Do not archive an unused private note.
  @State private var previousNote: String?
  private func presentIdeas() {
    started = true
    editing = nil
    showingIdeas = true
  }
  private func applyNote(_ choice: GiftChoice, language: String) {
    var next = writing.applying(to: draft)
    if let note = next.note { previousNote = note }
    next.note = nil
    next.occasion = nil
    switch choice {
    case .original: break
    case .idea(let occasion): next.occasion = occasion
    case .personal: next.note = previousNote
    }
    draft = next
    writing.restore(next)
    turn(true)
    changeLanguage(language)
  }
  private var ideas: some View {
    let live = writing.applying(to: draft)
    let selected: GiftChoice = live.note != nil ? .personal : live.occasion.map(GiftChoice.idea) ?? .original
    return GiftIdeas(plant: live.plant, personal: live.note ?? previousNote, apply: applyNote,
                     language: live.language, selection: selected)
  }
  private func presentShelf(saving: Bool, thenLeave: Bool = false) {
    started = true
    editing = nil
    shelf = GiftShelfRequest(saving: saving, leaveAfterSave: thenLeave)
  }
  private func restoreGift(_ next: FlowerDraft, _ source: SavedGift?, styleOnly: Bool) {
    if !styleOnly { previousNote = nil }
    started = true
    requestedCollection = nil
    func apply() {
      activeGift = source
      draft = next
      writing.restore(next)
    }
    if draft.language != next.language {
      phase.change(to: next.language, from: draft.language, reduce: reduce) { _ in apply() }
    } else {
      withAnimation(reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.42)) { apply() }
    }
  }
  private func giftSheet(_ request: GiftShelfRequest) -> some View {
    let live = writing.applying(to: draft)
    return GiftShelf(plants: plants, archive: replayArchive ?? archive, current: live,
                     replay: replayArchive != nil, dirty: hasEdits(live),
                     active: $activeGift, apply: restoreGift, saved: { item in
                       activeGift = item
                       leaving = request.leaveAfterSave
                     }, language: draft.language, saving: request.saving, name: activeGift?.name ?? "")
  }
  private var giftActions: some View {
    VStack(spacing: 4) {
      if let activeGift {
        WrittenCard(base: draft, writing: writing) { live in
          HStack {
            Text(verbatim: activeGift.name).lineLimit(1)
            Spacer()
            Text(hasEdits(live) ? text("未保存", "Unsaved", "Da salvare")
                                : text("已保存", "Saved", "Salvato"))
              .translating(phase).foregroundStyle(.secondary)
          }.font(.footnote).padding(.horizontal, 10)
        }
      }
      HStack(spacing: 0) {
        Button { presentShelf(saving: false) } label: {
          Label(text("我的礼卡", "My cards", "I miei biglietti"), systemImage: "rectangle.stack")
            .translating(phase).frame(maxWidth: .infinity, minHeight: 44)
        }
        Divider().frame(height: 18)
        Button { presentShelf(saving: true) } label: {
          Label(activeGift == nil ? text("存到本机", "Save to device", "Salva qui")
                                  : text("保存修改", "Save changes", "Salva modifiche"),
                systemImage: "square.and.arrow.down")
            .translating(phase).frame(maxWidth: .infinity, minHeight: 44)
        }
      }.font(.subheadline).lineLimit(1).minimumScaleFactor(0.7)
        .background(Tone.ink.opacity(0.05), in: Capsule())
        .disabled(phase.pending != nil || requestedCollection != nil || printing != nil)
    }
  }
  // Let a manual turn or a real input session cancel all pending work.
  private var untouched: Bool {
    !Task.isCancelled && !started && input.generation == 0 && editing == nil
      && phase.pending == nil && preview == nil && printing == nil
  }

  private func introduceCard() async throws {
    let clock = ContinuousClock()
    let scheduledTurn = clock.now.advanced(by: .milliseconds(710))
    let presentationTime = CACurrentMediaTime() + 0.710
    // Give the first real tablet field and its controls time to settle
    // without advancing the 710 ms turn or shortening the fade.
    let prepareEarly = tabletKeyboard && draft.collection == .paper
      && !UIAccessibility.isVoiceOverRunning && !UIAccessibility.isSwitchControlRunning
    try await Task.sleep(for: .milliseconds(reduce ? 80 : (prepareEarly ? 52 : 290)))
    ready = true
    if tabletKeyboard {
      input.controlsShown = CACurrentMediaTime()
      if !reduce && untouched { input.introDeadline = max(presentationTime, CACurrentMediaTime() + 0.280) }
      if PageSample.enabled { print("CardControlsBegin", input.controlsShown ?? 0) }
    }
    // Do not add a second full wait after a slow first layout. The controls
    // still get their entire fade, including when a cold load ran over.
    let firstTurn = tabletKeyboard && !reduce
      ? max(scheduledTurn, clock.now.advanced(by: .milliseconds(280)))
      : clock.now.advanced(by: .milliseconds(420))
    #if !targetEnvironment(macCatalyst)
    // The tablet has no temporary responder to wait for.
    if !tabletKeyboard {
      try await Task.sleep(for: .milliseconds(330))
      guard untouched else { return }
      input.host?.preparePhoneIfIdle(while: { untouched })
    }
    #endif
    do { try await clock.sleep(until: firstTurn) }
    catch { input.deck?.cancelIntro(); throw error }
    guard untouched else { input.deck?.cancelIntro(); return }
    if !reduce {
      if PageSample.enabled { print("CardIntroTurn", CACurrentMediaTime()) }
      showFace(true)
    }
    let returnTurn = clock.now.advanced(by: .milliseconds(1320))
    guard !reduce else { return }
    try await clock.sleep(until: returnTurn)
    guard untouched else { return }
    turn(false)
  }
  private var tabletKeyboard: Bool {
    UIDevice.current.userInterfaceIdiom == .pad
  }
  // Observe focus in the button. Responder changes should not invalidate the
  // card artwork, all of its style choices and the scroll layout together.
  private struct DoneButton: View {
    let input: Input
    let title: String
    let phase: CardLanguage
    let onFocus: () async -> Void

    var body: some View {
      let active = input.active
      Button { input.focus?.wrappedValue = nil } label: {
        Text(title).translating(phase).lineLimit(1)
          .minimumScaleFactor(0.7).frame(width: 48, height: 44)
      }.opacity(active ? 1 : 0).allowsHitTesting(active).accessibilityHidden(!active)
        .task(id: active) {
          if active { await onFocus() }
        }
    }
  }

  private func beganEditing() async {
    guard !Task.isCancelled, editing != nil else { return }
    started = true
    guard !draft.back else { return }
    // A hardware keyboard may never send keyboardDidShow.
    do { try await Task.sleep(for: .milliseconds(520)) } catch { return }
    guard editing != nil, !input.presentingKeyboard, !input.adjusted, !draft.back, !Task.isCancelled else { return }
    turn(true)
  }
  private var header: some View {
    HStack(spacing: 4) {
      Button(action: close) {
        Image(systemName: "arrow.left").font(.title3).frame(width: 44, height: 44)
      }.keyboardShortcut(.cancelAction).accessibilityLabel(text("返回", "Back", "Indietro"))
      Text(text("花语卡片", "Flower card", "Biglietto")).translating(phase).font(Tone.title(22))
        .lineLimit(1).minimumScaleFactor(0.7)
      Spacer(minLength: 0)
      // Reserve space before focus so UIKit can present the keyboard
      // without mounting a toolbar or moving the language controls.
      DoneButton(input: input, title: text("完成", "Done", "Fine"),
                 phase: phase, onFocus: beganEditing)
      CardLanguageStrip(phase: phase, language: draft.language, select: changeLanguage)
    }.padding(.horizontal, 14).padding(.vertical, 7).frame(maxWidth: 1140)
  }
  private func card(_ width: CGFloat, _ height: CGFloat) -> some View {
    WrittenCard(base: draft, writing: writing, preview: true) { draft in
      Button {
        turn(!draft.back)
      } label: {
        FlowerCanvas(input: input, draft: draft, bounds: CGSize(width: width, height: height),
                     ready: ready, phase: phase.progress, reduce: reduce, progress: draft.tall ? 1 : 0)
          .contentShape(Rectangle())
          .environment(\.initialCardTrim, !ready ? draft.trim : nil)
          .animation(reduce ? nil : .timingCurve(0.25, 0.06, 0.22, 1, duration: 0.62), value: draft.tall)
      }.buttonStyle(.plain)
        .accessibilityLabel(draft.back ? [draft.cleanName, draft.cleanNote, draft.sender,
          draft.keepsake?.label(draft.language) ?? ""].filter { !$0.isEmpty }.joined(separator: " ") : draft.copy.symbolism)
        .accessibilityHint(text("轻点翻面", "Tap to flip", "Tocca per girare"))
    }
  }
  private func styleLabel(_ style: FlowerStyle) -> String {
    switch style {
    case .classic: return text("经典", "Classic", "Classico")
    case .moon: return text("月夜", "Moon", "Luna")
    case .post: return text("邮笺", "Post", "Posta")
    case .garden: return text("花园", "Garden", "Giardino")
    case .sunrise: return text("朝霞", "Dawn", "Alba")
    }
  }
  // Native segmented pickers flatten Text and discard LetterMotion.
  private func options<T: Hashable>(_ labels: [(T, String)], selected: T,
                                    choose: @escaping (T) -> Void) -> some View {
    HStack(spacing: 0) {
      ForEach(labels.indices, id: \.self) { i in
        let active = labels[i].0 == selected
        Button { choose(labels[i].0) } label: {
          Text(labels[i].1).translating(phase).font(.subheadline.weight(.medium))
            .lineLimit(1).minimumScaleFactor(0.62)
            .frame(maxWidth: .infinity, minHeight: 34).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      }
    }.background {
      GeometryReader { geo in
        let step = geo.size.width / CGFloat(labels.count)
        let i = labels.firstIndex { $0.0 == selected } ?? 0
        RoundedRectangle(cornerRadius: 8).fill(.white)
          .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
          .frame(width: step).offset(x: CGFloat(i) * step)
          .animation(reduce ? nil : .spring(duration: 0.43, bounce: 0.16), value: selected)
      }
    }.padding(3).background(Tone.ink.opacity(0.085), in: RoundedRectangle(cornerRadius: 11))
  }
  private func chooseDesk(_ next: DeskSurface) {
    started = true
    if next != draft.desk { draft.desk = next }
  }
  private func replayIdeas() async throws {
    func openIdeas() async throws -> Bool {
      presentIdeas()
      for _ in 0..<90 {
        try await Task.sleep(for: .milliseconds(100))
        if !showingIdeas {
          try await Task.sleep(for: .milliseconds(1100))
          return true
        }
      }
      showingIdeas = false
      return false
    }
    draft.language = "zh"
    writing.recipient = "Ada"
    writing.note = "Buon viaggio."
    presentSignature()
    for _ in 0..<90 where signing { try await Task.sleep(for: .milliseconds(100)) }
    try await Task.sleep(for: .milliseconds(1050))
    guard !signing, draft.sender == "Lia", draft.keepsake?.day == 29, draft.language == "it",
          draft.back, writing.note == "Buon viaggio." else { return }
    print("SignReplay edited signature and leap day"); fflush(stdout)
    changeLanguage("zh")
    try await Task.sleep(for: .milliseconds(950))
    guard try await openIdeas() else { return }
    let chosen = writing.applying(to: draft, preview: true)
    guard chosen.back, chosen.language == "it", chosen.recipient == "Ada",
          chosen.note == nil, chosen.occasion == .encouragement,
          chosen.message == GiftOccasion.encouragement.message(for: chosen.plant.sku, in: "it") else { return }
    print("IdeasReplay selected and changed language"); fflush(stdout)
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = GiftArchive(directory: directory)
    _ = try store.save(chosen, name: "Test")
    guard let loaded = try store.read(plants: plants).first?.recipe.restored(among: plants) else { return }
    let note = GiftRequest(.pdf, "en").face(loaded, back: true)
    guard note.sender == "Lia", note.keepsake == chosen.keepsake,
          note.message == GiftOccasion.encouragement.message(for: chosen.plant.sku, in: "en"),
          await FlowerPrint.render(note, scale: 1) != nil else { return }
    print("IdeasReplay reopened and rendered translated reverse"); fflush(stdout)
    changeLanguage("zh")
    try await Task.sleep(for: .milliseconds(1050))
    guard draft.language == "zh", try await openIdeas(),
          writing.note == "Buon viaggio.", draft.occasion == nil else { return }
    applyNote(.idea(.birthday), language: draft.language)
    writing.note = "Auguri!"
    changeLanguage("en")
    try await Task.sleep(for: .milliseconds(1050))
    let edited = writing.applying(to: draft)
    guard edited.occasion == nil, edited.message == "Auguri!", edited.language == "en",
          GiftRequest(.horizontal, "it").face(edited, back: true).message == edited.message else { return }
    applyNote(.original, language: draft.language)
    guard draft.message == draft.copy.flowerMessage, previousNote == edited.note else { return }
    print("IdeasReplay complete with personal recovery, edits and reset"); fflush(stdout)
  }
  private func replayGifts() async throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let test = GiftArchive(directory: path)
    replayArchive = test
    defer {
      replayArchive = nil
      try? FileManager.default.removeItem(at: path)
    }
    func show(_ saving: Bool) async throws -> Bool {
      presentShelf(saving: saving)
      for _ in 0..<90 {
        try await Task.sleep(for: .milliseconds(100))
        if shelf == nil {
          try await Task.sleep(for: .milliseconds(700))
          return true
        }
      }
      shelf = nil
      return false
    }
    draft.language = "zh"
    draft.decorated = true
    draft.shuffleTrim()
    draft.back = true
    writing.recipient = "Ada"
    writing.note = "Buon viaggio."
    draft.sender = "Lia"
    draft.keepsake = GiftDay(Date(timeIntervalSince1970: 1709208000))
    let original = GiftRecipe(writing.applying(to: draft))
    guard try await show(true), let saved = try test.read(plants: plants).first,
          activeGift?.id == saved.id, saved.name == "Primavera", saved.recipe == original else { return }
    print("GiftBoxReplay saved with rapid language changes"); fflush(stdout)
    guard let other = plants.first(where: { $0.sku != original.sku }) else { return }
    var next = FlowerDraft(plant: other, language: "en")
    next.recipient = "Lina"
    next.code = false
    next.collection = .flat
    draft = next
    activeGift = nil
    writing.restore(next)
    guard try await show(false), GiftRecipe(writing.applying(to: draft)) == GiftRecipe(original.styled(on: next)),
          writing.recipient == "Lina", writing.note == nil, !draft.signed, !draft.code, activeGift == nil else { return }
    print("GiftBoxReplay style only kept destination"); fflush(stdout)
    draft.language = "it"
    guard try await show(false), original == GiftRecipe(writing.applying(to: draft)),
          activeGift?.id == saved.id, writing.displayed.note == original.note else { return }
    print("GiftBoxReplay restored both faces and writing"); fflush(stdout)
  }
  private func replayDesks() async throws {
    defer { DeskTrace.observe = nil }
    var samples = [(Double,Double)]()
    DeskTrace.observe = { samples.append(($0, $1)) }
    for target in [DeskSurface.loom, .plain, .cotton, .plain, .loom, .cotton] {
      samples.removeAll(keepingCapacity: true)
      chooseDesk(target)
      try await Task.sleep(for: .milliseconds(1020))
      let middle = samples.filter { ($0.0 > 0 && $0.0 < 1) || ($0.1 > 0 && $0.1 < 1) }
      guard let last = samples.last else { return }
      print("DeskReplay", target, middle.count, last.0, last.1); fflush(stdout)
    }
    samples.removeAll(keepingCapacity: true)
    for target in [DeskSurface.loom, .plain, .cotton, .loom] {
      chooseDesk(target)
      try await Task.sleep(for: .milliseconds(105))
    }
    try await Task.sleep(for: .milliseconds(980))
    if let last = samples.last {
      print("DeskReplay rapid", samples.count, last.0, last.1); fflush(stdout)
    }
  }
  private var collectionPicker: some View {
    options([(.paper, text("纸卡", "Paper", "Carta")),
             (.textile, text("刺绣", "Textile", "Tessuto")),
             (.flat, text("平面", "Flat", "Grafica"))], selected: draft.collection) { value in
      started = true
      requestedCollection = value == draft.collection ? nil : value
    }.task(id: requestedCollection) {
      // Decode only the chosen collection, off the animation's first frame.
      guard let value = requestedCollection else { return }
      let sku = draft.plant.sku
      switch value {
      case .paper: await Self.prepare(sku)
      case .textile: _ = await Resources.load("stitch-" + sku + ".png", 1920)
      case .flat: _ = await Resources.load("leaf-" + sku + ".png", 1920)
      }
      guard !Task.isCancelled, requestedCollection == value else { return }
      withAnimation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.44)) {
        draft.collection = value
        requestedCollection = nil
      }
    }
  }
  private func paperName(_ style: PaperStyle) -> String {
    switch style {
    case .label: return text("经典", "Classic", "Classico")
    case .specimen: return text("收藏", "Collection", "Raccolta")
    case .archive: return text("档案", "Archive", "Archivio")
    }
  }
  private var papers: some View {
    HStack(spacing: 3) {
      ForEach(PaperStyle.allCases, id: \.self) { style in
        let current = draft.paper == style
        Button {
          started = true
          withAnimation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.44)) {
            draft.paper = style
          }
        } label: {
          VStack(spacing: 5) {
            ZStack {
              Color(red: 0.97, green: 0.93, blue: 0.86)
              if style == .archive { Circle().fill(Tone.ink.opacity(0.13)).padding(4) }
              if style == .specimen {
                Image(systemName: "text.alignleft").font(.caption2).offset(x: 10)
              }
              Shot("paper-leaf/" + draft.plant.sku, size: 120, fill: false)
                .modifier(PaperLeafTone(sku: draft.plant.sku))
                .frame(width: 19, height: 23).offset(x: style == .specimen ? -7 : 0)
            }.frame(width: 40, height: 32).clipShape(RoundedRectangle(cornerRadius: 5))
              .overlay { RoundedRectangle(cornerRadius: 6).inset(by: -2)
                  .stroke(Tone.ink.opacity(current ? 1 : 0.14), lineWidth: current ? 1.7 : 0.6) }
            Text(paperName(style)).translating(phase).font(.caption.weight(current ? .semibold : .regular))
              .lineLimit(1).minimumScaleFactor(0.65)
          }.padding(.top, 4).frame(maxWidth: .infinity)
        }.accessibilityAddTraits(current ? .isSelected : [])
      }
    }
  }
  private func fabricName(_ fabric: FabricStyle) -> String {
    switch fabric {
    case .linen: return text("亚麻", "Linen", "Lino")
    case .forest: return text("苔森", "Moss", "Muschio")
    case .arch: return text("花拱", "Arch", "Arco")
    case .cross: return text("十字绣", "Cross", "Croce")
    case .hills: return text("田野", "Meadow", "Prato")
    }
  }
  private var fabrics: some View {
    HStack(spacing: 3) {
      ForEach(FabricStyle.allCases, id: \.self) { fabric in
        let current = draft.fabric == fabric
        Button {
          started = true
          withAnimation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.38)) {
            draft.fabric = fabric
          }
        } label: {
          VStack(spacing: 5) {
            ZStack {
              fabric.cloth
              if fabric == .arch {
                Capsule().fill(Tone.paper).padding(3)
              } else if fabric == .linen {
                RoundedRectangle(cornerRadius: 3).fill(Tone.paper).padding(3)
              } else if fabric == .hills {
                EmbroideredHill(rising: true).fill(FabricStyle.forest.cloth)
                  .frame(height: 10).frame(maxHeight: .infinity, alignment: .bottom)
              }
              Shot("stitch-" + draft.plant.sku + ".png", size: 120, fill: false)
                .padding(5).rotationEffect(.degrees(fabric == .forest ? 13 : -12))
                .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
            }.frame(width: 34, height: 34).clipShape(RoundedRectangle(cornerRadius: 5))
              .overlay { RoundedRectangle(cornerRadius: 6).inset(by: -2)
                  .stroke(Tone.ink.opacity(current ? 1 : 0.14), lineWidth: current ? 1.7 : 0.6) }
            Text(fabricName(fabric)).translating(phase).font(.caption.weight(current ? .semibold : .regular))
              .lineLimit(1).minimumScaleFactor(0.65)
          }.padding(.top, 4).frame(maxWidth: .infinity)
        }.accessibilityAddTraits(current ? .isSelected : [])
      }
    }
  }
  private var styles: some View {
    HStack(spacing: 3) {
      ForEach(FlowerStyle.allCases, id: \.self) { style in
        let current = style == draft.style
        Button {
          started = true
          withAnimation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.32)) {
            draft.style = style
          }
        } label: {
          VStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 5)
              .fill(swatch(style)).frame(width: 29, height: 34)
              .overlay { Shot("leaf-" + draft.plant.sku + ".png", size: 120, fill: false).padding(4) }
              .overlay { RoundedRectangle(cornerRadius: 6).inset(by: -2)
                  .stroke(Tone.ink.opacity(current ? 1 : 0.14), lineWidth: current ? 1.7 : 0.6) }
            Text(styleLabel(style)).translating(phase).font(.caption.weight(current ? .semibold : .regular))
              .lineLimit(1).minimumScaleFactor(0.65)
          }.padding(.top, 4).frame(maxWidth: .infinity)
        }.accessibilityAddTraits(current ? .isSelected : [])
      }
    }
  }
  private func swatch(_ style: FlowerStyle) -> Color {
    switch style {
    case .classic: return Tone.paper
    case .moon: return Tone.ink
    case .post: return Color(red: 1, green: 0.88, blue: 0.67)
    case .garden: return Color(red: 0.77, green: 0.84, blue: 0.61)
    case .sunrise: return Color(red: 1, green: 0.69, blue: 0.60)
    }
  }
  private var controls: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 12) {
        options([(false, text("正面", "Front", "Fronte")),
                 (true, text("赠言", "Note", "Retro"))], selected: draft.back, choose: turn)
        if draft.collection == .flat {
          Picker(text("比例", "Format", "Formato"), selection: Binding(get: { draft.tall }, set: { value in
          started = true
          draft.tall = value
        })) {
          Text("4:5").tag(false)
          Text("9:16").tag(true)
          }.frame(maxWidth: 132)
        } else {
          Text(draft.collection == .paper ? "5:8" : "1:1").font(.subheadline.monospacedDigit()).frame(width: 56)
        }
      }.pickerStyle(.segmented)
      collectionPicker
      if draft.collection != .flat {
        HStack(spacing: 12) {
          Text(text("背景", "Backdrop", "Sfondo")).translating(phase).font(.subheadline)
            .frame(width: 75, alignment: .leading).lineLimit(1).minimumScaleFactor(0.7)
          options([(.plain, text("米白", "Ivory", "Avorio")),
                   (.loom, text("织纹", "Linen", "Lino")),
                   (.cotton, text("叶影", "Leaves", "Foglie"))], selected: draft.desk) { value in
            chooseDesk(value)
          }
        }.transition(.opacity)
      }
      Group {
        switch draft.collection {
        case .paper: papers
        case .textile: fabrics
        case .flat: styles
        }
      }.frame(height: 60)
      if draft.collection == .paper {
        HStack(spacing: 16) {
          Toggle(isOn: Binding(get: { draft.decorated }, set: { enabled in
            started = true
            withAnimation(.easeInOut(duration: reduce ? 0.12 : 0.36)) { draft.decorated = enabled }
          })) { Text(text("装饰", "Decorations", "Decorazioni")).translating(phase) }
          Button {
            started = true
            withAnimation(.easeInOut(duration: reduce ? 0.12 : 0.42)) { draft.shuffleTrim() }
          } label: {
            Label(text("换一组", "Shuffle", "Cambia"), systemImage: "shuffle").translating(phase)
              .frame(minHeight: 44)
          }.disabled(!draft.decorated)
        }.font(.subheadline)
      }
      WrittenCard(base: draft, writing: writing) { cardDraft in
        VStack(alignment: .leading, spacing: 10) {
          Fields(input: input) { focus in
            TextField("", text: Binding(get: { writing.recipient }, set: { writing.recipient = $0 }))
              .accessibilityLabel(text("收件人", "Recipient", "Destinatario"))
              .overlay(alignment: .leading) {
                if cardDraft.recipient.isEmpty {
                  Text(text("收件人（选填）", "Recipient (optional)", "Destinatario (facoltativo)"))
                    .translating(phase).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                    .allowsHitTesting(false).accessibilityHidden(true)
                }
              }
              .focused(focus, equals: .name)
              .submitLabel(.next).onSubmit { editing = .note }.padding(.vertical, 5)
            Divider()
            TextField(text("写一句赠言", "Write a note", "Scrivi un messaggio"),
              text: Binding(get: { writing.note ?? cardDraft.message }, set: { writing.note = $0 }), axis: .vertical)
              .focused(focus, equals: .note).lineLimit(3, reservesSpace: true)
              .translating(cardDraft.note == nil ? phase.progress : 0)
          }
          HStack(spacing: 10) {
            Button(action: presentIdeas) {
              Label(text("赠言灵感", "Note ideas", "Dediche"), systemImage: "sparkles")
                .translating(phase).frame(minHeight: 40)
            }
            Spacer(minLength: 0)
            let original = cardDraft.note == nil && cardDraft.occasion == nil
            Button { applyNote(.original, language: draft.language) } label: {
              Image(systemName: "arrow.uturn.backward").frame(width: 40, height: 40)
                .opacity(original ? 0.4 : 1)
            }.disabled(original).accessibilityLabel(text("恢复原文", "Reset note", "Ripristina"))
            Text("\(cardDraft.message.count) / \(FlowerDraft.limit)").monospacedDigit().translating(phase)
          }.font(.footnote).lineLimit(1).minimumScaleFactor(0.78)
            .disabled(phase.pending != nil || requestedCollection != nil || printing != nil)
        }
          .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 4)
          .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 16))
          .id(Field.note)
          // Measure only the writing block. Keep scroll geometry out of the
          // editor's observed state, including during interactive dismissal.
          .onGeometryChange(for: Bool.self) { proxy in
            guard let viewport = proxy.bounds(of: .scrollView) else { return false }
            return viewport.minY <= -4 && viewport.maxY >= proxy.size.height + 4
          } action: { input.blockVisible = $0 }
        if !cardDraft.valid {
          Text(text("收件人最多 22 字，赠言请写 1–90 字，最多换行 3 次。",
                    "Use up to 22 characters for the name and 1–90 for the note, with up to 3 line breaks.",
                    "Massimo 22 caratteri per il nome e da 1 a 90 per il messaggio, con 3 a capo."))
            .translating(phase).font(.footnote).foregroundStyle(.red)
        }
      }
      signatureRow
      options([(0, text("不显示码","No QR","Senza QR")), (1, text("官网","Website","Sito web")), (2, "Instagram")],
              selected: draft.code ? (draft.instagram ? 2 : 1) : 0) { choice in
        started = true
        draft.code = choice != 0
        draft.instagram = choice == 2
      }
    }
  }
  private var output: some View {
    WrittenCard(base: draft, writing: writing) { draft in
      Button {
        guard printing == nil else { return }
        started = true
        dismissingKeyboard = editing != nil
        editing = nil
        printing = writing.applying(to: draft)
      } label: {
        Label(text("预览与分享", "Preview & share", "Anteprima e condivisione"),
              systemImage: "square.and.arrow.up").translating(phase)
          .font(.headline).opacity(printing == nil ? 1 : 0)
          .overlay { if printing != nil { ProgressView() } }
          .frame(maxWidth: .infinity, minHeight: 50)
          .background(Tone.gold, in: Capsule())
      }.disabled(!draft.valid || phase.pending != nil || requestedCollection != nil || printing != nil)
        .opacity(draft.valid ? 1 : 0.5)
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      // An overlay cannot change its parent's measurement. A tall card must
      // never expand the keyboard-safe viewport it is measured against.
      Color.clear
        .background {
          Color.clear
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
              // The scroll viewport follows the keyboard. Do not resize both
              // printed faces for transient heights during its presentation.
              if !input.presentingKeyboard || size.width != workspace.width { workspace = size }
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .overlay(alignment: .top) {
          let wide = workspace.width >= 700
          let available = workspace.height
          let height = max(216, min(available * 0.39, 480))
          let cardHeight = min(760, max(100, available - 52))
          let width = wide ? min(workspace.width * 0.45, cardHeight * 0.84) : workspace.width - 48
          let panel = VStack(spacing: 18) {
            if ready { controls; giftActions; output } else { Color.clear.frame(height: 560) }
          }.frame(maxWidth: .infinity).opacity(ready ? 1 : 0)
            .animation(reduce ? nil : .easeOut(duration: 0.28), value: ready)
          ScrollViewReader { reader in
            Group {
              if workspace == .zero {
                Color.clear
              } else if wide {
                HStack(alignment: .top, spacing: workspace.width < 850 ? 22 : 48) {
                  Color.clear.frame(width: width).overlay(alignment: .top) {
                    card(width, cardHeight).frame(width: width, height: cardHeight)
                      .padding(.top, max(0, (available - cardHeight) / 2))
                  }
                  .ignoresSafeArea(.keyboard, edges: .bottom)
                  // Only the scroll viewport follows the keyboard. Give it
                  // the final column width once, after the stack measures
                  // its two lightweight placeholders.
                  Color.clear.frame(maxWidth: 398).overlay(alignment: .top) {
                    PageScroll(indicators: true) {
                      panel.padding(.vertical, 20).padding(.horizontal, 4)
                        .frame(minHeight: max(1, available))
                    }.scrollBounceBehavior(.basedOnSize)
                  }
                }.padding(.horizontal, 20).frame(maxWidth: .infinity)
              } else {
                ScrollView {
                  VStack(spacing: 18) {
                    card(max(80, width), height).frame(height: height)
                    panel.frame(maxWidth: 480)
                  }
                  .padding(.horizontal, 20).padding(.vertical, 22)
                  .frame(maxWidth: .infinity, minHeight: max(1, available), alignment: .top)
                }
              }
            }
            .scrollDismissesKeyboard(.interactively)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
              guard editing != nil, !input.adjusted else { return }
              if let started = input.replayFocus, PageSample.enabled {
                print("KeyboardShown", Int(((CACurrentMediaTime() - started) * 1000).rounded()))
                input.replayFocus = nil
              }
              input.presentingKeyboard = false
              input.adjusted = true
              let generation = input.generation
              // Let native caret avoidance finish. Some keyboards send more
              // than one notification as the suggestion bar changes height.
              Task { @MainActor in
                await Task.yield()
                guard input.generation == generation, editing != nil else { return }
                if !input.blockVisible {
                  if tabletKeyboard {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { reader.scrollTo(Field.note, anchor: .center) }
                  } else {
                    withAnimation(reduce ? nil : .easeOut(duration: 0.18)) {
                      reader.scrollTo(Field.note, anchor: .center)
                    }
                    if !reduce { try? await Task.sleep(for: .milliseconds(190)) }
                  }
                }
                guard input.generation == generation, editing != nil, !draft.back else { return }
                turn(true)
              }
            }
          }
        }
    }
    .allowsHitTesting(printing == nil)
    .task(id: printing != nil) {
      guard let snapshot = printing else { return }
      defer { printing = nil }
      // Avoid competing with the keyboard dismissal and the sheet animation.
      if dismissingKeyboard {
        do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
      }
      let image = await FlowerPrint.render(snapshot)
      guard !Task.isCancelled else { return }
      guard let image else { failed = true; return }
      preview = FlowerOutput(image: image, draft: snapshot)
    }
    .accessibilityAction(.escape) { close() }
    .buttonStyle(TouchStyle()).foregroundStyle(Tone.ink).tint(Tone.ink)
    .background { CardDesk(surface: draft.desk) }.preferredColorScheme(.light)
    #if !targetEnvironment(macCatalyst)
    .background {
      InputPreparation(input: input).frame(width: 0, height: 0).allowsHitTesting(false)
    }
    .task {
      guard tabletKeyboard, !reduce, untouched else { return }
      if PageSample.enabled { print("CardInputWindow", CACurrentMediaTime()) }
      await TabletInput.prepare(input) { untouched && !draft.back }
    }
    #endif
    .task { try? await introduceCard() }
    .task {
      guard PageSample.enabled else { return }
      let log = PageSample.shared
      do {
        try await Task.sleep(for: .milliseconds(560))
        if ProcessInfo.processInfo.environment["TATATA_IDEAS_REPLAY"] == "1" {
          try await replayIdeas()
          log.cardFinished = true
          close()
          return
        }
        if ProcessInfo.processInfo.environment["TATATA_DESK_REPLAY"] == "1" {
          try await replayDesks()
          try await replayGifts()
          log.cardFinished = true
          close()
          return
        }
        log.begin("flip")
        let early = ProcessInfo.processInfo.environment["TATATA_EARLY_INPUT"] == "1"
        if early && tabletKeyboard && !reduce {
          // Keep the tap phase comparable even when a cold system call
          // delayed the introduction. Log the full wait from CardInputWindow.
          for _ in 0..<240 where !draft.back { try await Task.sleep(for: .milliseconds(8)) }
          try await Task.sleep(for: .milliseconds(105))
        } else {
          try await Task.sleep(for: .milliseconds(early ? 260 : 2220))
        }
        for lang in ["zh","en","it"] where !early && lang != draft.language {
          log.begin("lang-" + lang)
          changeLanguage(lang)
          try await Task.sleep(for: .milliseconds(1150))
        }
        log.begin("keyboard")
        input.replayFocus = CACurrentMediaTime()
        print("CardNoteFocus", input.replayFocus ?? 0)
        editing = .note
        // A cold input service may take longer than the animation. Do not
        // switch the sample label until we have observed its first callback.
        try await Task.sleep(for: .milliseconds(990))
        for _ in 0..<100 where input.replayFocus != nil {
          try await Task.sleep(for: .milliseconds(50))
        }
        try await Task.sleep(for: .milliseconds(32))
        log.begin("typing")
        writing.note = ""
        for letter in "A little garden." {
          writing.note?.append(letter)
          try await Task.sleep(for: .milliseconds(65))
        }
        log.begin("rapid")
        changeLanguage("en")
        try await Task.sleep(for: .milliseconds(95))
        changeLanguage("zh")
        try await Task.sleep(for: .milliseconds(1060))
        print("PageRapid", draft.language == "zh", writing.note == "A little garden.", editing == .note)
        log.begin("resign")
        editing = nil
        try await Task.sleep(for: .milliseconds(520))
        log.begin("recipient")
        input.replayFocus = CACurrentMediaTime()
        editing = .name
        try await Task.sleep(for: .milliseconds(830))
        writing.recipient = "Ada"
        editing = .note
        try await Task.sleep(for: .milliseconds(260))
        print("PageRecipient", writing.recipient == "Ada", writing.note == "A little garden.", editing == .note)
        editing = nil
        try await Task.sleep(for: .milliseconds(460))
        log.end()
        print("PageComplete", writing.note == "A little garden.", draft.back)
        log.cardFinished = true
        fflush(stdout)
        close()
      } catch { log.end() }
    }
    .sheet(isPresented: $signing) {
      GiftSignature(card: writing.applying(to: draft), apply: sign)
    }
    .sheet(isPresented: $showingIdeas) { ideas }
    .sheet(item: $shelf, onDismiss: { if leaving { leave() } }, content: giftSheet)
    .alert(text("保存礼卡后离开？", "Save before leaving?", "Salvare prima di uscire?"),
           isPresented: $confirmExit) {
      Button(text("保存", "Save", "Salva")) { presentShelf(saving: true, thenLeave: true) }
      Button(text("放弃修改", "Discard changes", "Scarta modifiche"), role: .destructive) { leave() }
      Button(text("继续编辑", "Keep editing", "Continua a modificare"), role: .cancel) {}
    }
    .sheet(item: $preview) { FlowerReview(output: $0) }
    .alert(text("无法生成图片", "Couldn’t render the card", "Impossibile creare il biglietto"),
           isPresented: $failed) { Button("OK") {} }
  }
}

// Freeze the exact face the visitor approved before presenting system actions.
struct FlowerOutput: Identifiable {
  let id = UUID()
  let image: UIImage
  let draft: FlowerDraft
}

// Serialize encoders so simultaneous share providers cannot multiply peak
// scratch space. Map the finished PNG, then unlink it while Data owns the map.
private actor CardEncoder {
  static let shared = CardEncoder()
  func encode(_ image: UIImage) -> Data? {
    guard !Task.isCancelled, let pixels = image.cgImage, image.imageOrientation == .up else { return nil }
    return autoreleasepool {
      let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
      defer { try? FileManager.default.removeItem(at: url) }
      guard let sink = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return nil }
      CGImageDestinationAddImage(sink, pixels, nil)
      guard CGImageDestinationFinalize(sink), !Task.isCancelled else { return nil }
      return try? Data(contentsOf: url, options: .mappedIfSafe)
    }
  }
}

extension UIImage {
  nonisolated func cardPNG() async -> Data? { await CardEncoder.shared.encode(self) }
}

struct CardShare: Transferable {
  let image: UIImage
  var name = "Tatata.png"
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .png) { card in
      guard let bytes = await card.image.cardPNG() else { throw CocoaError(.fileWriteUnknown) }
      return bytes
    }.suggestedFileName { $0.name }
  }
}

struct CardMagnifier: UIViewRepresentable {
  let image: UIImage
  final class Viewer: UIScrollView, UIScrollViewDelegate {
    let photo = UIImageView()
    private var viewport = CGSize.zero
    init(image: UIImage) {
      super.init(frame: .zero)
      photo.image = image
      photo.frame = CGRect(origin: .zero, size: image.size)
      addSubview(photo)
      contentSize = image.size
      delegate = self
      showsVerticalScrollIndicator = false
      showsHorizontalScrollIndicator = false
      let tap = UITapGestureRecognizer(target: self, action: #selector(toggle(_:)))
      tap.numberOfTapsRequired = 2
      addGestureRecognizer(tap)
    }
    required init?(coder: NSCoder) { nil }
    override func layoutSubviews() {
      super.layoutSubviews()
      guard let image = photo.image, bounds.width > 0, bounds.height > 0,
            viewport != bounds.size else { return }
      viewport = bounds.size
      let fit = min(bounds.width / image.size.width, bounds.height / image.size.height)
      maximumZoomScale = max(6, fit * 4)
      minimumZoomScale = fit
      zoomScale = fit
      scrollViewDidZoom(self)
    }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { photo }
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
      photo.center = CGPoint(x: max(contentSize.width, bounds.width)/2,
                             y: max(contentSize.height, bounds.height)/2)
    }
    @objc func toggle(_ tap: UITapGestureRecognizer) {
      if zoomScale > minimumZoomScale + 0.01 { setZoomScale(minimumZoomScale, animated: true); return }
      let p = tap.location(in: photo)
      let w = bounds.width / (minimumZoomScale * 2.5), h = bounds.height / (minimumZoomScale * 2.5)
      zoom(to: CGRect(x: p.x - w/2, y: p.y - h/2, width: w, height: h), animated: true)
    }
  }
  func makeUIView(context: Context) -> Viewer { Viewer(image: image) }
  func updateUIView(_ uiView: Viewer, context: Context) {}
}
