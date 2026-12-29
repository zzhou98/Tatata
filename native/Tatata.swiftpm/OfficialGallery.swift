import SwiftUI
import UniformTypeIdentifiers

// A plate is committed with both of its images. A fast change of programme
// cannot put a new caption below an earlier photograph.
private struct ShowPlate {
  let page: ShowPage
  let plant: Plant?
  let photo: UIImage
  let nature: UIImage?
  let previous: UIImage?
  let chapterName: Translation?
  let motifs: (incoming: String, outgoing: String?)?
  var scene: OfficialScene { page.scene }

  @MainActor static func load(_ page: ShowPage, plants: [Plant]) async -> Self? {
    let path: String
    var piece: Plant?
    var comparison: UIImage?
    var previous: UIImage?
    let motifs = page.show.motifs(at: page.slot)
    switch page.scene {
    case .chapter, .farewell:
      guard let motifs, let next = plants.first(where: { $0.sku == motifs.incoming }) else { return nil }
      path = next.photo(true)
      if let code = motifs.outgoing, let last = plants.first(where: { $0.sku == code }) {
        previous = await Resources.load(last.photo(true), 1920, retainPreview: false)
        guard previous != nil, !Task.isCancelled else { return nil }
      }
    case .studio(let moment): path = moment.path
    case .piece(let sku, let lens):
      guard let p = plants.first(where: { $0.sku == sku }) else { return nil }
      piece = p
      path = p.photo(lens != .pot && lens != .message)
      if lens == .comparison {
        comparison = await Resources.load(p.comparisonImage, 1920, retainPreview: false)
        guard comparison != nil, !Task.isCancelled else { return nil }
      }
    }
    guard let image = await Resources.load(path, 1920, retainPreview: false), !Task.isCancelled else { return nil }
    let name: Translation?
    if case .chapter(let index) = page.scene { name = page.show.chapters[index].name }
    else { name = nil }
    return ShowPlate(page: page, plant: piece, photo: image, nature: comparison,
                     previous: previous, chapterName: name, motifs: motifs)
  }
}

private struct ShowArtwork: View {
  let plate: ShowPlate
  let clock: OfficialClock
  @Environment(\.accessibilityReduceMotion) private var reduce

  @ViewBuilder private func image(in size: CGSize, elapsed: Double) -> some View {
    let time = elapsed / plate.scene.seconds
    if case .piece(let sku, .light) = plate.scene {
      ExhibitionLight(photo: plate.photo, sku: sku, time: reduce ? LightPrelude.seconds / 2 : elapsed, reduce: reduce)
    } else {
      let camera = plate.scene.camera(at: time, size: size, reduce: reduce)
      Image(uiImage: plate.photo).resizable().scaledToFill()
        .frame(width: size.width, height: size.height)
        .scaleEffect(camera.scale).offset(camera.shift)
      if let nature = plate.nature {
        // The aligned botanical side remains on the right, exactly as in
        // Explore. Move only the mask. Neither source image is stretched.
        let u = OfficialScene.reveal(time, reduce: reduce)
        Image(uiImage: nature).resizable().scaledToFill()
          .frame(width: size.width, height: size.height)
          .mask(alignment: .trailing) {
            Rectangle().frame(width: reduce ? size.width : size.width * (1 - u))
          }
          .opacity(reduce ? 1 - u : 1)
        if !reduce && u > 0 && u < 1 {
          Rectangle().fill(Tone.paper).frame(width: 1.5)
            .opacity(min(1, min(u, 1 - u) * 20))
            .offset(x: size.width * (u - 0.5))
        }
      }
    }
  }

  var body: some View {
    GeometryReader { geo in
      TimelineView(.animation(paused: clock.started == nil || (reduce && plate.nature == nil))) { _ in
        ZStack { image(in: geo.size, elapsed: clock.elapsed(at: CACurrentMediaTime())) }
          .frame(width: geo.size.width, height: geo.size.height)
          .clipShape(RoundedRectangle(cornerRadius: min(28, geo.size.width * 0.07), style: .continuous))
      }
    }.accessibilityHidden(true)
  }
}

// Draw the join in the same coordinates as the two windows. Only the mask
// moves across the embroidery. Each sample has its own registered focal point.
private struct ThreadJoin: Shape {
  let fraction: Double
  var filled = false
  func path(in rect: CGRect) -> Path {
    let x = rect.width * (1.4 * fraction - 0.20)
    let bend = rect.width * 0.16
    var path = Path()
    path.move(to: CGPoint(x: x + bend, y: 0))
    path.addCurve(to: CGPoint(x: x - bend, y: rect.height),
                  control1: CGPoint(x: x - bend, y: rect.height * 0.32),
                  control2: CGPoint(x: x + bend, y: rect.height * 0.68))
    if filled {
      path.addLine(to: CGPoint(x: 0, y: rect.height))
      path.addLine(to: .zero)
      path.closeSubpath()
    }
    return path
  }
}

private struct ShowTitle: View {
  let plate: ShowPlate
  let clock: OfficialClock
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var show: OfficialShow { plate.page.show }
  private var section: Int { show.section(at: plate.page.slot) }
  private var opening: Bool { section == 0 }
  private var ending: Bool { plate.scene == .farewell }

  private func texture(_ image: UIImage, _ sku: String, _ d: CGFloat, _ drift: CGFloat) -> some View {
    let size = CGSize(width: d, height: d / 0.75)
    let target = StitchStudy.studies[sku]?.motif ?? CGPoint(x: 0.5, y: 0.5)
    let offset = StitchStudy.offset(center: target, in: size)
    return Image(uiImage: image).resizable()
      .frame(width: size.width, height: size.height)
      .scaleEffect(StitchStudy.zoom).offset(offset).scaleEffect(1 + drift)
      .frame(width: d, height: d).clipped()
  }

  private func hoop(_ d: CGFloat, at t: Double) -> some View {
    let u = OfficialScene.ease(t, from: 0.15, to: 0.80)
    let reveal = reduce ? OfficialScene.ease(t, from: 0.43, to: 0.57) : u
    let stitched = reduce ? 1 : OfficialScene.ease(t, from: 0.02, to: 0.65)
    let small = d < 145
    let border: CGFloat = small ? 5 : 9
    let motif = plate.motifs
    let drift: CGFloat = reduce ? 0 : 0.075 * OfficialScene.ease(t, from: 0, to: 0.96)
    return ZStack {
      if let motif {
        if let old = plate.previous, let code = motif.outgoing {
          texture(old, code, d, 0)
          texture(plate.photo, motif.incoming, d, 0)
            .mask { ThreadJoin(fraction: reduce ? 1 : reveal, filled: true) }
            .opacity(reduce ? reveal : 1)
          if !reduce {
            ThreadJoin(fraction: u)
              .stroke(Tone.paper, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))
          }
        } else {
          texture(plate.photo, motif.incoming, d, ending ? 0.075 - drift : drift)
        }
      }
    }
    .frame(width: d, height: d).clipShape(Circle())
    .overlay {
      Circle().inset(by: -border).trim(from: 0, to: stitched)
        .stroke(Tone.ink.opacity(0.58), style: StrokeStyle(lineWidth: small ? 1 : 1.4, lineCap: .round, dash: [3, 5]))
        .rotationEffect(.degrees(-90))
      Circle().fill(Tone.gold).frame(width: small ? 7 : 10)
        .offset(y: -d / 2 - border).rotationEffect(.degrees(360 * stitched))
    }.accessibilityHidden(true)
  }

  private func lettering(_ compact: Bool, _ large: Bool) -> some View {
    let size: CGFloat = compact ? 21 : large ? 42 : 30
    let name = ending ? show.farewell : plate.chapterName ?? show.title
    return VStack(spacing: compact ? 6 : large ? 17 : 11) {
      if ending {
        StoryMark().frame(width: size * 5.2, height: size * 1.32)
          .accessibilityHidden(false).accessibilityLabel("Tatata")
        Text(verbatim: "M I L A N O").font(.caption.weight(.medium)).opacity(0.8)
      } else {
        Text(verbatim: studio.text(OfficialShow.sections[section]).uppercased())
          .translating(studio.letterPhase)
          .font(.caption.weight(.semibold)).tracking(2.2).opacity(0.76)
        Text(verbatim: studio.text(opening ? show.title : name))
          .translating(studio.letterPhase)
          .font(Tone.title(size)).lineLimit(2).minimumScaleFactor(0.63)
          .frame(height: size * 2.45).accessibilityAddTraits(.isHeader)
      }
      HStack(spacing: 5) {
        ForEach(0..<3) { _ in Capsule().fill(Tone.gold).frame(width: compact ? 10 : 14, height: 3) }
      }.accessibilityHidden(true)
      if opening || ending {
        Text(verbatim: studio.text(name)).translating(studio.letterPhase)
          .font(Tone.title(size * 0.68)).lineLimit(2).minimumScaleFactor(0.68)
          .frame(height: size * 1.82)
      }
    }.multilineTextAlignment(.center).frame(maxWidth: 510)
  }

  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width, h = geo.size.height
      let wide = w > 450 && w > h * 1.04
      let compact = h < (wide ? 270 : 415) || w < 335
      let large = !compact && min(w, h) > 560
      let allowance: CGFloat = compact ? 164 : large ? 302 : 227
      let diameter = max(40, wide ? min(h * 0.74, w * 0.39) : min(w * 0.78, h - allowance))
      let gap: CGFloat = wide ? w * 0.07 : compact ? 19 : large ? 49 : 34
      let layout = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
      TimelineView(.animation(paused: clock.started == nil || (reduce && plate.previous == nil))) { _ in
        let t = clock.elapsed(at: CACurrentMediaTime()) / plate.scene.seconds
        let enter = reduce ? 1 : OfficialScene.ease(t, from: 0.03, to: 0.29)
        layout {
          hoop(ending ? diameter * 0.73 : diameter, at: t)
          lettering(compact, large)
            .opacity(enter).offset(y: 10 * (1 - enter))
        }.frame(width: w, height: h)
      }
    }
  }
}

private struct ShowSceneView: View {
  let plate: ShowPlate
  let clock: OfficialClock
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce

