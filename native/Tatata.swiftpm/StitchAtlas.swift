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
      let width = min(1060, max(1, geo.size.width - 2 * pad))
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
        ScrollView(.vertical, showsIndicators: false) {
          if wide {
            let column = max(248, width * 0.33)
            HStack(alignment: .top, spacing: 24) {
              plates(width: width - 24 - column)
              VStack(spacing: 22) {
                tools
                choices
              }.frame(width: column)
            }.padding(.vertical, 8)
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
