import SwiftUI

extension Studio {
  var atlasTitle: String { wording("绣叶图谱", "Stitch atlas", "Atlante dei ricami") }
}

// Keep the entry inside the existing disclosure. Each tag opens this work
// directly in the corresponding group, even after switching languages.
struct StitchTags: View {
  let sku: String
  let open: (StitchTheme) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let themes = StitchTheme.themes(for: sku)
    if !themes.isEmpty {
      Divider()
      HStack(spacing: 6) {
        Image(systemName: "square.grid.2x2")
        Text(studio.atlasTitle).translating(studio.letterPhase)
        Spacer(minLength: 0)
      }.font(.subheadline.weight(.semibold))
      HStack(spacing: 6) {
        ForEach(themes) { theme in
          Button { open(theme) } label: {
            HStack(spacing: 3) {
              Text(studio.text(theme.label)).translating(studio.letterPhase)
                .lineLimit(1).minimumScaleFactor(0.65)
              Image(systemName: "arrow.up.right").font(.caption2)
            }.font(.subheadline.weight(.medium)).padding(.horizontal, 9)
              .frame(minHeight: 34).background(Tone.paper, in: Capsule())
              .foregroundStyle(Tone.ink).frame(minHeight: 44)
          }.accessibilityHint(studio.atlasTitle)
        }
      }.buttonStyle(TouchStyle())
        .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
    }
  }
}