  private var heading: String {
    if case .studio(let moment) = plate.scene { return studio.text(moment.title) }
    return plate.plant?.copy(studio.lang).name ?? ""
  }
  private var marker: String {
    switch plate.scene {
    case .chapter, .farewell: return ""
    case .studio: return "TATATA STUDIO  ·  MILANO"
    case .piece(let sku, let lens):
      let topic: String
      switch lens {
      case .message: topic = plate.plant?.copy(studio.lang).symbolism ?? ""
      case .comparison: topic = studio.wording("拟真植物 → 刺绣", "Botanical study → Embroidery", "Studio botanico → Ricamo")
      case .light: topic = studio.wording("丝线光泽", "Thread sheen", "Lucentezza del filo")
      case .detail: topic = studio.wording("走近针脚", "A closer look", "Punti da vicino")
      case .pot: topic = plate.plant?.collection ?? ""
      }
      return sku + "  ·  " + topic.uppercased()
    }
  }
  private var threadSide: Bool {
    switch plate.scene {
    case .piece(_, .detail), .piece(_, .light): true
    default: false
    }
  }
  private func note(thread: Bool) -> String {
    if case .studio(let moment) = plate.scene { return studio.text(moment.caption) }
    guard let plant = plate.plant else { return "" }
    if case .piece(_, .message) = plate.scene { return plant.copy(studio.lang).flowerMessage }
    let label: ExhibitionLabel = thread ? .stitch : .form
    return label.caption(for: plant, theme: nil, leaves: thread, language: studio.lang) ?? ""
  }
  private func caption(_ small: Bool, _ large: Bool) -> some View {
    let title: CGFloat = small ? 19 : large ? 36 : 27
    let body: CGFloat = small ? 14 : large ? 21 : 17
    let height = body * (small ? 4.65 : 5.12)
    return VStack(spacing: small ? 3 : 10) {
      Text(verbatim: marker).translating(studio.letterPhase)
        .font(.caption.weight(.semibold)).tracking(1.2).opacity(0.78)
        .lineLimit(1).minimumScaleFactor(0.6)
      Text(verbatim: heading).translating(studio.letterPhase)
        .font(Tone.title(title)).lineLimit(small ? 1 : 2).minimumScaleFactor(0.58)
        .frame(height: title * (small ? 1.35 : 2.35)).accessibilityAddTraits(.isHeader)
      Capsule().fill(Tone.gold).frame(width: small ? 28 : 38, height: 3)
      Group {
        if plate.nature != nil {
          TimelineView(.animation(paused: clock.started == nil)) { _ in
            let time = clock.elapsed(at: CACurrentMediaTime()) / plate.scene.seconds
            let u = clock.started == nil ? (time < 0.5 ? 0.0 : 1.0) :
              OfficialScene.ease(time, from: 0.46, to: 0.54)
            ZStack(alignment: .top) {
              Text(verbatim: note(thread: false)).translating(studio.letterPhase)
                .opacity(max(0, 1 - u * 2)).accessibilityHidden(u > 0.5)
              Text(verbatim: note(thread: true)).translating(studio.letterPhase)
                .opacity(max(0, 2 * u - 1)).accessibilityHidden(u <= 0.5)
            }
          }
        } else {
          Text(verbatim: note(thread: threadSide))
            .translating(studio.letterPhase)
        }
      }.font(Tone.title(body)).lineSpacing(small ? 1 : 3).lineLimit(4)
        .minimumScaleFactor(0.72).frame(height: height, alignment: .top)
        .padding(.top, small ? 3 : 7)
    }.multilineTextAlignment(.center).frame(maxWidth: 480)
  }

  var body: some View {
    GeometryReader { geo in
      let size = geo.size
      let wide = size.width > 452 && size.width >= size.height * 1.04
      let small = size.height < (wide ? 318 : 480) || size.width < 345
      let large = !small && min(size.width, size.height) > 560
      let gap: CGFloat = wide ? min(66, size.width * 0.048) : small ? 9 : 19
      let art = wide ? min(size.height, size.width * 0.595) :
        min(size.width / 0.75, max(48, size.height - gap - (small ? 130 : large ? 279 : 225)))
      let layout = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
      layout {
        ShowArtwork(plate: plate, clock: clock).frame(width: art * 0.75, height: art)
        caption(small, large)
      }.frame(width: size.width, height: size.height)
    }.foregroundStyle(Tone.ink)
  }
}

// Keep the five thumbnails keyed by programme when the order changes.
private struct ProgrammeCover: View {
  let show: OfficialShow
  let side: CGFloat
  @EnvironmentObject private var studio: Studio
  @State private var image: UIImage?
  private var file: String? {
    switch show {
    case .first: StudioMoment.needle.path
    case .studio: StudioMoment.shelf.path
    case .nature: studio.plants.first { $0.sku == "CAB01" }?.comparisonImage
    case .light: studio.plants.first { $0.sku == "ANA09" }?.photo(true)
    case .meanings: studio.plants.first { $0.sku == "BEB07" }?.photo(false)
    }
  }
  var body: some View {
    ZStack {
      Tone.ink.opacity(0.055)
      if let image { Image(uiImage: image).resizable().scaledToFill() }
    }.frame(width: side, height: side)
      .clipShape(Circle()).accessibilityHidden(true)
      .task(id: show) {
        guard let file, let result = await Resources.load(file, 240), !Task.isCancelled else { return }
        image = result
      }
  }
}

private struct ProgrammeOrder: View {
  let narrow: Bool
  let short: Bool
  let previewShow: (OfficialShow) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var order: OfficialRun { studio.officialDraft }
  private var idle: OfficialRun? { studio.idleOfficial }
  private func change(_ update: (inout OfficialRun) -> Void) {
    var copy = order
    update(&copy)
    guard copy != order else { return }
    withAnimation(reduce ? .easeOut(duration: 0.14) : .timingCurve(0.22, 0.06, 0.22, 1, duration: 0.42)) {
      studio.editSeries(copy)
    }
  }
  private func label(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase)
  }
  private func arrow(_ show: OfficialShow, _ up: Bool, _ index: Int) -> some View {
    let enabled = up ? index > 0 : index + 1 < order.shows.count
    return Button { change { $0.move(show, by: up ? -1 : 1) } } label: {
      Image(systemName: up ? "chevron.up" : "chevron.down")
        .font(.subheadline.weight(.medium)).frame(width: 40, height: 44).contentShape(Rectangle())
    }.disabled(!enabled).opacity(enabled ? 1 : 0.16)
      .accessibilityLabel(studio.wording(up ? "上移" : "下移", up ? "Move up" : "Move down", up ? "Sposta su" : "Sposta giù") + " " + studio.text(show.title))
  }
  private func row(_ show: OfficialShow) -> some View {
    let index = order.shows.firstIndex(of: show)
    let selected = index != nil
    let removable = !selected || order.shows.count > 2
    let side: CGFloat = narrow ? 38 : short ? 44 : 58
    return HStack(spacing: 0) {
      Button { previewShow(show) } label: {
        HStack(spacing: 0) {
          ProgrammeCover(show: show, side: side)
            .overlay(alignment: .bottomTrailing) {
              if let index {
                Text(verbatim: String(index + 1)).font(.caption2.weight(.bold)).monospacedDigit()
                  .frame(width: 19, height: 19).background(Tone.gold, in: Circle()).offset(x: 3, y: 1)
              }
            }.padding(.trailing, narrow ? 9 : 15)
          VStack(alignment: .leading, spacing: 4) {
            label(studio.text(show.title)).font(Tone.title(narrow ? 15 : 19))
              .lineLimit(2).minimumScaleFactor(0.72).multilineTextAlignment(.leading)
            Text(verbatim: OfficialRun.single(show).durationText)
              .font(.caption.monospacedDigit()).opacity(0.71)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.accessibilityHint(studio.wording("预览这套展览", "Preview this exhibition", "Anteprima della mostra"))
      if let index {
        arrow(show, true, index)
        arrow(show, false, index)
      }
      Button { change { $0.toggle(show) } } label: {
        Image(systemName: selected ? "minus.circle" : "plus.circle.fill")
          .font(.title3).frame(width: 40, height: 44).contentShape(Rectangle())
      }.disabled(!removable).opacity(removable ? 1 : 0.18)
        .accessibilityLabel(studio.wording(selected ? "移除" : "添加", selected ? "Remove" : "Add", selected ? "Rimuovi" : "Aggiungi") + " " + studio.text(show.title))
    }.frame(minHeight: narrow || short ? 65 : 82)
      .padding(.leading, narrow ? 5 : 12).padding(.trailing, narrow ? 0 : 6)
      .background(Tone.ink.opacity(selected ? 0.055 : 0), in: RoundedRectangle(cornerRadius: 16))
      .accessibilityElement(children: .contain)
  }
  private var toolbar: some View {
    HStack(spacing: 10) {
      label(studio.text(order.title)).font(Tone.title(narrow || short ? 18 : 24))
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 0)
      Button { change { $0 = .all } } label: {
        HStack(spacing: 5) {
          Image(systemName: "arrow.counterclockwise")
          label(studio.wording("默认顺序", "Reset", "Reimposta"))
        }.font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.78).frame(minHeight: 40)
      }.disabled(order == .all).opacity(order == .all ? 0.45 : 1)
    }
  }
  var body: some View {
    VStack(spacing: short ? 0 : 6) {
      toolbar
      PageScroll(indicators: true) {
        VStack(alignment: .leading, spacing: short ? 4 : 7) {
          if let idle, idle.isSeries && idle != order {
            Button { change { $0 = idle } } label: {
              HStack(spacing: 6) {
                Image(systemName: "moon")
                label(studio.wording("载入闲置联展", "Load idle order", "Carica ordine in attesa"))
                Spacer(minLength: 1)
                Text(verbatim: idle.durationText).monospacedDigit()
                Image(systemName: "arrow.down.to.line")
              }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
            }.transition(.opacity)
          }
          ForEach(order.rows, id: \.self) { show in row(show) }
          label(studio.wording("点展名预览，选择 2 至 5 套按编号循环播放。顺序自动保存在本机。",
                               "Tap a title to preview. Choose 2 to 5 exhibitions to loop in order. The order is saved on this device.",
                               "Tocca un titolo per l’anteprima. Scegli da 2 a 5 mostre da ripetere in ordine. L’ordine si salva su questo dispositivo."))
            .font(.footnote).opacity(0.72).fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 7)
        }.padding(.vertical, 3)
      }.scrollBounceBehavior(.basedOnSize)
    }
  }
}

// The same stage plays in the picker and over the home deck. Only the
// picker exposes controls. An idle show never opens a settings sheet.
// Keep a tap, a hold and a swipe mutually exclusive, including on the
// last frame of a programme. The same view stays mounted while paused.
enum ShowAction {
  case souvenir(Bool), paper(Bool), stamp(Bool)
  case openGuide, closeGuide, read(Int), focus(StitchStop), visit
  case exit, toggle, step(Int), chapter(Int), seek(Double, animated: Bool)
}

