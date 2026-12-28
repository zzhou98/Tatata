import SwiftUI

// A plate is committed with both of its images. A fast change of programme
// cannot put a new caption below an earlier photograph.
private struct ShowPage: Hashable {
  let show: OfficialShow
  let slot: Int
  var scene: OfficialScene { show.scenes[slot] }
  var count: Int { show.scenes.count }
  func advanced(by delta: Int) -> Self {
    Self(show: show, slot: (slot + delta + count) % count)
  }
}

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
            let u = OfficialScene.ease(time, from: 0.46, to: 0.54)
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

// The same stage plays in the picker and over the home deck. Only the
// picker exposes controls. An idle show never opens a settings sheet.
struct OfficialGallery: View {
  let preview: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @State private var page: ShowPage
  @State private var plate: ShowPlate?
  @State private var clock = OfficialClock()
  @State private var playing = true
  @State private var failed = false
  @State private var retry = 0

  init(show: OfficialShow, preview: Bool) {
    self.preview = preview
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
    if playing && ready && phase == .active { clock.resume(at: CACurrentMediaTime()) }
    else { clock.pause(at: CACurrentMediaTime()) }
  }
  private func prepareClock(for target: ShowPage) {
    clock = OfficialClock()
    if !playing {
      // Manual navigation should also reveal what makes a still different
      // from a close-up, a moving lamp or the botanical comparison.
      let now = CACurrentMediaTime()
      let u: Double
      switch target.scene {
      case .chapter, .farewell: u = 0.50
      case .piece(_, .comparison): u = 0.45
      case .piece(_, .detail): u = 0.73
      case .piece(_, .light): u = 0.31
      default: u = 0
      }
      clock.resume(at: now - u * target.scene.seconds)
      clock.pause(at: now)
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
  private func header(compact: Bool) -> some View {
    HStack(spacing: 4) {
      if compact && page.slot != 0 {
        Text(verbatim: studio.text(page.show.title)).translating(studio.letterPhase)
          .font(Tone.title(16)).lineLimit(2).minimumScaleFactor(0.65)
          .id(page.show).transition(.opacity).animation(motion, value: page.show)
      } else {
        text(studio.text(OfficialShow.heading)).font(Tone.title(22))
      }
      Spacer(minLength: 0)
      LanguageStrip()
      Button { studio.browsingOfficial = false } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 44)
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
      let opening = page.slot == 0
      if opening {
        if preview {
          StoryMark().frame(width: narrow ? 92 : 125, height: narrow ? 21 : 29)
        }
        Text(verbatim: "M I L A N O").font(.caption.weight(.medium)).opacity(0.75)
      } else {
        text(studio.text(page.show.title)).font(Tone.title(narrow ? 18 : 23))
          .id(page.show).transition(.opacity)
      }
      Spacer(minLength: 0)
      if preview {
        Text(verbatim: String(page.show.seconds) + " s").font(.caption.monospacedDigit()).opacity(0.73)
      } else {
        count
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
    let selected = studio.idleOfficial == page.show
    return HStack(spacing: 8) {
      Button { studio.setIdleOfficial(selected ? nil : page.show) } label: {
        HStack(spacing: 4) {
          Image(systemName: selected ? "checkmark.circle.fill" : "moon").font(.footnote)
          text(selected ? studio.wording("恢复原展览", "Restore my show", "Ripristina mostra") :
                 studio.wording("设为闲置展览", "Use when idle", "Usa in attesa"))
        }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.ink.opacity(0.08), in: Capsule())
      }.accessibilityHint(studio.wording("保留原来的展单和设置", "Your playlist and settings are kept.", "Scaletta e impostazioni vengono conservate."))
      Button { studio.playOfficial(page.show) } label: {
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
    let short = size.height < 500 && size.width >= 515
    let narrow = size.width < 525 || size.height < 650
    let compact = preview && !short && size.height < 560
    let gap: CGFloat = short || compact ? 3 : narrow ? 6 : 13
    return VStack(spacing: gap) {
      if preview {
        if short {
          HStack(spacing: 8) {
            programmes
            LanguageStrip()
            Button { studio.browsingOfficial = false } label: {
              Image(systemName: "xmark").frame(width: 44, height: 44)
            }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
          }
        } else {
          header(compact: compact)
          programmes
        }
      }
      if !compact { masthead(narrow).opacity(signing ? 0 : 1).accessibilityHidden(signing) }
      if preview {
        stage.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 24).onEnded { drag in
          let d = drag.translation
          if abs(d.width) > max(28, abs(d.height)) { select(page.advanced(by: d.width < 0 ? 1 : -1), play: false) }
        })
      } else { stage }
      progress.opacity(signing ? 0 : 1)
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
        Label(studio.wording("轻触浏览", "Tap to explore", "Tocca per esplorare"), systemImage: "hand.tap")
          .translating(studio.letterPhase).font(.subheadline).frame(height: 30)
          .opacity(signing ? 0 : 1).accessibilityHidden(signing)
      }
    }.padding(.horizontal, size.width < 360 ? 12 : narrow ? 18 : 30)
      .padding(.vertical, short ? 3 : narrow ? 6 : 15)
      .frame(maxWidth: preview ? 1050 : 1400, maxHeight: .infinity)
      .frame(maxWidth: .infinity)
  }
  var body: some View {
    GeometryReader { geo in layout(geo.size) }
      .foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .overlay {
        if !preview {
          Button { studio.leaveOfficial() } label: { Color.clear.contentShape(Rectangle()) }
            .ignoresSafeArea().accessibilityLabel(studio.wording("进入图鉴", "Explore the collection", "Esplora la collezione"))
            .keyboardShortcut(.cancelAction)
        }
      }
      .task(id: Request(page: page, retry: retry)) { await load(page) }
      .task(id: Tick(page: page, start: clock.started)) {
        guard ready, let start = clock.started else { return }
        let remaining = max(0, page.scene.seconds - clock.elapsed(at: CACurrentMediaTime()))
        do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
        guard !Task.isCancelled, playing, clock.started == start, phase == .active else { return }
        select(page.advanced(by: 1), play: true)
      }
      .task(id: failed) {
        guard failed, !preview else { return }
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        select(page.advanced(by: 1), play: true)
      }
      .onChange(of: phase) { _, _ in updateClock() }
  }
}