struct StitchAtlas: View {
  private struct Plate {
    let plant: Plant
    let sample: StitchSample
    let photo: UIImage
    let study: StitchStudy
  }
  private struct Spread {
    let pair: StitchPair
    let left, right: Plate
  }
  private struct Inspection: Identifiable {
    let plate: Plate
    let focus: EmbroideryReader.Focus
    var id: String { plate.plant.sku }
  }
  @State private var trial = 0
  private let origin: String
  @State private var pair: StitchPair
  @State private var history: [StitchTheme:StitchPair] = [:]
  @State private var shown: Spread?
  @State private var magnified = true
  @State private var inspection: Inspection?
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.dismiss) private var dismiss
  init(sku: String, theme: StitchTheme) {
    origin = sku
    _pair = State(initialValue: StitchPair(theme, anchor: sku))
  }
  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.39) }
  private var phase: Double { inspection == nil ? studio.letterPhase : 0 }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(phase).lineLimit(1).minimumScaleFactor(0.62)
  }
  private func selectTheme(_ theme: StitchTheme) {
    guard theme != pair.theme else { return }
    history[pair.theme] = pair
    let anchor = theme.sample(pair.left) == nil ? origin : pair.left
    withAnimation(motion) { pair = history[theme] ?? StitchPair(theme, anchor: anchor) }
  }
  private func select(_ sku: String) {
    withAnimation(motion) { pair.select(sku) }
  }
  private func step(_ direction: Int) {
    withAnimation(motion) { pair.step(direction) }
  }
  private func swipe(_ drag: CGSize) {
    guard abs(drag.width) >= 30, abs(drag.width) > abs(drag.height) * 1.5 else { return }
    step(drag.width < 0 ? 1 : -1)
  }
  private func exchange() {
    withAnimation(motion) { pair.exchange() }
  }
  private func inspect(_ plate: Plate, theme: StitchTheme) {
    inspection = Inspection(plate: plate, focus: magnified ? (theme == .edges ? .edge : .motif) : .whole)
  }
  // Load only two bounded previews. Keep the last complete pair on screen
  // until the new photos and their matching labels can appear together.
  private func load(_ key: StitchPair) async {
    func plate(_ sku: String) async -> Plate? {
      guard let p = studio.plants.first(where: { $0.sku == sku }),
            let sample = key.theme.sample(sku), let study = StitchStudy.studies[sku],
            let photo = await Resources.load(p.foliage, 1440) else { return nil }
      return Plate(plant: p, sample: sample, photo: photo, study: study)
    }
    guard let left = await plate(key.left), !Task.isCancelled,
          let right = await plate(key.right), !Task.isCancelled, pair == key else { return }
    withAnimation(motion) { shown = Spread(pair: key, left: left, right: right) }
  }
  private func photo(_ plate: Plate, theme: StitchTheme) -> some View {
    GeometryReader { area in
      let point = theme == .edges ? plate.study.edge : plate.study.motif
      let offset = StitchStudy.offset(center: point, in: area.size)
      ZStack {
        Image(uiImage: plate.photo).resizable()
          .frame(width: area.size.width, height: area.size.height)
          .scaleEffect(magnified ? StitchStudy.zoom : 1)
          .offset(magnified ? offset : .zero)
          .id(plate.plant.sku + (reduce && magnified ? "-detail" : ""))
          .transition(.opacity)
      }.frame(width: area.size.width, height: area.size.height)
    }.aspectRatio(0.75, contentMode: .fit)
      .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay(alignment: .bottomTrailing) {
        Image(systemName: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.medium))
          .frame(width: 29, height: 29).background(Tone.paper.opacity(0.92), in: Circle()).padding(8)
      }
  }
  private func specimen(_ plate: Plate, theme: StitchTheme, pinned: Bool, width: CGFloat) -> some View {
    let plant = plate.plant
    return VStack(alignment: .leading, spacing: 8) {
      let image = Button { inspect(plate, theme: theme) } label: {
        photo(plate, theme: theme).frame(width: width, height: width / 0.75)
      }.accessibilityLabel(plant.copy(studio.lang).name + " · " + studio.studyTitle)
      if pinned {
        image
      } else {
        image.simultaneousGesture(DragGesture(minimumDistance: 16).onEnded { swipe($0.translation) })
          .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
          }
      }
      HStack(spacing: 5) {
        if pinned { Image(systemName: "pin.fill").font(.caption2) }
        Text(verbatim: plant.sku).tracking(0.9).font(.caption.weight(.semibold))
        Spacer(minLength: 1)
        HStack(spacing: 3) {
          ForEach(plant.palette, id: \.rgb) { shade in
            Capsule().fill(Color(uiColor: shade.uiColor)).frame(width: width < 155 ? 12 : 17, height: 7)
              .overlay(Capsule().strokeBorder(Tone.ink.opacity(0.13)))
          }
        }.accessibilityElement(children: .ignore)
          .accessibilityLabel(plant.palette.map { studio.text($0.name) }.joined(separator: ", "))
      }.frame(height: 17)
      ZStack(alignment: .topLeading) {
        VStack(alignment: .leading, spacing: 7) {
          Text(verbatim: plant.copy(studio.lang).name).translating(phase)
            .font(Tone.title(width > 230 ? 23 : (width < 155 ? 16 : 18)))
            .lineLimit(studio.lang == "zh" ? 1 : (width < 165 ? 3 : 2)).minimumScaleFactor(0.61)
            .frame(width: width, alignment: .leading)
            .frame(minHeight: studio.lang == "zh" ? 24 : (width < 165 ? 56 : width > 230 ? 56 : 44), alignment: .topLeading)
          Text(verbatim: studio.text(plate.sample.note)).translating(phase)
            .font(width > 220 ? .body : .subheadline).lineSpacing(3)
            .foregroundStyle(Tone.ink.opacity(0.84)).fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: width > 235 ? 51 : 61, alignment: .topLeading)
        }.frame(maxWidth: .infinity, alignment: .leading)
          .id(plant.sku + "-" + String(theme.rawValue)).transition(.opacity)
      }
    }.frame(width: width, alignment: .leading)
  }
  private func plates(width: CGFloat) -> some View {
    let gap: CGFloat = width < 500 ? 14 : 22
    let side = max(1, (width - gap) * 0.5)
    return HStack(alignment: .top, spacing: gap) {
      if let shown {
        specimen(shown.left, theme: shown.pair.theme, pinned: true, width: side)
        specimen(shown.right, theme: shown.pair.theme, pinned: false, width: side)
      } else {
        ProgressView().frame(width: width, height: side / 0.75)
      }
    }.frame(width: width).multilineTextAlignment(.leading)
  }
  private var tools: some View {
    HStack(spacing: 10) {
      ChoiceRail(labels: [t("全貌","Whole","Intera"),t("局部","Detail","Dettaglio")],
                 selected: magnified ? 1 : 0, phase: phase) { index in
        withAnimation(motion) { magnified = index == 1 }
      }.frame(maxWidth: 232)
      Spacer(minLength: 0)
      Button(action: exchange) {
        HStack(spacing: 6) {
          Image(systemName: "arrow.left.arrow.right")
          line(t("互换","Swap","Scambia"))
        }.font(.subheadline.weight(.medium)).padding(.horizontal, 10).frame(height: 44)
      }.accessibilityHint(t("将右图固定在左侧","Pin the right image on the left","Fissa l’immagine di destra a sinistra"))
    }
  }
  private func option(_ plant: Plant) -> some View {
    let current = plant.sku == pair.right
    return Button { select(plant.sku) } label: {
      VStack(spacing: 5) {
        Shot(plant.foliage, size: 200).frame(width: 63, height: 84)
          .clipShape(RoundedRectangle(cornerRadius: 10))
          .overlay(RoundedRectangle(cornerRadius: 12).inset(by: -2)
            .stroke(current ? Tone.gold : .clear, lineWidth: 3))
        Text(verbatim: plant.sku).font(.caption.weight(current ? .bold : .regular))
      }
    }.accessibilityLabel(plant.copy(studio.lang).name)
      .accessibilityAddTraits(current ? .isSelected : [])
  }
  private var choices: some View {
    VStack(alignment: .leading, spacing: 9) {
      line(t("更换右图","Change the right image","Cambia l’immagine a destra")).font(.headline)
      ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 13) {
            ForEach(pair.theme.samples) { sample in
              if sample.id != pair.left, let p = studio.plants.first(where: { $0.sku == sample.id }) {
                option(p).id(sample.id).transition(.opacity)
              }
            }
          }.padding(4)
        }.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
          .onChange(of: pair, initial: true) { _, value in
            withAnimation(reduce ? nil : motion) { reader.scrollTo(value.right, anchor: .center) }
          }
      }.frame(height: 114)
      Text(t("横滑右图换款，轻点任一大图看针脚。","Swipe the right image to change it. Tap either image to inspect the stitches.",
             "Scorri sulla foto di destra per cambiarla. Tocca una foto per vedere i punti da vicino."))
        .translating(phase).font(.footnote).opacity(0.72).fixedSize(horizontal: false, vertical: true)
    }
  }
  var body: some View {
    GeometryReader { geo in
      let pad = DetailLayout(geo.size, immersive: studio.immersive).pad
      let width = min(PageHeader(geo.size).spread(1060, upTo: 1480), max(1, geo.size.width - 2 * pad))
      let wide = width >= 820 || (width >= 590 && geo.size.height < 500)
      let top = PageHeader(geo.size).top(studio.immersive, normal: geo.size.height < 500 ? 3 : 12)
      VStack(spacing: geo.size.height < 500 ? 5 : 12) {
        HStack(spacing: 0) {
          line(width < 340 ? t("绣叶图谱","Stitch atlas","Atlante") : studio.atlasTitle)
            .font(Tone.title(width < 340 ? 20 : 25))
          Spacer(minLength: 3)
          LanguageStrip()
          Button { dismiss() } label: {
            Image(systemName: "xmark").frame(width: 44, height: 44)
          }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
        }.frame(height: 44)
        ChoiceRail(labels: StitchTheme.allCases.map { studio.text($0.label) },
                   selected: pair.theme.rawValue, phase: phase, labelInset: width < 330 ? 3 : 5) { selectTheme(StitchTheme.allCases[$0]) }
        PageScroll {
          if wide {
            let column = min(410, max(248, width * 0.33))
            HStack(alignment: .top, spacing: 24) {
              plates(width: width - 24 - column)
              VStack(spacing: 22) {
                tools
                choices
              }.frame(width: column)
            }.padding(.vertical, 8)
              .padding(.top, min(80, max(0, (geo.size.height - 900) * 0.16)))
          } else {
            VStack(spacing: 15) {
              tools
              plates(width: width)
              choices
            }
          }
        }.scrollBounceBehavior(.basedOnSize)
      }.padding(.top, top).padding(.bottom, 8).frame(width: width)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }.background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .pageOrigin(studio.immersive).statusBarHidden(studio.immersive)
      .persistentSystemOverlays(studio.immersive ? .hidden : .automatic)
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .task(id: pair) { await load(pair) }
      .task(id: inspection?.id) {
        if studio.replayingAtlas && inspection == nil { try? await replay() }
      }
      .fullScreenCover(item: $inspection) { item in
        EmbroideryReader(plant: item.plate.plant, study: item.plate.study, initialFocus: item.focus)
          .environmentObject(studio)
      }
      .accessibilityAction(.escape) { dismiss() }
  }
}