final class ShowSurface: UIView {
  var send: ((ShowAction) -> Void)?
  override init(frame: CGRect) {
    super.init(frame: frame)
    let tap = UITapGestureRecognizer(target: self, action: #selector(leave))
    let hold = UILongPressGestureRecognizer(target: self, action: #selector(held))
    hold.minimumPressDuration = 0.42
    hold.allowableMovement = 14
    let pan = UIPanGestureRecognizer(target: self, action: #selector(swiped))
    pan.maximumNumberOfTouches = 1
    tap.require(toFail: hold)
    addGestureRecognizer(hold)
    addGestureRecognizer(pan)
    addGestureRecognizer(tap)
    isAccessibilityElement = true
    accessibilityTraits = [.button, .adjustable]
  }
  required init?(coder: NSCoder) { fatalError() }
  @objc private func leave() { send?(.exit) }
  @objc private func held(_ gesture: UILongPressGestureRecognizer) {
    if gesture.state == .began { send?(.toggle) }
  }
  @objc private func swiped(_ gesture: UIPanGestureRecognizer) {
    guard gesture.state == .ended else { return }
    let d = gesture.translation(in: self)
    if abs(d.x) > max(28, abs(d.y) * 1.15) { send?(.step(d.x < 0 ? 1 : -1)) }
  }
  override func accessibilityActivate() -> Bool { leave(); return true }
  override func accessibilityIncrement() { send?(.step(1)) }
  override func accessibilityDecrement() { send?(.step(-1)) }
  static func find(in root: UIView) -> ShowSurface? {
    if let surface = root as? ShowSurface { return surface }
    for child in root.subviews {
      if let found = find(in: child) { return found }
    }
    return nil
  }
}

private struct ShowGestures: UIViewRepresentable {
  let label: String
  let toggle: String
  let send: (ShowAction) -> Void
  func makeUIView(context: Context) -> ShowSurface { ShowSurface() }
  func updateUIView(_ uiView: ShowSurface, context: Context) {
    uiView.send = send
    uiView.accessibilityLabel = label
    if uiView.accessibilityCustomActions?.first?.name != toggle {
      uiView.accessibilityCustomActions = [UIAccessibilityCustomAction(name: toggle) { [weak uiView] _ in
        uiView?.send?(.toggle)
        return true
      }]
    }
  }
  static func dismantleUIView(_ uiView: ShowSurface, coordinator: ()) { uiView.send = nil }
}

// The clock drives the photograph, lamp, comparison, caption and needle.
// A tap glides to its mark. A drag takes over immediately from any glide.
private struct SceneRail: View {
  let page: ShowPage
  let fraction: Double
  let send: (ShowAction) -> Void
  @EnvironmentObject private var studio: Studio
  @GestureState private var tracking = false
  private var time: String {
    String(format: "%.1f / %d s", fraction * page.scene.seconds, Int(page.scene.seconds))
  }
  var body: some View {
    HStack(spacing: 4) {
      GeometryReader { geo in
        let travel = max(1, geo.size.width - 18)
        let x = travel * fraction
        ZStack(alignment: .leading) {
          Capsule().fill(Tone.ink.opacity(0.16)).frame(height: 4)
          Capsule().fill(Tone.ink).frame(width: 9 + x, height: 4)
          Circle().fill(Tone.gold).frame(width: 18, height: 18)
            .overlay(Circle().strokeBorder(Tone.ink, lineWidth: 1.5)).offset(x: x)
        }
        .frame(maxHeight: .infinity).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
          .updating($tracking) { value, state, _ in
            if abs(value.translation.width) > 2 { state = true }
          }
          .onChanged { value in
            if tracking || abs(value.translation.width) > 2 {
              send(.seek((value.location.x - 9) / travel, animated: false))
            }
          }
          .onEnded { value in
            send(.seek((value.location.x - 9) / travel, animated: !tracking && abs(value.translation.width) <= 2))
          })
      }.frame(height: 44)
      Text(verbatim: time).font(.caption.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.75)
        .frame(width: 67, alignment: .trailing)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(studio.wording("本幕进度", "Scene position", "Posizione nella scena"))
    .accessibilityValue(time)
    .accessibilityAdjustableAction { direction in
      send(.seek(fraction + (direction == .increment ? 0.1 : -0.1), animated: false))
    }
  }
}

// Draw the perforation in the transparent outline too, so it survives
// exporting the ticket by itself on either light or dark backgrounds.
private struct TicketOutline: Shape {
  func path(in rect: CGRect) -> Path {
    var p = Path(roundedRect: rect, cornerRadius: 13)
    for x in [rect.minX, rect.maxX] {
      let sign: CGFloat = x == rect.minX ? 1 : -1
      p.move(to: CGPoint(x: x, y: 511))
      p.addCurve(to: CGPoint(x: x, y: 533),
                 control1: CGPoint(x: x + sign * 14.67, y: 511),
                 control2: CGPoint(x: x + sign * 14.67, y: 533))
      p.closeSubpath()
    }
    return p
  }
}

// A fixed-size sheet serves both the live preview and the PNG. The image
// is fully decoded before printing, with no hosting controls in the file.
private struct TicketArt: View {
  let ticket: ShowTicket
  let photo: UIImage
  let title: String
  let lang: String
  var phase: Double = 0

  private var foreground: Color { ticket.green ? Tone.paper : Tone.ink }
  private var stock: Color { ticket.green ? Tone.ink : Tone.card }
  private func text(_ s: String) -> some View {
    Text(verbatim: s).lineLimit(1).minimumScaleFactor(0.58).translating(phase)
  }
  private var chapter: String {
    let show = ticket.page.show
    return show.chapters[show.section(at: ticket.page.slot)].name[lang] ?? ""
  }
  private var legend: String {
    guard let stop = ticket.stop else { return "MILANO" }
    switch lang {
    case "zh": return ["走线","配色","包边"][stop.rawValue]
    case "it": return ["Direzione","Colore","Bordatura"][stop.rawValue]
    default: return ["Direction","Colour","Edging"][stop.rawValue]
    }
  }
  private var seal: some View {
    ZStack {
      Circle().strokeBorder(foreground.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [2,3]))
      if let crop = ticket.detail {
        let factor = 60 / crop.width
        Image(uiImage: photo).resizable()
          .frame(width: 3 * factor, height: 4 * factor)
          .offset(x: (1.5 - crop.midX) * factor, y: (2 - crop.midY) * factor)
          .frame(width: 60, height: 60).clipShape(Circle())
      } else {
        Circle().fill(Tone.gold).padding(5)
        StoryMark().frame(width: 49, height: 15).foregroundStyle(Tone.ink).rotationEffect(.degrees(-14))
      }
    }.frame(width: 72, height: 72)
  }
  private var stub: some View {
    HStack(spacing: 17) {
      seal
      VStack(alignment: .leading, spacing: 7) {
        Text(verbatim: ticket.code).font(.system(size: 19, weight: .semibold, design: .monospaced))
        text(legend).font(.system(size: 15, weight: .medium))
      }
      Spacer(minLength: 4)
      VStack(alignment: .trailing, spacing: 8) {
        Text(verbatim: ticket.number).tracking(1.6).font(.system(size: 22, weight: .medium, design: .monospaced))
        if ticket.dated {
          Text(verbatim: ticket.day).tracking(1).font(.system(size: 13, weight: .regular, design: .monospaced))
            .transition(.opacity)
        }
      }
    }.padding(.horizontal, 27).frame(width: 384, height: 118)
      .foregroundStyle(foreground).background(stock)
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        StoryMark().frame(width: 118, height: 33)
        Spacer()
        Text(verbatim: "MILANO").tracking(4).font(.system(size: 14, weight: .semibold))
      }.padding(.horizontal, 28).frame(width: 384, height: 68)
        .foregroundStyle(foreground).background(stock)
      VStack(spacing: 0) {
        text(ticket.page.show.title[lang] ?? "").font(Tone.title(22))
          .frame(width: 332, height: 50)
        Image(uiImage: photo).resizable().scaledToFit()
          .frame(width: 240, height: 320)
          .clipShape(RoundedRectangle(cornerRadius: 7))
        text(title).font(Tone.title(25)).frame(width: 338, height: 39, alignment: .bottom)
        text(chapter).font(.system(size: 15, weight: .medium)).opacity(0.75)
          .frame(width: 328, height: 41, alignment: .top).padding(.top, 4)
      }.frame(width: 384, height: 454)
      stub
    }
    .frame(width: 384, height: 640)
    .foregroundStyle(Tone.ink).background(Tone.paper)
    .overlay {
      Path { p in
        p.move(to: CGPoint(x: 18, y: 522))
        p.addLine(to: CGPoint(x: 366, y: 522))
      }.stroke(ticket.green ? Tone.paper : Tone.ink.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [5,5]))
    }
    .clipShape(TicketOutline(), style: FillStyle(eoFill: true))
    .environment(\.colorScheme, .light)
    .environment(\.dynamicTypeSize, .medium)
  }

  @MainActor func printImage() async -> UIImage? {
    await Resources.render([], scale: 4) { self }
  }
}

private extension ShowTicket {
  func label(in plants: [Plant], language: String) -> String {
    if case .studio(let moment) = page.scene { return moment.title[language] ?? code }
    return plants.first { $0.sku == code }?.copy(language).name ?? code
  }
}

private struct TicketEditor: View {
  let ticket: ShowTicket
  var original: CollectedTicket? = nil
  let send: (ShowAction) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var photo: UIImage?
  @State private var output: PrintPNG?
  @State private var thumbnail: Image?
  @State private var failed = false
  @State private var retry = 0
  @State private var saving = false
  @State private var saveFailed = false