// Explicit console replay only. Present the actual native reader and return
// to the same pair. Avoid touching bookmarks or the saved language.
extension StitchAtlas {
  @MainActor private func replay() async throws {
    func wait(_ ms: Int) async throws { try await Task.sleep(for: .milliseconds(ms)) }
    try await wait(830)
    guard shown?.pair == pair else { return }
    switch trial {
    case 0:
      guard pair.left == "CAB01", pair.right == "CAB14" else { return }
      swipe(CGSize(width: -62, height: 8))
      guard pair.right == "BEA06" else { return }
      swipe(CGSize(width: 50, height: 66))
      guard pair.right == "BEA06" else { return }
      swipe(CGSize(width: 59, height: -8))
      guard pair.right == "CAB14" else { return }
      print("AtlasReplay horizontal step and vertical guard"); fflush(stdout)
      select("BEC10")
      try await wait(85)
      select("BEA11")
      try await wait(510)
      exchange()
      try await wait(540)
      guard pair.left == "BEA11", pair.right == "CAB01", shown?.pair == pair else { return }
      for lang in ["zh","en","it"] {
        studio.translate(to: lang, reduce: reduce)
        try await wait(910)
        guard studio.lang == lang, shown?.pair == pair else { return }
      }
      studio.translate(to: "en", reduce: reduce)
      try await wait(45)
      studio.translate(to: "zh", reduce: reduce)
      try await wait(970)
      guard studio.lang == "zh" else { return }
      print("AtlasReplay swap and languages zh en it rapid-zh"); fflush(stdout)
      for theme in [StitchTheme.veins,.rays,.blocks,.edges] {
        selectTheme(theme)
        try await wait(530)
        guard shown?.pair == pair else { return }
      }
      select("BEB12")
      try await wait(540)
      guard let shown, shown.pair == pair, pair.right == "BEB12" else { return }
      trial = 1
      inspect(shown.right, theme: pair.theme)
    case 1:
      guard pair.theme == .edges, pair.right == "BEB12" else { return }
      selectTheme(.spots)
      try await wait(610)
      guard let shown, shown.pair == pair, pair.left == "BEA11", pair.right == "CAB01" else { return }
      trial = 2
      inspect(shown.left, theme: pair.theme)
    case 2:
      selectTheme(.veins)
      try await wait(520)
      select("ANA17")
      withAnimation(motion) { magnified = false }
      try await wait(630)
      guard let shown, shown.pair == pair, pair.right == "ANA17" else { return }
      trial = 3
      inspect(shown.right, theme: pair.theme)
    default:
      guard pair.theme == .veins, pair.right == "ANA17", !magnified else { return }
      print("AtlasReplay five themes and return positions"); fflush(stdout)
      dismiss()
    }
  }
}

extension Studio {
  var traitTitle: String { wording("特征索引", "Feature index", "Indice dei tratti") }
}

// Measure each capsule in all three languages before wrapping. Only a
// change in available width or text size can move it to a new line.
private struct TagLabel: View {
  let words: Translation
  @EnvironmentObject private var studio: Studio
  var body: some View {
    ZStack {
      ForEach(["zh", "en", "it"], id: \.self) { lang in
        Text(verbatim: words[lang] ?? "").hidden()
      }
    }.overlay {
      Text(verbatim: studio.text(words)).translating(studio.letterPhase)
    }.lineLimit(1).minimumScaleFactor(0.7)
      .accessibilityElement(children: .ignore).accessibilityLabel(studio.text(words))
  }
}

private struct TagRows: Layout {
  private func layout(_ width: CGFloat, _ views: Subviews) -> [CGRect] {
    var frames: [CGRect] = []
    var x: CGFloat = 0, y: CGFloat = 0, bottom: CGFloat = 0
    for view in views {
      let ideal = view.sizeThatFits(.unspecified)
      let size = CGSize(width: min(width, ceil(ideal.width)), height: max(44, ceil(ideal.height)))
      if x > 0 && x + size.width > width {
        x = 0
        y = bottom
      }
      let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
      frames.append(frame)
      x = frame.maxX + 6
      bottom = max(bottom, frame.maxY)
    }
    return frames
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let frames = layout(proposal.width ?? .infinity, subviews)
    return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for (view, frame) in zip(subviews, layout(bounds.width, subviews)) {
      view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                 anchor: .topLeading, proposal: ProposedViewSize(frame.size))
    }
  }
}

struct TraitLinks: View {
  let group: TraitGroup
  let tags: [PieceTag]
  let open: (PieceTag) -> Void
  @EnvironmentObject private var studio: Studio
  var body: some View {
    HStack(alignment: .top, spacing: 9) {
      TagLabel(words: group.label).font(.subheadline.weight(.medium))
        .frame(minHeight: 44).fixedSize()
      TagRows {
        ForEach(tags) { tag in
          Button { open(tag) } label: {
            HStack(spacing: 4) {
              TagLabel(words: tag.label)
              Image(systemName: "arrow.up.right").font(.caption2)
            }.font(.footnote.weight(.medium)).padding(.horizontal, 12).frame(minHeight: 34)
              .background(studio.detailInk.opacity(0.08), in: Capsule())
              .frame(minHeight: 44).contentShape(Rectangle())
          }.buttonStyle(TouchStyle()).accessibilityHint(studio.traitTitle)
        }
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct TraitRibbon: View {
  @Binding var selection: TraitSelection
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    TagRows {
      ForEach(selection.ordered) { tag in
        Button {
          withAnimation(reduce ? .easeOut(duration: 0.15) : Tone.resize) { selection.toggle(tag) }
        } label: {
          HStack(spacing: 4) {
            TagLabel(words: tag.label)
            Image(systemName: "xmark").font(.caption2)
          }.font(.footnote.weight(.medium)).padding(.horizontal, 8)
            .frame(minHeight: 34)
            .background(Tone.ink.opacity(0.09), in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(TouchStyle())
          .accessibilityLabel(studio.wording("移除", "Remove", "Rimuovi") + " " + studio.text(tag.label))
          .transition(.opacity)
      }
    }
  }
}

private struct FeatureTarget: Hashable {
  let sku: String
  let tag: PieceTag?
}
private struct FeaturePlate: Identifiable {
  let id: FeatureTarget
  let plant: Plant
  let image: UIImage
  let note: Translation
  let photo: Int?
  let stop: StitchStop?
  let theme: StitchTheme?

  @MainActor static func load(_ key: FeatureTarget, plant p: Plant) async -> Self? {
    guard p.sku == key.sku, let profile = PieceTraits.pieces[key.sku] else { return nil }
    var path = p.foliage
    var note = profile.cue
    var photo: Int?
    var stop: StitchStop?
    var theme: StitchTheme?
    switch key.tag {
    case let .form(form):
      guard profile.forms.contains(form), let guide = BotanicalGuide.guides[key.sku],
            let i = guide.photoIndex(0, for: p) else { return nil }
      path = p.botanicalPhotos[i].path
      photo = i
      note = guide.notes[0].body
    case let .pattern(value):
      guard let sample = value.sample(key.sku) else { return nil }
      theme = value
      note = sample.note
    case let .thread(value):
      guard let point = profile.stop(for: value), let tour = StitchTour.tours[key.sku] else { return nil }
      stop = point
      note = tour[point].note
    case nil: break
    }
    guard let image = await Resources.load(path, stop == nil && theme == nil ? 880 : 1440),
          !Task.isCancelled else { return nil }
    return Self(id: key, plant: p, image: image, note: note, photo: photo, stop: stop, theme: theme)
  }

  func crop(size: CGSize) -> some View {
    let site = self.stop.flatMap { StitchTour.tours[self.id.sku]?[$0] }
    let study = StitchStudy.studies[self.id.sku]
    let center = self.theme == .edges ? study?.edge : study?.motif
    let shift = site?.offset(in: size) ??
      (self.theme == nil ? .zero : StitchStudy.offset(center: center ?? CGPoint(x: 0.5,y: 0.5), in: size))
    let scale = site != nil ? StitchSite.zoom : (self.theme != nil ? StitchStudy.zoom : 1)
    return Image(uiImage: self.image).resizable().scaledToFit()
      .frame(width: size.width, height: size.height).scaleEffect(scale).offset(shift)
  }
}

private struct FeatureInspector: View {
  let item: FeaturePlate
  @EnvironmentObject private var studio: Studio
  var body: some View {
    if let i = item.photo {
      let photos = item.plant.botanicalPhotos.map { AlbumItem(path: $0.path, caption: studio.text($0.caption)) }
      PhotoReader(Album(items: photos, start: i), pageChanged: { _ in }).environmentObject(studio)
    } else if let study = StitchStudy.studies[item.id.sku] {
      let focus: EmbroideryReader.Focus = item.theme == nil ? .whole : item.theme == .edges ? .edge : .motif
      EmbroideryReader(plant: item.plant, study: study, initialFocus: focus, initialStop: item.stop)
        .environmentObject(studio)
    }
  }
}

private struct FeaturePassage: View {
  let value: Translation
  @EnvironmentObject private var studio: Studio
  var body: some View {
    ZStack(alignment: .topLeading) {
      ForEach(["zh","en","it"], id: \.self) { code in
        Text(verbatim: value[code] ?? "").hidden()
      }
    }.overlay(alignment: .topLeading) {
      Text(verbatim: studio.text(value)).translating(studio.letterPhase)
    }.font(.subheadline).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .ignore).accessibilityLabel(studio.text(value))
  }
}

struct TraitIndex: View {
  private typealias Target = FeatureTarget
  private typealias Plate = FeaturePlate
  // A grid passes its current non-tag results. Editing is local until Apply.
  // Detail links use the entire catalogue, initially anchored to that piece.
  let candidates: [Plant]
  let apply: ((TraitSelection) -> Void)?
  @State private var selection: TraitSelection
  @State private var group: TraitGroup
  @State private var anchor: String
  @State private var plate: Plate?
  @State private var pair: PairedReading?
  @State private var inspection: Plate?
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce

  init(candidates: [Plant], anchor: String, selection: TraitSelection,
       apply: ((TraitSelection) -> Void)? = nil) {
    self.candidates = candidates
    self.apply = apply
    _selection = State(initialValue: selection)
    _anchor = State(initialValue: anchor)
    _group = State(initialValue: selection.ordered.last?.group ?? .form)
  }

  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.35) }
  private var results: [Plant] { candidates.filter { selection.matches($0.sku) } }
  private var current: Target? {
    let plants = results
    guard let p = plants.first(where: { $0.sku == anchor }) ?? plants.first else { return nil }
    return Target(sku: p.sku, tag: selection[group])
  }
  private func text(_ title: String) -> some View {
    Text(verbatim: title).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func choose(_ tag: PieceTag) {
    var next = selection
    next.toggle(tag)
    let first = candidates.first(where: { next.matches($0.sku) })
    guard first != nil || selection[tag.group] == tag else { return }
    withAnimation(motion) {
      if let sku = current?.sku, next.matches(sku) { anchor = sku } else if let first { anchor = first.sku }
      selection = next
    }
  }
  private func reset() {
    withAnimation(motion) { selection = TraitSelection() }
  }
  private func changeGroup(_ value: Int) {
    withAnimation(motion) { group = TraitGroup.allCases[value] }
  }
  private func select(_ sku: String) {
    guard results.contains(where: { $0.sku == sku }) else { return }
    withAnimation(motion) { anchor = sku }
  }
  private func inspect(_ item: Plate) {
    guard current == item.id else { return }
    inspection = item
  }
  private func accept() {
    apply?(selection)
    dismiss()
  }

  private func load(_ key: Target?) async {
    guard let key, let p = candidates.first(where: { $0.sku == key.sku }) else { plate = nil; return }
    guard let item = await Plate.load(key, plant: p), !Task.isCancelled, current == key else { return }
    withAnimation(motion) { plate = item }
  }
  private func readPair() {
    guard let current else { return }
    pair = PairedReading(current.sku, among: results.map(\.sku), focus: current.tag)
  }

  private var bar: some View {
    HStack(spacing: 4) {
      Button { dismiss() } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close"))
      Spacer(minLength: 0)
      LanguageStrip()
      Spacer(minLength: 0)
      Button { reset() } label: {
        Image(systemName: "arrow.counterclockwise").frame(width: 44, height: 44)
      }.disabled(selection.ordered.isEmpty)
        .accessibilityLabel(studio.wording("清空标签", "Clear tags", "Azzera filtri"))
    }.font(.headline)
  }
  private var categories: some View {
    let groups = TraitGroup.allCases
    return HStack(spacing: 0) {
      ForEach(groups, id: \.self) { category in
        Button { changeGroup(category.rawValue) } label: {
          VStack(spacing: 2) {
            text(studio.text(category.label)).font(.subheadline.weight(.semibold))
            if let picked = selection[category] {
              text(studio.text(picked.label)).id(picked).transition(.opacity)
                .font(.caption).opacity(0.85)
            } else {
              text(studio.wording("全部", "All", "Tutti")).font(.caption).opacity(0.62)
            }
          }.padding(.horizontal, 3).frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
          .accessibilityAddTraits(group == category ? .isSelected : [])
      }
    }.background {
      GeometryReader { geo in
        let width = geo.size.width / CGFloat(groups.count)
        RoundedRectangle(cornerRadius: 13).fill(Tone.paper).shadow(color: Tone.ink.opacity(0.14), radius: 2, y: 1)
          .frame(width: width).offset(x: CGFloat(group.rawValue) * width)
      }.allowsHitTesting(false)
    }.padding(3).background(Tone.ink.opacity(0.075), in: RoundedRectangle(cornerRadius: 16))
  }
  private func option(_ tag: PieceTag) -> some View {
    let next = selection.replacing(with: tag)
    let count = candidates.filter { next.matches($0.sku) }.count
    let chosen = selection[group] == tag
    return Button { choose(tag) } label: {
      HStack(spacing: 5) {
        text(studio.text(tag.label)).font(.subheadline.weight(.medium))
        Spacer(minLength: 0)
        Text(verbatim: String(count)).monospacedDigit().font(.footnote)
          .contentTransition(.numericText(value: Double(count)))
      }.padding(.horizontal, 13).frame(minHeight: 38)
        .foregroundStyle(chosen ? Tone.paper : Tone.ink)
        .background(chosen ? Tone.ink : Tone.ink.opacity(0.055), in: Capsule())
        .frame(minHeight: 44).contentShape(Rectangle())
    }.disabled(count == 0 && !chosen).buttonStyle(TouchStyle())
      .opacity(count == 0 && !chosen ? 0.4 : 1)
      .accessibilityAddTraits(chosen ? .isSelected : [])
  }
  private var options: some View {
    let tags = group.options
    return Grid(horizontalSpacing: 8, verticalSpacing: 2) {
      ForEach(0..<3, id: \.self) { row in
        GridRow {
          ForEach(0..<2, id: \.self) { column in
            let i = row * 2 + column
            if tags.indices.contains(i) { option(tags[i]) }
            else { Color.clear.frame(height: 44).accessibilityHidden(true) }
          }
        }
      }
    }.id(group).transition(.opacity)
  }

  private func example(_ item: Plate, width: CGFloat) -> some View {
    let p = item.plant
    return HStack(alignment: .top, spacing: 14) {
      Button { inspect(item) } label: {
        GeometryReader { geo in item.crop(size: geo.size) }
          .aspectRatio(0.75, contentMode: .fit)
          .clipShape(RoundedRectangle(cornerRadius: 13))
          .overlay(alignment: .bottomTrailing) {
            Image(systemName: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.medium))
              .padding(8).background(Tone.paper.opacity(0.93), in: Circle()).padding(6)
          }
      }.frame(width: min(212, width * 0.39))
        .buttonStyle(TouchStyle())
        .accessibilityLabel(item.photo == nil ? studio.studyTitle : studio.wording("查看实拍", "Open photo", "Apri foto"))
      VStack(alignment: .leading, spacing: 7) {
        Text(verbatim: p.sku).tracking(1).font(.caption).opacity(0.65)
        let lines = width < 470 ? 2 : 1
        Text(verbatim: p.copy(studio.lang).name).translating(studio.letterPhase)
          .font(Tone.title(width < 340 ? 17 : 20))
          .lineLimit(lines, reservesSpace: lines == 2).minimumScaleFactor(0.7)
          .fixedSize(horizontal: false, vertical: true)
        FeaturePassage(value: item.note)
      }.frame(maxWidth: .infinity, alignment: .leading)
    }.id(item.id).transition(.opacity)
  }
  private func strip(_ plants: [Plant], compact: Bool) -> some View {
    let selected = current?.sku
    return ScrollViewReader { reader in
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 8) {
          ForEach(plants, id: \.sku) { p in
            let on = selected == p.sku
            Button { select(p.sku) } label: {
              VStack(spacing: 4) {
                Shot(p.foliage, size: 200, fill: false).frame(width: compact ? 45 : 60, height: compact ? 60 : 80)
                  .clipShape(RoundedRectangle(cornerRadius: 9))
                  .overlay(RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(on ? Tone.ink : .clear, lineWidth: 1.6))
                Text(verbatim: p.sku).font(.caption2).opacity(on ? 1 : 0.65)
              }
            }.id(p.sku).buttonStyle(TouchStyle())
              .accessibilityLabel(p.copy(studio.lang).name).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
      }.frame(height: compact ? 84 : 104)
        .onChange(of: plants.map(\.sku) + [selected ?? ""], initial: true) { old, new in
          if let selected {
            withAnimation(old == new || reduce ? nil : motion) { reader.scrollTo(selected, anchor: .center) }
          }
        }
    }
  }
  private func content(_ width: CGFloat, compact: Bool) -> some View {
    let matches = results
    return VStack(alignment: .leading, spacing: 11) {
      HStack {
        text(studio.traitTitle).font(Tone.title(27)).accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        if matches.count > 1 {
          Button(action: readPair) {
            HStack(spacing: 4) {
              Image(systemName: "rectangle.split.2x1").font(.footnote)
              text(studio.wording("对读", "Pair", "Affianca")).font(.footnote.weight(.semibold))
            }.padding(.horizontal, 10).frame(height: 32)
              .background(Tone.ink.opacity(0.075), in: Capsule()).frame(height: 44)
          }.buttonStyle(TouchStyle()).layoutPriority(1).accessibilityHint(studio.pairTitle)
        }
        Text(verbatim: "\(matches.count) / \(candidates.count)").font(.footnote.monospacedDigit()).fixedSize()
          .contentTransition(.numericText(value: Double(matches.count)))
      }.frame(minHeight: 44)
      categories
      options
      Divider()
      if matches.isEmpty {
        text(studio.t("noMatches")).font(.headline)
      } else {
        strip(matches, compact: compact)
        if let plate {
          example(plate, width: width)
          if let value = plate.id.tag {
            VStack(alignment: .leading, spacing: 7) {
              HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                text(studio.text(value.label)).font(.subheadline.weight(.semibold))
              }
              FeaturePassage(value: value.lesson)
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
              .background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
              .id(value).transition(.opacity)
          }
        }
      }
    }.padding(.vertical, 9)
  }

  var body: some View {
    GeometryReader { geo in
      let width = min(660, max(1, geo.size.width - (geo.size.width < 520 ? 36 : 64)))
      VStack(spacing: 4) {
        bar
        PageScroll { content(width, compact: geo.size.height < 720).frame(width: width) }
          .scrollIndicators(.hidden)
        if apply != nil {
          Button { accept() } label: {
            HStack(spacing: 10) {
              text(studio.wording("应用标签", "Apply tags", "Applica filtri"))
              Text(verbatim: String(results.count)).monospacedDigit()
                .contentTransition(.numericText(value: Double(results.count)))
            }.font(.headline).frame(maxWidth: .infinity, minHeight: 48)
              .background(Tone.ink, in: Capsule()).foregroundStyle(Tone.paper)
          }.buttonStyle(TouchStyle()).padding(.bottom, 8)
        }
      }.frame(width: width).frame(maxWidth: .infinity)
        .padding(.top, PageHeader(geo.size).top(studio.immersive, normal: 6))
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .animation(reduce ? .easeOut(duration: 0.16) : Tone.resize, value: studio.lang)
      .pageOrigin(studio.immersive)
      .statusBarHidden(studio.immersive)
      .persistentSystemOverlays(studio.immersive ? .hidden : .automatic)
      .accessibilityAction(.escape) { dismiss() }
      .task(id: current) { await load(current) }
      .fullScreenCover(item: $inspection) { item in
        FeatureInspector(item: item).environmentObject(studio)
      }
      .fullScreenCover(item: $pair) { start in
        PairReader(start: start).environmentObject(studio)
      }
  }
}

extension Studio {
  var pairTitle: String { wording("特征对读", "Side by side", "A confronto") }
}

struct PairReader: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var reading: PairedReading
  @State private var displayed: [FeaturePlate] = []
  @State private var inspection: FeaturePlate?

  private let onLoaded: ((String, String, PieceTag?) -> Void)?
  init(start: PairedReading, onLoaded: ((String, String, PieceTag?) -> Void)? = nil) {
    _reading = State(initialValue: start)
    self.onLoaded = onLoaded
  }

  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.36) }
  private var targets: [FeatureTarget] {
    [reading.left, reading.right].map { FeatureTarget(sku: $0, tag: reading.selected(for: $0)) }
  }
  private var peers: [Plant] {
    let ids = Set(reading.candidates)
    return studio.plants.filter { ids.contains($0.sku) && $0.sku != reading.left }
  }
  private var linked: PieceTag? {
    guard let tag = reading.selected(for: reading.left), tag == reading.selected(for: reading.right)
    else { return nil }
    return tag
  }

  // Commit both images and their destinations together. A delayed decode
  // cannot put an earlier right-hand photo under the new plant's name.
  private func load(_ keys: [FeatureTarget]) async {
    guard displayed.map(\.id) != keys else { return }
    var next: [FeaturePlate] = []
    for key in keys {
      if let plate = displayed.first(where: { $0.id == key }) {
        next.append(plate)
      } else {
        guard let plant = studio.plants.first(where: { $0.sku == key.sku }),
              let item = await FeaturePlate.load(key, plant: plant), !Task.isCancelled else { return }
        next.append(item)
      }
    }
    guard keys == targets, !Task.isCancelled else { return }
    withAnimation(motion) { displayed = next }
    onLoaded?(reading.left, reading.right, linked)
  }
  private func inspect(_ item: FeaturePlate) {
    guard targets.contains(item.id) else { return }
    inspection = item
  }
  private func choose(_ tag: PieceTag, for sku: String) {
    withAnimation(motion) { reading.choose(tag, for: sku) }
  }
  private func replace(_ sku: String) {
    withAnimation(motion) { reading.replace(with: sku) }
  }
  private func exchange() {
    withAnimation(motion) { reading.exchange() }
  }
  private func text(_ words: String) -> some View {
    Text(verbatim: words).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private var header: some View {
    HStack(spacing: 0) {
      Button { dismiss() } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      Spacer(minLength: 0)
      LanguageStrip()
      Spacer(minLength: 0)
      Button(action: exchange) {
        Image(systemName: "arrow.left.arrow.right").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.wording("交换两款", "Swap pieces", "Scambia le opere"))
    }.font(.headline)
  }
  private func picture(_ item: FeaturePlate, width: CGFloat) -> some View {
    let plant = item.plant
    return VStack(alignment: .leading, spacing: 6) {
      Button { inspect(item) } label: {
        GeometryReader { geo in item.crop(size: geo.size) }
          .aspectRatio(0.75, contentMode: .fit)
          .clipShape(RoundedRectangle(cornerRadius: 14))
          .overlay(alignment: .bottomTrailing) {
            Image(systemName: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.medium))
              .padding(8).background(Tone.paper.opacity(0.93), in: Circle()).padding(6)
          }
      }.buttonStyle(TouchStyle())
        .accessibilityLabel(plant.copy(studio.lang).name + " · " +
          (item.photo != nil ? studio.wording("查看实拍", "Open photo", "Apri foto") : studio.studyTitle))
      HStack(spacing: 5) {
        Text(verbatim: plant.sku).tracking(1)
        if plant.sku == reading.left {
          Image(systemName: "pin.fill").font(.caption2)
            .accessibilityLabel(studio.wording("已固定", "Pinned", "Fissa"))
        }
      }.font(.caption.weight(.medium)).opacity(0.7)
      Text(verbatim: plant.copy(studio.lang).name).translating(studio.letterPhase)
        .font(Tone.title(width < 170 ? 16 : 19))
        .lineLimit(width < 165 ? 3 : 2, reservesSpace: true).minimumScaleFactor(0.72)
        .fixedSize(horizontal: false, vertical: true)
    }.frame(width: width, alignment: .leading)
  }

  private func tags(for sku: String, width: CGFloat) -> some View {
    let selected = reading.selected(for: sku)
    let common = reading.common
    return TagRows {
      ForEach(reading.tags(for: sku)) { tag in
        let active = tag == selected
        let shared = common.contains(tag)
        Button { choose(tag, for: sku) } label: {
          HStack(spacing: 4) {
            if shared { Image(systemName: "link").font(.caption2) }
            TagLabel(words: tag.label).font(.footnote.weight(.medium))
          }.padding(.horizontal, 9).frame(minHeight: 33)
            .foregroundStyle(active ? Tone.paper : Tone.ink)
            .background(active ? Tone.ink : Tone.ink.opacity(0.066), in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(TouchStyle())
          .accessibilityLabel(sku + " · " + studio.text(tag.label))
          .accessibilityHint(shared ? studio.wording("两款一起切换", "Switch both pieces", "Cambia entrambe") : "")
          .accessibilityAddTraits(active ? .isSelected : [])
      }
    }.frame(width: width, alignment: .leading)
  }

  private func pair(_ width: CGFloat) -> some View {
    let column = (width - 14) / 2
    return VStack(alignment: .leading, spacing: 3) {
      HStack(alignment: .top, spacing: 14) {
        ForEach(displayed) { item in
          picture(item, width: column).transition(.opacity)
        }
      }
      HStack(alignment: .top, spacing: 14) {
        ForEach([reading.left, reading.right], id: \.self) { sku in
          tags(for: sku, width: column)
        }
      }
    }
  }

  private func alternatives(_ options: [Plant]) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        text(studio.wording("更换右侧", "Change right piece", "Cambia a destra"))
          .font(.subheadline.weight(.semibold))
        Spacer(minLength: 4)
        if let guide = PairGuide.suggestions[reading.left],
           let peer = options.first(where: { $0.sku == guide.other }) {
          Button {
            withAnimation(motion) {
              reading.replace(with: peer.sku)
              reading.choose(guide.tag, for: reading.left)
            }
          } label: {
            HStack(spacing: 4) {
              Image(systemName: "sparkle.magnifyingglass")
              text(studio.wording("推荐", "Suggested", "Consigliata"))
              Text(verbatim: peer.sku)
            }.font(.caption.weight(.medium)).frame(minHeight: 44)
          }.buttonStyle(TouchStyle())
        }
      }.frame(height: 44)
      ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
          LazyHStack(spacing: 10) {
            ForEach(options) { p in
              let active = reading.right == p.sku
              Button { replace(p.sku) } label: {
                VStack(spacing: 4) {
                  Shot(p.foliage, size: 200, fill: false).frame(width: 51, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(active ? Tone.ink : .clear, lineWidth: 1.6))
                  Text(verbatim: p.sku).font(.caption2).opacity(active ? 1 : 0.65)
                }
              }.id(p.sku).buttonStyle(TouchStyle()).accessibilityLabel(p.copy(studio.lang).name)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
          }
        }.frame(height: 91)
          .onChange(of: [reading.left, reading.right], initial: true) { old, new in
            withAnimation(old == new || reduce ? nil : motion) { reader.scrollTo(reading.right, anchor: .center) }
          }
      }
    }
  }

  @ViewBuilder private var sharedNote: some View {
    if let tag = linked {
      let guide = reading.guide
      let note = guide?.tag == tag ? guide?.note : nil
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 6) {
          Image(systemName: "link")
          text(studio.text(tag.label))
        }.font(.subheadline.weight(.semibold))
        FeaturePassage(value: note ?? tag.lesson)
      }.padding(14).background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 15))
        .id(targets).transition(.opacity)
    }
  }
  private var commentary: some View {
    ForEach(displayed) { item in
      VStack(alignment: .leading, spacing: 5) {
        HStack(spacing: 6) {
          Text(verbatim: item.id.sku).tracking(1)
          if let tag = item.id.tag { text(studio.text(tag.label)) }
        }.font(.subheadline.weight(.semibold))
        FeaturePassage(value: item.note)
      }.transition(.opacity)
    }
  }

  private func content(_ width: CGFloat) -> some View {
    let options = peers
    return VStack(alignment: .leading, spacing: 13) {
      HStack {
        text(studio.pairTitle).font(Tone.title(26)).accessibilityAddTraits(.isHeader)
        Spacer()
        text(reading.group == .form
             ? studio.wording("植物实拍", "Plant photos", "Foto botaniche")
             : studio.wording("绣面局部", "Stitch details", "Dettagli ricamati"))
          .font(.caption.weight(.medium)).opacity(0.72)
      }
      ChoiceRail(labels: TraitGroup.allCases.map { studio.text($0.label) },
                 selected: reading.group.rawValue, phase: studio.letterPhase) { value in
        withAnimation(motion) { reading.show(TraitGroup.allCases[value]) }
      }
      if displayed.count == 2 {
        pair(width)
        sharedNote
        if options.count > 1 { alternatives(options) }
        commentary
      } else {
        ProgressView().frame(width: width, height: width * 0.67)
      }
    }.frame(width: width, alignment: .leading).padding(.top, 6).padding(.bottom, 28)
  }
  var body: some View {
    GeometryReader { geo in
      let width = min(PageHeader(geo.size).spread(744, upTo: 1030),
                      max(1, geo.size.width - (geo.size.width < 520 ? 36 : 64)))
      VStack(spacing: 4) {
        header
        PageScroll { content(width) }.scrollIndicators(.hidden)
      }.frame(width: width).frame(maxWidth: .infinity)
        .padding(.top, PageHeader(geo.size).top(studio.immersive, normal: 6))
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .animation(reduce ? .easeOut(duration: 0.16) : Tone.resize, value: studio.lang)
      .pageOrigin(studio.immersive)
      .statusBarHidden(studio.immersive)
      .persistentSystemOverlays(studio.immersive ? .hidden : .automatic)
      .accessibilityAction(.escape) { dismiss() }
      .task(id: targets) { await load(targets) }
      .fullScreenCover(item: $inspection) { item in
        FeatureInspector(item: item).environmentObject(studio)
      }
  }
}