  @State private var edition: String?
  @State private var local = CardLanguage()
  @State private var showBook = false
  private var language: String { edition ?? original?.language ?? studio.lang }
  private var selection: String { original == nil ? studio.selectedLanguage : (local.pending ?? language) }
  private var progress: Double { original == nil ? studio.letterPhase : local.progress }
  private var copy: MenuCopy { MenuCopy(lang: language, ui: studio.menuCopy.ui) }
  private var title: String { ticket.label(in: studio.plants, language: language) }
  private var name: String { ticket.name(language) }
  private var motion: Animation {
    reduce ? .easeOut(duration: 0.14) : .timingCurve(0.25, 0.08, 0.18, 1, duration: 0.48)
  }
  private func text(_ zh: String, _ en: String, _ it: String) -> some View {
    Text(verbatim: copy.wording(zh, en, it)).lineLimit(1).minimumScaleFactor(0.65)
      .translating(progress)
  }
  @MainActor private func prepare() async {
    let key = name
    failed = false
    output = nil
    thumbnail = nil
    if photo == nil {
      let image = await Resources.load(ticket.path, 1920, retainPreview: false)
      guard !Task.isCancelled else { return }
      photo = image
    }
    guard let photo else { failed = true; return }
    // A rapid paper, language or date change supersedes the pending export.
    do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
    guard !Task.isCancelled, name == key else { return }
    let art = TicketArt(ticket: ticket, photo: photo, title: title, lang: language)
    guard let image = await art.printImage(), !Task.isCancelled,
          let bytes = await image.cardPNG() else {
      if !Task.isCancelled { failed = true }
      return
    }
    guard !Task.isCancelled, name == key else { return }
    output = PrintPNG(data: bytes, name: key)
    thumbnail = Image(uiImage: image)
    if ProcessInfo.processInfo.environment["TATATA_OFFICIAL_REPLAY"] == "1" {
      print("TicketReplay", ticket.code, language, ticket.green, ticket.dated,
            image.cgImage?.width ?? 0, image.cgImage?.height ?? 0, bytes.count)
      fflush(stdout)
    }
  }
  private func preview(_ size: CGSize) -> some View {
    let factor = max(0.01, min((size.width - 12) / 384, (size.height - 16) / 640))
    return ZStack {
      if let photo {
        TicketArt(ticket: ticket, photo: photo, title: title, lang: language, phase: progress)
          .scaleEffect(factor)
          .frame(width: 384 * factor, height: 640 * factor)
          .shadow(color: Tone.ink.opacity(0.13), radius: 5, y: 3)
          .accessibilityElement(children: .combine)
      } else if !failed { ProgressView() }
    }.frame(width: size.width, height: size.height)
      .animation(motion, value: ticket)
      .animation(motion, value: photo != nil)
  }
  private var header: some View {
    HStack(spacing: 3) {
      Button { send(.souvenir(false)) } label: {
        Image(systemName: "chevron.left").frame(width: 44, height: 44)
      }.accessibilityLabel(original == nil ? copy.wording("返回导读", "Back to guide", "Torna alla guida") : copy.wording("返回票册", "My tickets", "I miei biglietti"))
        .keyboardShortcut(.cancelAction)
      text("观展纪念票", "Souvenir ticket", "Biglietto ricordo").font(Tone.title(21))
      Spacer(minLength: 0)
      if original != nil {
        CardLanguageStrip(phase: local, language: language) { code in
          local.change(to: code, from: language, reduce: reduce) { edition = $0 }
        }
      } else { LanguageStrip() }
    }.frame(height: 44)
  }
  private var shareLabel: some View {
    HStack(spacing: 7) {
      Image(systemName: "square.and.arrow.up")
      text("分享", "Share", "Condividi")
    }.frame(maxWidth: .infinity, minHeight: 44).background(Tone.gold, in: Capsule())
  }
  @ViewBuilder private var actions: some View {
    if failed {
      Button { retry += 1 } label: {
        text("重新生成", "Try again", "Riprova").frame(maxWidth: .infinity, minHeight: 44)
          .background(Tone.gold, in: Capsule())
      }
    } else {
      let ready = output?.name == name && language == selection
      HStack(spacing: 10) {
        Button { saving = true } label: {
          HStack(spacing: 7) {
            Image(systemName: "arrow.down.to.line")
            text("保存", "Save", "Salva")
          }.frame(maxWidth: .infinity, minHeight: 44).background(Tone.ink.opacity(0.09), in: Capsule())
        }
        if let output, let thumbnail, ready {
          ShareLink(item: output, preview: SharePreview("Tatata", image: thumbnail)) { shareLabel }
        } else { shareLabel }
      }.disabled(!ready).opacity(ready ? 1 : 0.54)
        .animation(.easeOut(duration: 0.2), value: ready)
    }
  }
  private var record: CollectedTicket { CollectedTicket(ticket, language: language) }
  private var collection: some View {
    let saved = studio.ticketBook.tickets.contains(record)
    return HStack(spacing: 8) {
      Button {
        withAnimation(motion) { _ = studio.ticketBook.set(record, collected: true) }
      } label: {
        HStack(spacing: 6) {
          Image(systemName: saved ? "checkmark" : "bookmark").contentTransition(.opacity)
          if !studio.ticketBook.readable {
            text("票册不可用", "Unavailable", "Non disponibile")
          } else if saved {
            text("已收录", "Collected", "In raccolta")
          } else if original != nil {
            text("另存为新票", "Collect a copy", "Salva una copia")
          } else {
            text("收入票册", "Collect", "Aggiungi")
          }
        }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
      }.disabled(saved || language != selection || !studio.ticketBook.readable)
      if original == nil {
        Button { showBook = true } label: {
          HStack(spacing: 6) {
            Image(systemName: "rectangle.stack")
            text("我的票册", "My tickets", "I miei biglietti")
          }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
      }
    }.animation(motion, value: saved)
  }
  private var revisingDetail: Bool { original != nil && ticket.stop != nil }
  private var options: some View {
    VStack(spacing: 5) {
      if revisingDetail, let stop = ticket.stop {
        ChoiceRail(labels: [copy.wording("走线", "Direction", "Direzione"),
                            copy.wording("配色", "Colour", "Colore"),
                            copy.wording("包边", "Edging", "Bordatura")],
                   selected: stop.rawValue, phase: progress) {
          if let focus = StitchStop(rawValue: $0) { send(.focus(focus)) }
        }.frame(height: 46)
      }
      ChoiceRail(labels: [copy.wording("墨绿", "Forest", "Verde bosco"),
                          copy.wording("米白", "Ivory", "Avorio")],
                 selected: ticket.green ? 0 : 1, phase: progress) { send(.paper($0 == 0)) }
        .frame(height: 46)
      Toggle(isOn: Binding(get: { ticket.dated }, set: { send(.stamp($0)) })) {
        if original?.date != nil {
          text("印上原日期", "Keep original date", "Mantieni data originale")
        } else {
          text("印上今天的日期", "Print today’s date", "Stampa la data di oggi")
        }
      }.frame(height: 44).tint(Tone.ink).padding(.horizontal, 9)
      collection.frame(height: 44)
      actions.frame(height: 44)
    }.font(.subheadline.weight(.semibold)).frame(maxWidth: 400)
  }
  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 500
      VStack(spacing: short ? 3 : 10) {
        header
        GeometryReader { inner in
          let wide = inner.size.width >= 472 && inner.size.width > inner.size.height * 1.12
          let gap: CGFloat = short ? 6 : 16
          let size = CGSize(width: wide ? (inner.size.width - gap) * 0.48 : inner.size.width,
                            height: wide ? inner.size.height : max(1, inner.size.height - (revisingDetail ? 244 : 193) - gap))
          let layout = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
          layout {
            preview(size)
            if wide && inner.size.height < (revisingDetail ? 244 : 193) {
              PageScroll(indicators: true) { options }
            } else { options }
          }.frame(width: inner.size.width, height: inner.size.height)
        }
      }.frame(maxWidth: 960).padding(.horizontal, geo.size.width < 360 ? 12 : 22)
        .padding(.vertical, short ? 3 : 12).frame(maxWidth: .infinity)
    }.buttonStyle(TouchStyle()).foregroundStyle(Tone.ink)
      .background(Tone.paper.ignoresSafeArea())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: language)
      .task(id: name + "/" + String(retry)) { await prepare() }
      .onAppear { studio.ticketBook.refresh() }
      .fullScreenCover(isPresented: $showBook) { TicketShelf().environmentObject(studio) }
      .fileExporter(isPresented: $saving, document: output.map { PrintFile($0.data) },
                    contentType: .png, defaultFilename: name) { result in
        if case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled { saveFailed = true }
      }
      .alert(copy.wording("未能保存纪念票", "Couldn’t save ticket", "Salvataggio non riuscito"),
             isPresented: $saveFailed) {
        Button(copy.wording("好", "OK", "OK")) {}
      }
      .accessibilityAction(.escape) { send(.souvenir(false)) }
  }
}

// Ticket thumbnails keep their printed language. Only the shelf controls
// follow the current interface language.
private struct TicketThumbnail: View {
  let ticket: ShowTicket
  let title: String
  let language: String
  @State private var photo: UIImage?

  var body: some View {
    Color.clear.aspectRatio(384.0 / 640.0, contentMode: .fit)
      .overlay {
        GeometryReader { geo in
          if let photo {
            TicketArt(ticket: ticket, photo: photo, title: title, lang: language)
              .scaleEffect(geo.size.width / 384, anchor: .topLeading)
              .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
              .transition(.opacity)
          } else {
            RoundedRectangle(cornerRadius: 10).fill(Tone.ink.opacity(0.04))
          }
        }
      }
      .shadow(color: Tone.ink.opacity(0.12), radius: 5, y: 3)
      .task(id: ticket.path) {
        let result = await Resources.load(ticket.path, 480, retainPreview: false)
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.18)) { photo = result }
      }
      .onDisappear { photo = nil }
  }
}

private struct CollectedEditor: View {
  let record: CollectedTicket
  @State var draft: ShowTicket
  let close: () -> Void

  var body: some View {
    TicketEditor(ticket: draft, original: record) { action in
      switch action {
      case .souvenir(false): close()
      case .paper(let green): draft.green = green
      case .stamp(let enabled): draft.dated = enabled
      case .focus(let stop): if draft.stop != nil { draft.stop = stop }
      default: break
      }
    }
  }
}

// Keep the photograph, the original scene and its particular edition
// together through a crossfade, even when two tickets show the same plant.
private struct TicketFrame {
  let entry: TicketProgramme.Entry
  let plate: ShowPlate
  let printPhoto: UIImage

  @MainActor static func load(_ entry: TicketProgramme.Entry, plants: [Plant]) async -> Self? {
    let ticket = entry.ticket
    guard let plate = await ShowPlate.load(ticket.page, plants: plants), !Task.isCancelled else { return nil }
    let photo: UIImage
    switch plate.scene {
    case .piece(_, .pot), .piece(_, .message):
      // The first scene shows the pot. The ticket is always the embroidery.
      guard let leaf = await Resources.load(ticket.path, 1920, retainPreview: false),
            !Task.isCancelled else { return nil }
      photo = leaf
    default: photo = plate.photo
    }
    return Self(entry: entry, plate: plate, printPhoto: photo)
  }
}

private struct TicketDetail: View {
  let frame: TicketFrame
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var revealed = false
  private var ticket: ShowTicket { frame.entry.ticket }
  private var site: StitchSite? {
    guard let stop = ticket.stop else { return nil }
    return StitchTour.tours[ticket.code]?[stop]
  }
  private var label: String {
    guard let stop = ticket.stop else { return studio.wording("工作室幕后", "Behind the scenes", "Dietro le quinte") }
    return [studio.wording("走线", "Direction", "Direzione"),
            studio.wording("配色", "Colour", "Colore"),
            studio.wording("包边", "Edging", "Bordatura")][stop.rawValue] + "  ·  5.8×"
  }
  private var note: String {
    if case .studio(let moment) = ticket.page.scene { return studio.text(moment.behindTheScenes) }
    return site.map { studio.text($0.note) } ?? ""
  }

  // The circular window uses the same centre and short edge as the seal.
  // Request tiles in the unscaled 3:4 canvas, then clip after magnifying.
  private func seal(_ site: StitchSite, diameter: CGFloat) -> some View {
    let size = CGSize(width: diameter, height: diameter / 0.75)
    let shift = site.offset(in: size)
    return ZStack {
      Image(uiImage: frame.printPhoto).resizable()
      MagnifiedDetail(path: ticket.path, size: size, zoom: StitchSite.zoom, shift: shift)
    }
    .frame(width: size.width, height: size.height).scaleEffect(StitchSite.zoom).offset(shift)
    .frame(width: diameter, height: diameter).clipShape(Circle())
    .padding(6)
    .overlay(Circle().strokeBorder(Tone.ink.opacity(0.52), style: StrokeStyle(lineWidth: 1.2, dash: [2, 4])))
    .scaleEffect(revealed || reduce ? 1 : 0.88)
    .opacity(revealed ? 1 : 0)
    .onAppear {
      withAnimation(reduce ? .easeOut(duration: 0.15) : .timingCurve(0.2, 0.11, 0.18, 1, duration: 0.83)) {
        revealed = true
      }
    }
  }

  private func pair(_ size: CGSize) -> some View {
    let lang = frame.entry.print.language
    let gap: CGFloat = size.width < 345 ? 12 : 22
    let width = min(size.height * 0.6, site == nil ? size.width : (size.width - gap) * 0.47)
    return HStack(spacing: gap) {
      TicketArt(ticket: ticket, photo: frame.printPhoto,
                title: ticket.label(in: studio.plants, language: lang), lang: lang)
        .scaleEffect(width / 384)
        .frame(width: width, height: width / 0.6)
        .shadow(color: Tone.ink.opacity(0.16), radius: 5, y: 3)
      if let site {
        seal(site, diameter: max(1, min(width * 1.15, size.width - width - gap) - 12))
      }
    }.accessibilityElement(children: .ignore)
      .accessibilityLabel(ticket.label(in: studio.plants, language: lang) + " · " + lang.uppercased())
  }
  private func caption(tight: Bool, large: Bool) -> some View {
    VStack(spacing: tight ? 5 : 12) {
      Text(verbatim: label).translating(studio.letterPhase)
        .font(.caption.weight(.semibold)).tracking(1.3).lineLimit(1).minimumScaleFactor(0.65)
      Text(verbatim: ticket.label(in: studio.plants, language: studio.lang)).translating(studio.letterPhase)
        .font(Tone.title(tight ? 19 : large ? 34 : 26)).lineLimit(tight ? 1 : 2).minimumScaleFactor(0.56)
        .frame(height: tight ? 27 : large ? 82 : 62).accessibilityAddTraits(.isHeader)
      Capsule().fill(Tone.gold).frame(width: tight ? 28 : 40, height: 3)
      Text(verbatim: note).translating(studio.letterPhase)
        .font(Tone.title(tight ? 15 : large ? 21 : 17)).lineSpacing(tight ? 2 : 3)
        .lineLimit(9).minimumScaleFactor(0.67)
        .frame(maxWidth: 460, maxHeight: .infinity, alignment: .top)
    }.multilineTextAlignment(.center).padding(.bottom, tight ? 5 : 8)
  }
  var body: some View {
    GeometryReader { geo in
      let size = geo.size
      let wide = size.width > 452 && size.width >= size.height * 1.1
      let large = size.width >= 660 && size.height >= 485
      let tight = size.height < (wide ? 324 : 468) || size.width < 325
      let gap: CGFloat = tight ? 10 : large ? 38 : 20
      let w = wide ? (size.width - gap) * (site == nil ? 0.4 : 0.53) : size.width
      let h = wide ? size.height : max(40, size.height - gap - (tight ? 177 : large ? 302 : 248))
      let layout = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
      layout {
        pair(CGSize(width: w, height: h)).frame(width: w, height: h)
        caption(tight: tight, large: large)
          .frame(maxWidth: .infinity, maxHeight: wide ? min(size.height, tight ? 166 : large ? 300 : 248) : .infinity)
      }.frame(width: size.width, height: size.height)
    }
  }
}

private struct TicketProjection: View {
  @State var programme: TicketProgramme
  let close: () -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @State private var playing = true
  @State private var clock = OfficialClock()
  @State private var frame: TicketFrame?
  @State private var detail = false
  @State private var failed = false
  @State private var retry = 0

  private struct Request: Equatable { let index, retry: Int }
  private var ready: Bool { frame?.entry.print == programme.current.print && !failed }
  private var motion: Animation {
    reduce ? .easeOut(duration: 0.15) : .timingCurve(0.23, 0.07, 0.19, 1, duration: 0.55)
  }
  private var back: String { studio.wording("回到票册", "Back to tickets", "Torna ai biglietti") }
  private var toggleLabel: String {
    playing ? studio.wording("暂停", "Pause", "Pausa") : studio.wording("继续", "Resume", "Riprendi")
  }
  private func updateClock() {
    if ready && playing && phase == .active { clock.resume(at: CACurrentMediaTime()) }
    else { clock.pause(at: CACurrentMediaTime()) }
  }
  private func present(_ next: TicketFrame) {
    var position = OfficialClock()
    if !playing && !programme.detail { position.seek(to: 0.45, in: next.plate.scene) }
    withAnimation(motion) {
      frame = next
      detail = programme.detail
    }
    clock = position
    updateClock()
    if ProcessInfo.processInfo.environment["TATATA_OFFICIAL_REPLAY"] == "1" {
      print("ProjectionReplay", programme.index, next.entry.ticket.code, detail ? "ticket" : "scene",
            next.entry.print.language, playing ? "play" : "pause"); fflush(stdout)
    }
  }
  private func change(_ edit: (inout TicketProgramme) -> Void) {
    clock.pause(at: CACurrentMediaTime())
    edit(&programme)
    failed = false
    if let frame, ready { present(frame) }
  }
  private func toggle() {
    playing.toggle()
    updateClock()
  }
  private func perform(_ action: ShowAction) {
    switch action {
    case .exit: close()
    case .toggle: toggle()
    case .step(let step) where programme.entries.count > 1: change { $0.move(step) }
    default: break
    }
  }
  @MainActor private func load() async {
    guard !ready else { return }
    let target = programme.current
    let result = await TicketFrame.load(target, plants: studio.plants)
    guard !Task.isCancelled, target.print == programme.current.print else { return }
    guard let result else { failed = true; return }
    present(result)
  }
  @MainActor private func advance(from start: Double?) async {
    guard let start, ready else { return }
    let remaining = max(0, programme.seconds - clock.elapsed(at: CACurrentMediaTime()))
    do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
    guard !Task.isCancelled, clock.started == start, phase == .active, ready, playing else { return }
    change { $0.advance() }
  }
  private var header: some View {
    HStack(spacing: 4) {
      Button(action: close) {
        Image(systemName: "chevron.left").frame(width: 44, height: 44)
      }.keyboardShortcut(.cancelAction).accessibilityLabel(back)
      Text(verbatim: String(format: "%02d / %02d", programme.index + 1, programme.entries.count))
        .font(.subheadline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.65)
      Spacer(minLength: 0)
      LanguageStrip()
    }.frame(height: 44)
  }
  private func skip(_ forward: Bool) -> some View {
    Button { perform(.step(forward ? 1 : -1)) } label: {
      Image(systemName: forward ? "forward.end.fill" : "backward.end.fill")
        .frame(width: 44, height: 44).contentShape(Rectangle())
    }.keyboardShortcut(forward ? .rightArrow : .leftArrow, modifiers: [])
      .accessibilityLabel(forward ? studio.wording("下一张票", "Next ticket", "Biglietto successivo") :
                            studio.wording("上一张票", "Previous ticket", "Biglietto precedente"))
  }
  private var controls: some View {
    HStack(spacing: 0) {
      ChoiceRail(labels: [studio.wording("原展", "Scene", "Scena"),
                          studio.wording("票根", "Ticket", "Biglietto")],
                 selected: programme.detail ? 1 : 0, phase: studio.letterPhase) { value in
        change { $0.showDetail(value == 1) }
      }.frame(maxWidth: 320, maxHeight: 46).disabled(!ready)
      Spacer(minLength: 4)
      if programme.entries.count > 1 { skip(false) }
      Button(action: toggle) {
        Image(systemName: playing ? "pause.fill" : "play.fill")
          .contentTransition(.opacity).frame(width: 44, height: 44)
          .background(Tone.gold, in: Circle())
      }.accessibilityLabel(toggleLabel).keyboardShortcut(.space, modifiers: [])
      if programme.entries.count > 1 { skip(true) }
    }.frame(maxWidth: 510).frame(height: 46)
  }
  private var stage: some View {
    ZStack {
      if let frame {
        Group {
          if detail { TicketDetail(frame: frame) }
          else { ShowSceneView(plate: frame.plate, clock: clock) }
        }.id(frame.entry.print).transition(.opacity)
      } else if !failed { ProgressView() }
      ShowGestures(label: back, toggle: toggleLabel, send: perform)
      if failed {
        Button { failed = false; retry += 1 } label: {
          Text(verbatim: studio.wording("重新加载", "Retry", "Riprova")).translating(studio.letterPhase)
            .padding(14).background(Tone.gold, in: Capsule())
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private var progress: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: clock.started == nil)) { _ in
      let u = ready ? min(1, clock.elapsed(at: CACurrentMediaTime()) / programme.seconds) : 0
      GeometryReader { geo in
        Capsule().fill(Tone.ink.opacity(0.09))
          .overlay(alignment: .leading) {
            Capsule().fill(Tone.ink.opacity(0.72)).frame(width: geo.size.width * u)
          }
      }
    }.frame(maxWidth: 510).frame(height: 2).accessibilityHidden(true)
  }
  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 500
      VStack(spacing: short ? 5 : 14) {
        header
        stage
        progress
        controls
      }.padding(.horizontal, geo.size.width < 375 ? 12 : 22)
        .padding(.vertical, short ? 3 : 12)
        .frame(maxWidth: 1200).frame(maxWidth: .infinity)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .task(id: Request(index: programme.index, retry: retry)) { await load() }
      .task(id: clock.started) { await advance(from: clock.started) }
      .onChange(of: phase) { _, _ in updateClock() }
      .accessibilityAction(.escape, close)
  }
}

struct TicketShelf: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @State private var filter = 0
  @State private var opened: CollectedTicket?
  @State private var removing: CollectedTicket?

  @State private var order: TicketOrder?
  @State private var programme: TicketProgramme?
  @State private var unavailable = false
  private var selecting: Bool { order != nil }
  private var hidden: Bool { opened != nil || programme != nil }

  private func select(_ record: CollectedTicket) {
    withAnimation(motion) {
      if selecting { order?.toggle(record) }
      else { opened = record }
    }
  }
  private func play() {
    guard let order else { return }
    studio.ticketBook.refresh()
    guard let show = order.programme(in: studio.ticketBook, filter: filter, plants: studio.plants)
    else { unavailable = true; return }
    withAnimation(motion) { programme = show }
  }
  private var screeningButton: some View {
    Button {
      withAnimation(motion) { order = selecting ? nil : TicketOrder() }
    } label: {
      Image(systemName: selecting ? "xmark" : "play.rectangle")
        .font(.title3).contentTransition(.opacity)
        .frame(width: 44, height: 44)
        .background(selecting ? Tone.ink.opacity(0.08) : Tone.gold, in: Circle())
    }.accessibilityLabel(selecting ? studio.wording("结束选票", "Stop selecting", "Fine selezione") :
                           studio.wording("票册放映", "Ticket show", "Proiezione dei biglietti"))
  }
  private func footer(_ order: TicketOrder) -> some View {
    let count = order.chosen.count
    return HStack(spacing: 8) {
      Group {
        if count == 0 {
          text("按顺序点选", "Tap in order", "Scegli in ordine")
        } else {
          Button { withAnimation(motion) { self.order = TicketOrder() } } label: {
            HStack(spacing: 5) {
              Image(systemName: "arrow.counterclockwise")
              text("清空选择", "Clear selection", "Deseleziona")
            }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
          }
        }
      }.frame(maxWidth: .infinity)
      Button(action: play) {
        HStack(spacing: 6) {
          Image(systemName: "play.fill").font(.caption)
          if count == 0 {
            text("放映全部", "Play all", "Riproduci tutti")
          } else {
            text("放映所选", "Play selection", "Riproduci")
            Text(verbatim: String(count)).monospacedDigit().contentTransition(.numericText())
          }
        }.frame(maxWidth: .infinity, minHeight: 44).background(Tone.gold, in: Capsule())
      }.disabled(count == 0 && studio.ticketBook.filtered(filter).isEmpty)
    }.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.68)
      .frame(maxWidth: 475).frame(height: 44).padding(.bottom, 5)
      .transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 8)))
  }
  private func badge(_ rank: Int?) -> some View {
    ZStack {
      Circle().fill(rank == nil ? Tone.paper : Tone.gold)
        .overlay(Circle().strokeBorder(Tone.ink.opacity(0.45), lineWidth: 1))
      if let rank {
        Text(verbatim: String(rank + 1)).font(.subheadline.bold().monospacedDigit())
          .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
      } else {
        Image(systemName: "plus").font(.subheadline)
      }
    }.frame(width: 30, height: 30).frame(width: 44, height: 44)
      .accessibilityHidden(true)
  }

  private var motion: Animation {
    reduce ? .easeOut(duration: 0.15) : .timingCurve(0.26, 0.08, 0.19, 1, duration: 0.42)
  }
  private func text(_ zh: String, _ en: String, _ it: String) -> some View {
    Text(verbatim: studio.wording(zh, en, it)).translating(studio.letterPhase)
  }
  private var header: some View {
    HStack(spacing: 4) {
      Button {
        if selecting { withAnimation(motion) { order = nil } }
        else { dismiss() }
      } label: {
        Image(systemName: "chevron.left").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      Group {
        if selecting { text("票册放映", "Ticket show", "Proiezione") }
        else { text("我的票册", "My tickets", "I miei biglietti") }
      }
        .font(Tone.title(22)).lineLimit(1).minimumScaleFactor(0.61)
      Spacer(minLength: 0)
      LanguageStrip()
    }.frame(height: 44)
  }
  private var choices: some View {
    ChoiceRail(labels: [studio.wording("全部", "All", "Tutti"),
                        studio.wording("绣叶", "Leaves", "Foglie"),
                        studio.wording("工作室", "Studio", "Studio")],
               selected: filter, phase: studio.letterPhase) { value in
      withAnimation(motion) { filter = value }
    }.frame(maxWidth: 475).frame(height: 46)
  }
  private var empty: some View {
    VStack(spacing: 14) {
      Image(systemName: "ticket").font(.system(size: 38, weight: .light))
      if !studio.ticketBook.readable {
        text("暂时无法读取票册，原有内容已保留。", "Your tickets couldn’t be read. They’re still on this device.",
             "Impossibile leggere i biglietti. Sono ancora sul dispositivo.")
      } else if studio.ticketBook.tickets.isEmpty {
        text("还没有纪念票", "No tickets yet", "Ancora nessun biglietto").font(Tone.title(22))
        text("在官方主题展中长按暂停，点书本打开导读，再点票形图标，选择「收入票册」。",
             "Hold to pause a Tatata exhibition. Open the guide, tap the ticket and choose “Collect”.",
             "Tieni premuta la mostra Tatata per metterla in pausa. Apri la guida, tocca il biglietto e scegli “Aggiungi”.")
          .font(.subheadline).lineSpacing(4).opacity(0.76)
      } else {
        text("这一类还没有票", "No tickets in this category", "Nessun biglietto in questa categoria")
      }
    }.multilineTextAlignment(.center).frame(maxWidth: 400).padding(.horizontal, 12)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private func item(_ record: CollectedTicket) -> some View {
    let ticket = record.restore(studio.plants)
    let title = ticket.map { $0.label(in: studio.plants, language: record.language) } ?? record.subject
    let rank = order?.chosen.firstIndex(of: record)
    return VStack(spacing: 1) {
      Button {
        select(record)
      } label: {
        if let ticket {
          TicketThumbnail(ticket: ticket, title: title, language: record.language)
            .overlay {
              if rank != nil {
                RoundedRectangle(cornerRadius: 9).strokeBorder(Tone.gold, lineWidth: 3)
              }
            }.contentShape(Rectangle())
        } else {
          Color.clear.aspectRatio(0.6, contentMode: .fit).overlay {
            text("作品暂不可用", "Unavailable", "Non disponibile").font(.footnote)
          }
        }
      }.disabled(ticket == nil)
        .accessibilityAddTraits(rank == nil ? [] : .isSelected)
        .accessibilityLabel(title + " · " + record.language.uppercased())
        .accessibilityValue((ticket?.number ?? "") + " " + (record.date ?? ""))
      HStack(spacing: 2) {
        Text(verbatim: (ticket?.code ?? "—") + " · " + record.language.uppercased())
          .font(.caption.monospaced().weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 0)
        if selecting {
          Button { select(record) } label: { badge(rank).contentShape(Rectangle()) }
            .disabled(ticket == nil)
            .accessibilityLabel(title)
            .accessibilityValue(rank.map { String($0 + 1) } ?? "")
            .accessibilityAddTraits(rank == nil ? [] : .isSelected)
        } else {
          Button { removing = record } label: {
            Image(systemName: "trash").font(.subheadline).frame(width: 44, height: 44)
              .contentShape(Rectangle())
          }.accessibilityLabel(studio.wording("移除", "Remove", "Rimuovi") + " " + title)
        }
      }.foregroundStyle(Tone.ink.opacity(0.75))
    }
  }
  @ViewBuilder private var pages: some View {
    let shown = studio.ticketBook.filtered(filter)
    if shown.isEmpty { empty }
    else {
      PageScroll(indicators: true) {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 126, maximum: 224), spacing: 18)], spacing: 16) {
          ForEach(shown) { record in item(record) }
        }.padding(.horizontal, 7).padding(.vertical, 12)
      }.id(filter)
    }
  }

  var body: some View {
    GeometryReader { geo in
      VStack(spacing: geo.size.height < 500 ? 4 : 12) {
        header
        HStack(spacing: 9) {
          choices
          if !studio.ticketBook.tickets.isEmpty || selecting { screeningButton }
        }
        pages
        if let order { footer(order) }
      }.padding(.horizontal, geo.size.width < 375 ? 12 : 22)
        .padding(.top, geo.size.height < 500 ? 3 : 12)
        .frame(maxWidth: 1040).frame(maxWidth: .infinity)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
      .disabled(hidden).allowsHitTesting(!hidden).accessibilityHidden(hidden)
      .overlay {
        if let programme {
          TicketProjection(programme: programme) {
            withAnimation(motion) { self.programme = nil }
          }.transition(.opacity)
        } else if let opened, let ticket = opened.restore(studio.plants) {
          CollectedEditor(record: opened, draft: ticket) {
            withAnimation(motion) { self.opened = nil }
          }.id(opened).transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 13)))
        }
      }
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .statusBarHidden(programme != nil || studio.hidesSystemBars)
      .persistentSystemOverlays(programme != nil || studio.hidesSystemBars ? .hidden : .automatic)
      .onAppear {
        studio.ticketBook.refresh()
        if let replay = studio.replayTickets {
          order = replay
          play()
        }
      }
      .onChange(of: studio.ticketBook.tickets) { _, available in order?.retain(available) }
      .alert(studio.wording("所选纪念票暂不可用", "Selected tickets unavailable", "Biglietti selezionati non disponibili"),
             isPresented: $unavailable) {
        Button(studio.wording("好", "OK", "OK")) {}
      }
      .onChange(of: phase) { _, value in if value == .active { studio.ticketBook.refresh() } }
      .alert(studio.wording("从票册移除这张票？", "Remove this ticket?", "Rimuovere il biglietto?"),
             isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
             presenting: removing) { record in
        Button(studio.wording("移除", "Remove", "Rimuovi"), role: .destructive) {
          withAnimation(motion) { _ = studio.ticketBook.set(record, collected: false) }
        }
        Button(studio.wording("取消", "Cancel", "Annulla"), role: .cancel) {}
      } message: { _ in
        Text(studio.wording("已导出的图片会保留。", "Your exported images will be kept.", "Le immagini esportate verranno conservate."))
      }
  }
}

private struct ShowGuideReader: View {
  let guide: ShowGuide
  let origin: ShowPage
  let send: (ShowAction) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var page: ShowPage { guide.page }
  private var motion: Animation {
    reduce ? .easeOut(duration: 0.15) : .timingCurve(0.25, 0.08, 0.18, 1, duration: 0.46)
  }
  private var labels: [String] {
    [studio.wording("走线", "Direction", "Direzione"), studio.wording("配色", "Colour", "Colore"),
     studio.wording("包边", "Edging", "Bordatura")]
  }
  private func text(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase)
  }
  private func header(compact: Bool) -> some View {
    HStack(spacing: 4) {
      Button { send(.closeGuide) } label: {
        Image(systemName: "chevron.left").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.wording("回到暂停处", "Back to paused scene", "Torna alla pausa"))
        .keyboardShortcut(.cancelAction)
      text(compact ? studio.wording("导读", "Guide", "Guida") :
             studio.wording("随展导读", "Exhibition guide", "Guida alla mostra"))
        .font(Tone.title(22)).lineLimit(1).minimumScaleFactor(0.62)
      Spacer(minLength: 0)
      Button { send(.souvenir(true)) } label: {
        Image(systemName: "ticket").font(.title3).frame(width: 44, height: 44).contentShape(Rectangle())
      }.accessibilityLabel(studio.wording("观展纪念票", "Souvenir ticket", "Biglietto ricordo"))
      LanguageStrip()
    }.frame(height: 44)
  }
  private func arrow(_ forward: Bool) -> some View {
    Button { send(.read(forward ? 1 : -1)) } label: {
      Image(systemName: forward ? "chevron.right" : "chevron.left")
        .frame(width: 44, height: 44).contentShape(Rectangle())
    }.keyboardShortcut(forward ? .rightArrow : .leftArrow, modifiers: [])
      .accessibilityLabel(forward ? studio.wording("下一页", "Next page", "Pagina successiva")
                                 : studio.wording("上一页", "Previous page", "Pagina precedente"))
  }
  private var footer: some View {
    HStack(spacing: 0) {
      arrow(false)
      Text(verbatim: String(format: "%02d / %02d", guide.index + 1, guide.pages.count))
        .font(.subheadline.monospacedDigit()).frame(width: 62)
      arrow(true)
      Spacer(minLength: 5)
      Button { send(.visit) } label: {
        HStack(spacing: 7) {
          Image(systemName: origin == page ? "arrow.uturn.backward" : "viewfinder")
          text(origin == page ? studio.wording("回到暂停处", "Back to scene", "Torna alla scena") :
               studio.wording("看这一幕", "Go to scene", "Vai alla scena"))
            .lineLimit(1).minimumScaleFactor(0.65)
        }.font(.subheadline.weight(.semibold))
          .padding(.horizontal, 10).frame(maxWidth: 178, minHeight: 44).background(Tone.gold, in: Capsule())
      }.keyboardShortcut(.defaultAction)
    }.frame(maxWidth: 570)
  }
  private func pair(_ plant: Plant, _ site: StitchSite, size: CGSize) -> some View {
    let h = min(size.height, max(0, size.width - 10) / 1.5)
    let box = CGSize(width: h * 0.75, height: h)
    let crop = FieldStudy.window(site, in: box)
    let shift = site.offset(in: box)
    let mask = RoundedRectangle(cornerRadius: min(21, h * 0.072), style: .continuous)
    return HStack(spacing: 10) {
      Shot(plant.foliage, size: 880, fill: false).frame(width: box.width, height: h)
        .overlay {
          RoundedRectangle(cornerRadius: 3).fill(Tone.gold.opacity(0.16))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Tone.gold, lineWidth: 2))
            .shadow(color: Tone.ink.opacity(0.9), radius: 2)
            .frame(width: crop.width, height: crop.height)
            .position(x: crop.midX, y: crop.midY)
            .animation(reduce ? nil : motion, value: guide.stop)
        }.clipShape(mask)
      ZStack {
        Shot(plant.foliage, size: 1920)
        MagnifiedDetail(path: plant.foliage, size: box, zoom: StitchSite.zoom, shift: shift)
          .allowsHitTesting(false)
      }
      .frame(width: box.width, height: h)
      .scaleEffect(StitchSite.zoom).offset(shift)
      .clipShape(mask).id(guide.stop).transition(.opacity)
      .overlay(alignment: .bottomTrailing) {
        Text(verbatim: "5.8×").font(.caption2.weight(.semibold)).padding(.horizontal, 8)
          .padding(.vertical, 4).background(Tone.paper.opacity(0.92), in: Capsule()).padding(7)
      }
    }.accessibilityElement(children: .ignore)
      .accessibilityLabel(labels[guide.stop.rawValue] + " · 5.8×")
  }
  @ViewBuilder private func art(_ size: CGSize, plant: Plant?, site: StitchSite?) -> some View {
    if let plant, let site {
      pair(plant, site, size: size)
    } else if case .studio(let moment) = page.scene {
      Shot(moment.path, size: 1920, fill: false).aspectRatio(0.75, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityLabel(studio.text(moment.title))
    }
  }
  private func copy(plant: Plant?, site: StitchSite?, tight: Bool, large: Bool) -> some View {
    let marker: String, title: String, body: String
    if case .studio(let moment) = page.scene {
      marker = "TATATA  ·  MILANO"
      title = studio.text(moment.title)
      body = studio.text(moment.behindTheScenes)
    } else {
      var section = studio.text(page.show.tab)
      // Some works appear twice within a show, first in the pot and
      // then in close-up. Distinguish their destinations before jumping.
      switch page.scene {
      case .piece(_, .pot): section += "  ·  " + studio.wording("盆栽", "Pot", "Vaso")
      case .piece(_, .detail): section += "  ·  " + studio.wording("特写", "Detail", "Dettaglio")
      default: break
      }
      marker = (plant?.sku ?? "") + "  ·  " + section.uppercased()
      title = plant?.copy(studio.lang).name ?? ""
      body = site.map { studio.text($0.note) } ?? ""
    }
    let heading: CGFloat = tight ? 20 : large ? 35 : 26
    return VStack(spacing: tight ? 4 : large ? 17 : 10) {
      text(marker).font(.caption.weight(.semibold)).tracking(1.3).lineLimit(1).minimumScaleFactor(0.6)
        .opacity(0.75)
      text(title).font(Tone.title(heading)).lineLimit(tight ? 1 : 2).minimumScaleFactor(0.55)
        .frame(height: heading * (tight ? 1.33 : 2.4)).accessibilityAddTraits(.isHeader)
      if site != nil {
        ChoiceRail(labels: labels, selected: guide.stop.rawValue, phase: studio.letterPhase) {
          if let stop = StitchStop(rawValue: $0) { send(.focus(stop)) }
        }.frame(maxWidth: 395).frame(height: 46)
      } else {
        Capsule().fill(Tone.gold).frame(width: 36, height: 3).padding(.vertical, tight ? 3 : 8)
      }
      text(body).font(Tone.title(tight ? 15 : large ? 21 : 18))
        .lineSpacing(tight ? 2 : 4).lineLimit(9).minimumScaleFactor(0.70)
        .frame(maxWidth: 465, maxHeight: .infinity, alignment: .top)
        .id(guide.stop).transition(.opacity)
    }.multilineTextAlignment(.center)
  }
  private func spread(_ size: CGSize) -> some View {
    let plant = studio.plants.first { $0.sku == page.scene.sku }
    let site = plant.flatMap { StitchTour.tours[$0.sku]?[guide.stop] }
    let wide = size.width > 452 && size.width >= size.height * 1.12
    let large = size.width >= 660 && size.height >= 485
    let tight = size.height < (wide ? 324 : 468) || size.width < 325
    let gap: CGFloat = tight ? 10 : large ? 38 : 20
    let width = wide ? (size.width - gap) * (tight ? 0.45 : 0.52) : size.width
    let height = wide ? size.height : min(size.width * 0.78, max(45, size.height - gap - (tight ? 167 : large ? 322 : 237)))
    let image = CGSize(width: width, height: height)
    let layout = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
    return layout {
      art(image, plant: plant, site: site).frame(width: width, height: height)
      copy(plant: plant, site: site, tight: tight, large: large)
        .frame(maxWidth: .infinity, maxHeight: wide ? min(size.height, large ? 360 : 288) : .infinity)
    }.frame(width: size.width, height: size.height)
      .animation(motion, value: guide.stop)
  }
  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 500
      VStack(spacing: short ? 3 : 10) {
        header(compact: geo.size.width < 445)
        GeometryReader { proxy in
          spread(proxy.size).id(page).transition(.opacity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 24).onEnded { drag in
              let d = drag.translation
              if abs(d.width) > max(32, abs(d.height)) { send(.read(d.width < 0 ? 1 : -1)) }
            })
        }
        footer
      }
      .frame(maxWidth: 1150).padding(.horizontal, geo.size.width < 360 ? 12 : short ? 18 : 23)
      .padding(.vertical, short ? 3 : 12).frame(maxWidth: .infinity)
    }
    .foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
    .animation(motion, value: page)
    .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
    .accessibilityAction(.escape) { send(.closeGuide) }
  }
}

struct OfficialGallery: View {
  let preview: Bool
  let run: OfficialRun?
  @State private var editingSeries: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @State private var page: ShowPage
  @State private var plate: ShowPlate?
  @State private var clock = OfficialClock()
  @State private var playing = true
  @State private var failed = false
  @State private var retry = 0
  @State private var guide: ShowGuide?
  @State private var ticket: ShowTicket?
  @State private var glide: Task<Void, Never>?

  init(show: OfficialShow, preview: Bool, run: OfficialRun? = nil, editSeries: Bool = false) {
    self.preview = preview
    self.run = preview ? nil : run
    _editingSeries = State(initialValue: preview && editSeries)
    _page = State(initialValue: ShowPage(show: show, slot: 0))
  }
  private struct Request: Equatable { let page: ShowPage; let retry: Int }
  private struct Tick: Equatable { let page: ShowPage; let start: Double? }
  private var motion: Animation {
    reduce ? .easeOut(duration: 0.15) : .timingCurve(0.22, 0.06, 0.22, 1, duration: 0.65)
  }
  private var ready: Bool { plate?.page == page && !failed }
  private func text(_ s: String) -> some View {
    Text(verbatim: s).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.62)
  }
  private func updateClock() {
    if playing && ready && !editingSeries && phase == .active { clock.resume(at: CACurrentMediaTime()) }
    else { clock.pause(at: CACurrentMediaTime()) }
  }
  private func prepareClock(for target: ShowPage) {
    clock = OfficialClock()
    if !playing {
      // Manual navigation should also reveal what makes a still different
      // from a close-up, a moving lamp or the botanical comparison.
      let u: Double
      switch target.scene {
      case .chapter, .farewell: u = 0.50
      case .piece(_, .comparison): u = 0.45
      case .piece(_, .detail): u = 0.73
      case .piece(_, .light): u = 0.31
      default: u = 0
      }
      clock.seek(to: u, in: target.scene)
    }
  }
  private func select(_ target: ShowPage, play: Bool) {
    playing = play
    failed = false
    clock.pause(at: CACurrentMediaTime())
    page = target
    if plate?.page == target {
      prepareClock(for: target)
      updateClock()
    }
  }
  @MainActor private func load(_ target: ShowPage) async {
    guard !ready else { updateClock(); return }
    let result = await ShowPlate.load(target, plants: studio.plants)
    guard !Task.isCancelled, target == page else { return }
    guard let result else { failed = true; return }
    prepareClock(for: target)
    withAnimation(motion) { plate = result }
    updateClock()
    if !preview { studio.arrivedAtScene(target.slot, show: target.show) }
  }
  private func switchMode(_ value: Bool) {
    guard editingSeries != value else { return }
    withAnimation(reduce ? .easeOut(duration: 0.14) : .easeInOut(duration: 0.32)) {
      editingSeries = value
    }
    updateClock()
  }
  private func previewProgramme(_ show: OfficialShow) {
    select(ShowPage(show: show, slot: 0), play: true)
    switchMode(false)
  }
  private var header: some View {
    HStack(spacing: 0) {
      ChoiceRail(labels: [studio.wording("单展", "Single", "Singola"),
                          studio.wording("联展", "Series", "Serie")],
                 selected: editingSeries ? 1 : 0, phase: studio.letterPhase, labelInset: 4) { switchMode($0 == 1) }
        .frame(maxWidth: 236)
      Spacer(minLength: 0)
      LanguageStrip()
      Button { studio.browsingOfficial = false } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 46)
  }
  private func advance() {
    select(page.advanced(by: 1, in: run), play: playing)
  }
  @MainActor private func perform(_ action: ShowAction) {
    guard !preview else { return }
    if ticket != nil {
      switch action {
      case .souvenir(false), .paper, .stamp: break
      default: return
      }
    }
    glide?.cancel()
    glide = nil
    switch action {
    case .souvenir(let open):
      if open, let guide { ticket = ShowTicket(guide, plants: studio.plants) }
      else { ticket = nil }
    case .paper(let green):
      ticket?.green = green
    case .stamp(let enabled):
      ticket?.dated = enabled
    case .openGuide:
      guard guide == nil, !playing, ready else { return }
      guide = ShowGuide(from: page, in: run)
    case .closeGuide:
      ticket = nil
      guide = nil
    case .read(let step):
      guide?.move(step)
    case .focus(let stop):
      guide?.choice = stop
    case .visit:
      guard let target = guide?.page else { return }
      guide = nil
      if target != page { select(target, play: false) }
    case .exit:
      studio.leaveOfficial()
    case .toggle:
      playing.toggle()
      updateClock()
    case .step(let delta):
      select(page.advanced(by: delta, in: run), play: false)
    case .chapter(let index):
      guard page.show.starts.indices.contains(index) else { return }
      select(ShowPage(show: page.show, slot: page.show.starts[index]), play: false)
    case .seek(let value, let animated):
      guard !playing, ready, value.isFinite else { return }
      let scene = page.scene
      let start = CACurrentMediaTime()
      let from = clock.elapsed(at: start) / scene.seconds
      let to = min(1, max(0, value))
      guard animated, !reduce, abs(to - from) > 0.01 else {
        clock.seek(to: to, in: scene)
        return
      }
      let duration = 0.13 + 0.23 * abs(to - from)
      glide = Task { @MainActor in
        while !Task.isCancelled {
          let u = (CACurrentMediaTime() - start) / duration
          guard u < 1 else { clock.seek(to: to, in: scene); return }
          clock.seek(to: from + (to - from) * OfficialScene.ease(u, from: 0, to: 1), in: scene)
          do { try await Task.sleep(for: .milliseconds(8)) } catch { return }
        }
      }
    }
  }
  private var toggleLabel: String {
    playing ? studio.wording("暂停", "Pause", "Pausa") : studio.wording("继续", "Resume", "Riprendi")
  }
  private var exitLabel: String {
    studio.wording("进入图鉴", "Explore the collection", "Esplora la collezione")
  }
  private func chapterBar(showCount: Bool) -> some View {
    HStack(spacing: 0) {
      HStack(spacing: 0) {
        ForEach(OfficialShow.sections.indices, id: \.self) { part in
          let current = page.show.section(at: page.slot) == part
          Button { perform(.chapter(part)) } label: {
            text(studio.text(OfficialShow.sections[part])).font(.subheadline.weight(.medium))
              .foregroundStyle(Tone.ink.opacity(current ? 1 : 0.72))
              .padding(.horizontal, 4)
              .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
          }.accessibilityAddTraits(current ? .isSelected : [])
        }
      }.background {
        GeometryReader { geo in
          let width = geo.size.width / CGFloat(OfficialShow.sections.count)
          let section = page.show.section(at: page.slot)
          Capsule().fill(Tone.gold.opacity(0.82)).frame(width: width, height: 32)
            .offset(x: CGFloat(section) * width, y: 6)
            .animation(reduce ? nil : .easeInOut(duration: 0.32), value: section)
        }.allowsHitTesting(false)
      }
      if showCount { count }
      Button { perform(.openGuide) } label: {
        Image(systemName: "book").frame(width: 44, height: 44).contentShape(Rectangle())
      }.accessibilityLabel(studio.wording("随展导读", "Exhibition guide", "Guida alla mostra"))
        .disabled(!ready)
      Button { perform(.exit) } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(exitLabel).keyboardShortcut(.cancelAction)
    }.frame(maxWidth: 620)
  }
  private func stepButton(_ forward: Bool) -> some View {
    Button { perform(.step(forward ? 1 : -1)) } label: {
      Image(systemName: forward ? "chevron.right" : "chevron.left").frame(width: 44, height: 44)
    }.accessibilityLabel(forward ? studio.wording("下一幕", "Next scene", "Scena successiva") :
                          studio.wording("上一幕", "Previous scene", "Scena precedente"))
      .keyboardShortcut(forward ? .rightArrow : .leftArrow, modifiers: [])
  }
  private var sceneControls: some View {
    HStack(spacing: 0) {
      stepButton(false)
      Button { perform(.toggle) } label: {
        Image(systemName: "play.fill").font(.subheadline)
          .frame(width: 36, height: 36).background(Tone.gold, in: Circle()).frame(width: 44, height: 44)
      }.accessibilityLabel(toggleLabel).keyboardShortcut(.space, modifiers: [])
      stepButton(true)
      SceneRail(page: page, fraction: ready ? min(1, clock.elapsed(at: CACurrentMediaTime()) / page.scene.seconds) : 0,
                send: perform).disabled(!ready)
    }.frame(maxWidth: 620)
  }
  private func interaction(_ size: CGSize) -> some View {
    let short = size.height < 500 && size.width >= 515
    let narrow = size.width < 525 || size.height < 650
    let fade = Animation.easeInOut(duration: reduce ? 0.14 : 0.28)
    return ZStack {
      ShowGestures(label: exitLabel, toggle: toggleLabel, send: perform)
        .ignoresSafeArea()
      // Only the two rows receive input over the gesture surface. Neither
      // row participates in sizing the artwork when the visitor pauses.
      VStack(spacing: 0) {
        chapterBar(showCount: size.width >= 440)
        Spacer(minLength: 0)
        sceneControls
      }
      .padding(.horizontal, size.width < 360 ? 12 : narrow ? 18 : 30)
      .padding(.vertical, short ? 3 : narrow ? 6 : 15)
      .opacity(playing ? 0 : 1).allowsHitTesting(!playing).accessibilityHidden(playing)
      .animation(fade, value: playing)
      .foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
    }
  }
  private var programmes: some View {
    ChoiceRail(labels: OfficialShow.allCases.map { studio.text($0.tab) },
               selected: OfficialShow.allCases.firstIndex(of: page.show) ?? 0, phase: studio.letterPhase) { index in
      select(ShowPage(show: OfficialShow.allCases[index], slot: 0), play: true)
    }
  }
  private func masthead(_ narrow: Bool) -> some View {
    HStack(spacing: narrow ? 7 : 12) {
      if !preview {
        StoryMark().frame(width: narrow ? 74 : 110, height: narrow ? 19 : 28)
        Rectangle().fill(Tone.ink.opacity(0.24)).frame(width: 1, height: 16)
      }
      let visible = plate?.page ?? page
      let opening = visible.slot == 0
      if opening {
        if preview {
          StoryMark().frame(width: narrow ? 92 : 125, height: narrow ? 21 : 29)
        }
        Text(verbatim: "M I L A N O").font(.caption.weight(.medium)).opacity(0.75)
      } else {
        text(studio.text(visible.show.title)).font(Tone.title(narrow ? 18 : 23))
          .id(visible.show).transition(.opacity)
      }
      Spacer(minLength: 0)
      if preview {
        Text(verbatim: String(page.show.seconds) + " s").font(.caption.monospacedDigit()).opacity(0.73)
      } else {
        if let run, run.isSeries, opening {
          HStack(spacing: 5) {
            ForEach(run.shows, id: \.self) { programme in
              Circle().fill(programme == visible.show ? Tone.gold : Tone.ink.opacity(0.26))
                .frame(width: 7, height: 7)
            }
          }.accessibilityElement(children: .ignore)
            .accessibilityLabel(studio.text(visible.show.title))
            .accessibilityValue(String((run.shows.firstIndex(of: visible.show) ?? 0) + 1) + " / " + String(run.shows.count))
        } else { count }
      }
    }.frame(height: narrow ? 28 : 40).animation(motion, value: page.show).animation(motion, value: page.slot == 0)
  }
  private var count: some View {
    Text(verbatim: String(format: "%02d / %02d", page.slot + 1, page.count))
      .font(.caption.monospacedDigit()).lineLimit(1).frame(width: 57)
  }
  private var progress: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: clock.started == nil || reduce)) { _ in
      let time = ready ? clock.elapsed(at: CACurrentMediaTime()) / page.scene.seconds : 0
      HStack(spacing: 7) {
        ForEach(OfficialShow.sections.indices, id: \.self) { part in
          let first = page.show.starts[part]
          let limit = part + 1 == page.show.starts.count ? page.count : page.show.starts[part + 1]
          let selected = page.show.section(at: page.slot) == part
          let line = HStack(spacing: 2) {
            ForEach(first..<limit, id: \.self) { i in
              Capsule().fill(Tone.ink.opacity(0.13)).overlay(alignment: .leading) {
                GeometryReader { geo in
                  let u = i < page.slot ? 1 : (i == page.slot ? (reduce ? 1 : min(1, time)) : 0)
                  Capsule().fill(Tone.ink).frame(width: geo.size.width * u)
                }
              }
            }
          }.frame(height: 3).accessibilityHidden(true)
          if preview {
            Button {
              select(ShowPage(show: page.show, slot: first), play: false)
            } label: {
              VStack(spacing: 4) {
                text(studio.text(OfficialShow.sections[part]))
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(Tone.ink.opacity(selected ? 1 : 0.62))
                line
              }.frame(maxWidth: .infinity, minHeight: 32).contentShape(Rectangle())
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
          } else {
            line
          }
        }
      }
    }.frame(height: preview ? 32 : 3)
  }
  private func arrow(_ forward: Bool) -> some View {
    Button { select(page.advanced(by: forward ? 1 : -1), play: false) } label: {
      Image(systemName: forward ? "chevron.right" : "chevron.left").frame(width: 44, height: 44)
    }.accessibilityLabel(forward ? studio.wording("下一幕", "Next scene", "Scena successiva") :
                           studio.wording("上一幕", "Previous scene", "Scena precedente"))
  }
  private var transport: some View {
    HStack(spacing: 2) {
      Button {
        playing.toggle()
        updateClock()
      } label: {
        Image(systemName: playing ? "pause.fill" : "play.fill")
          .contentTransition(.opacity).frame(width: 44, height: 44)
      }.accessibilityLabel(playing ? studio.wording("暂停", "Pause", "Pausa") :
                            studio.wording("继续", "Resume", "Riprendi"))
      arrow(false)
      count
      arrow(true)
    }
  }
  private var actions: some View {
    let target: OfficialRun = editingSeries ? studio.officialDraft : .single(page.show)
    let selected = studio.idleOfficial == target
    let replace = editingSeries && !selected && studio.idleOfficial?.isSeries == true
    return HStack(spacing: 8) {
      Button { studio.setIdleOfficial(selected ? nil : target) } label: {
        HStack(spacing: 4) {
          Image(systemName: selected ? "checkmark.circle.fill" : "moon").font(.footnote)
          text(selected ? studio.wording("恢复原展览", "Restore my show", "Ripristina mostra") :
                 replace ? studio.wording("更新闲置联展", "Update idle series", "Aggiorna ciclo") :
                 studio.wording("设为闲置展览", "Use when idle", "Usa in attesa"))
        }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.ink.opacity(0.08), in: Capsule())
      }.accessibilityHint(studio.wording("保留原来的展单和设置", "Your playlist and settings are kept.", "Scaletta e impostazioni vengono conservate."))
      Button { studio.playOfficial(target) } label: {
        HStack(spacing: 6) {
          Image(systemName: "play.fill").font(.caption)
          text(studio.wording("全屏播放", "Play full screen", "A tutto schermo"))
        }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
      }
    }.font(.subheadline.weight(.semibold))
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: selected)
  }
  private var stage: some View {
    ZStack {
      if let plate {
        Group {
          if plate.motifs != nil {
            ShowTitle(plate: plate, clock: clock)
          } else {
            ShowSceneView(plate: plate, clock: clock)
          }
        }.id(plate.page).transition(.opacity)
      } else if !failed { ProgressView() }
      if failed && preview {
        Button {
          failed = false
          retry += 1
        } label: {
          text(studio.wording("重新加载", "Retry", "Riprova")).padding(14).background(Tone.paper, in: Capsule())
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private func layout(_ size: CGSize) -> some View {
    // Hide duplicate branding without resizing the stage. Touch and
    // Escape remain live through the last stitch and into the next loop.
    let signing = !preview && plate?.scene == .farewell
    let hideTitle = signing || (!preview && !playing)
    let short = size.height < 500 && size.width >= 515
    let narrow = size.width < 525 || size.height < 650
    let compact = preview && !short && size.height < 560
    let gap: CGFloat = short || compact ? 3 : narrow ? 6 : 13
    return VStack(spacing: gap) {
      if preview {
        if short && !editingSeries {
          HStack(spacing: 3) {
            programmes
            Button { switchMode(true) } label: {
              text(studio.wording("联展", "Series", "Serie"))
                .font(.caption.weight(.semibold)).frame(width: 55, height: 44)
            }
            LanguageStrip()
            Button { studio.browsingOfficial = false } label: {
              Image(systemName: "xmark").frame(width: 44, height: 44)
            }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
          }
        } else {
          header
          if !editingSeries { programmes }
        }
      }
      if editingSeries {
        ProgrammeOrder(narrow: size.width < 420, short: short, previewShow: previewProgramme)
        actions
      } else {
        if !compact {
          masthead(narrow).opacity(hideTitle ? 0 : 1).accessibilityHidden(hideTitle)
            .frame(height: preview ? nil : 44)
            .animation(.easeInOut(duration: reduce ? 0.14 : 0.24), value: hideTitle)
        }
        if preview {
          stage.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 24).onEnded { drag in
            let d = drag.translation
            if abs(d.width) > max(28, abs(d.height)) { select(page.advanced(by: d.width < 0 ? 1 : -1), play: false) }
          })
        } else { stage }
        progress.opacity(signing && playing ? 0 : 1)
        if preview {
          if short || size.width > 660 {
            HStack(spacing: 8) { transport; actions }
          } else {
            transport.overlay(alignment: .trailing) {
              if compact {
                Text(verbatim: String(page.show.seconds) + " s").font(.caption.monospacedDigit())
                  .offset(x: 49)
              }
            }
            actions
          }
        } else {
          Label(studio.wording("轻触浏览 · 长按暂停", "Tap to explore · Hold to pause",
                               "Tocca per esplorare · Tieni premuto per la pausa"), systemImage: "hand.tap")
            .translating(studio.letterPhase).font(.subheadline).lineLimit(1).minimumScaleFactor(0.65)
            .frame(height: 44).opacity(hideTitle ? 0 : 1).accessibilityHidden(hideTitle)
            .animation(.easeInOut(duration: reduce ? 0.14 : 0.24), value: hideTitle)
        }
      }
    }.padding(.horizontal, size.width < 360 ? 12 : narrow ? 18 : 30)
      .padding(.vertical, short ? 3 : narrow ? 6 : 15)
      .frame(maxWidth: editingSeries ? 740 : preview ? 1050 : 1400, maxHeight: .infinity)
      .frame(maxWidth: .infinity)
  }
  var body: some View {
    GeometryReader { geo in layout(geo.size) }
      .foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .overlay {
        if !preview { GeometryReader { geo in interaction(geo.size) } }
      }
      .disabled(guide != nil)
      .allowsHitTesting(guide == nil)
      .accessibilityHidden(guide != nil)
      .overlay {
        if let guide {
          ShowGuideReader(guide: guide, origin: page, send: perform)
            .disabled(ticket != nil).allowsHitTesting(ticket == nil).accessibilityHidden(ticket != nil)
            .overlay {
              if let ticket {
                TicketEditor(ticket: ticket, send: perform)
                  .transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 13)))
              }
            }
            .animation(reduce ? .easeOut(duration: 0.14) : .easeInOut(duration: 0.35), value: ticket != nil)
            .transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 13)))
        }
      }
      .animation(reduce ? .easeOut(duration: 0.14) : .easeInOut(duration: 0.34), value: guide != nil)
      .task(id: Request(page: page, retry: retry)) { await load(page) }
      .task(id: Tick(page: page, start: clock.started)) {
        guard ready, let start = clock.started else { return }
        let remaining = max(0, page.scene.seconds - clock.elapsed(at: CACurrentMediaTime()))
        do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
        guard !Task.isCancelled, playing, !editingSeries, clock.started == start, phase == .active else { return }
        advance()
      }
      .task(id: failed) {
        guard failed, !preview else { return }
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        advance()
      }
      .onChange(of: phase) { _, _ in
        glide?.cancel()
        updateClock()
      }
      .onDisappear { glide?.cancel() }
  }
}
