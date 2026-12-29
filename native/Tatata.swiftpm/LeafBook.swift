import SwiftUI

// Favourites are edited directly. The pot and its undo history only change
// when the reader accepts a preview.
struct LeafBookView: View {
  let original: PlantArrangement
  let slot: Int
  let pins: Set<Int>
  let book: LeafBook
  let designs: [PlantArrangement]
  @Binding var sets: ArrangementSets
  @State private var source: ArrangementSets.Scope?
  @State private var pickingSource = false
  @Binding var favourites: Data
  let apply: (PlantArrangement) -> Void

  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var draft: PlantArrangement
  @State private var onlySaved = false
  @State private var colour: Int?
  @State private var suggesting = false
  @State private var options = [PlantArrangement]()
  @State private var index = 0

  init(design: PlantArrangement, slot: Int, pins: Set<Int>, plants: [Plant],
       favourites: Binding<Data>, designs: [PlantArrangement], sets: Binding<ArrangementSets>,
       apply: @escaping (PlantArrangement) -> Void) {
    self.designs = designs
    _sets = sets
    original = design
    self.slot = slot
    self.pins = pins
    book = LeafBook(plants)
    _favourites = favourites
    self.apply = apply
    _draft = State(initialValue: design)
  }

  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.35) }
  private var saved: Set<String> { LeafBook.favourites(favourites) }
  private var sourceCodes: Set<String>? {
    source.map { ArrangementSets.codes(sets.designs(designs, in: $0)) }
  }
  private var visible: [LeafBook.Leaf] {
    let allowed = onlySaved ? sourceCodes?.intersection(saved) ?? saved : sourceCodes
    return book.filtered(favourites: allowed, colour: colour)
  }
  private var preview: PlantArrangement? {
    guard suggesting else { return draft }
    return options.indices.contains(index) ? options[index] : nil
  }
  private var locked: Bool { pins.union([slot]).isSuperset(of: original.leaves.indices) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func label(_ value: String) -> some View {
    Text(value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.68)
  }
  private func position(_ i: Int) -> String {
    [t("左叶","Left","Sinistra"), t("右叶","Right","Destra"), t("中叶","Centre","Centro")][i]
  }
  private func refresh() {
    index = 0
    options = suggesting ? LeafBook.ideas(for: draft, keeping: slot, pins: pins, from: visible) : []
  }
  private func chooseSource(_ scope: ArrangementSets.Scope?) {
    withAnimation(motion) {
      source = scope
      refresh()
    }
  }
  private func changeMode(_ i: Int) {
    withAnimation(motion) {
      suggesting = i == 1
      refresh()
    }
  }
  private func filter(_ shade: Int?, savedOnly: Bool) {
    withAnimation(motion) {
      colour = shade
      onlySaved = savedOnly
      refresh()
    }
  }
  private func choose(_ leaf: LeafBook.Leaf) {
    withAnimation(motion) { draft.choose(leaf.plant.sku, photo: leaf.photo, at: slot) }
  }
  private func toggle(_ id: String) {
    withAnimation(motion) { favourites = LeafBook.toggling(id, in: favourites) }
  }
  private func accept() {
    guard let preview, preview != original else { return }
    apply(preview)
    dismiss()
  }

  private var heading: some View {
    HStack {
      label(t("选叶册","Leaf album","Album delle foglie")).font(Tone.title(27))
      Spacer(minLength: 4)
      let ids = sourceCodes?.intersection(saved) ?? saved
      let n = book.entries.filter { ids.contains($0.id) }.count
      Button { filter(colour, savedOnly: !onlySaved) } label: {
        HStack(spacing: 5) {
          Image(systemName: onlySaved ? "heart.fill" : "heart")
          label(t("只看收藏","Favourites","Preferite"))
          Text(String(n)).monospacedDigit()
        }.font(.subheadline.weight(.medium))
          .padding(.horizontal, 12).frame(height: 36)
          .background(onlySaved ? Tone.gold : Tone.ink.opacity(0.065), in: Capsule())
          .frame(height: 44)
      }.accessibilityAddTraits(onlySaved ? .isSelected : [])
    }.frame(height: 44)
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
  }

  private func swatch(_ shade: ThreadColor?) -> some View {
    let selected = colour == shade?.rgb
    let name = shade.map { studio.text($0.name) } ?? t("全部配色","All colours","Tutti i colori")
    return Button {
      filter(selected ? nil : shade?.rgb, savedOnly: onlySaved)
    } label: {
      HStack(spacing: 6) {
        if let shade {
          Circle().fill(Color(uiColor: shade.uiColor)).frame(width: 17, height: 17)
            .overlay(Circle().strokeBorder(Tone.ink.opacity(0.13)))
        } else { Image(systemName: "swatchpalette") }
        label(name)
      }.font(.caption.weight(.medium)).fixedSize()
        .padding(.horizontal, 11).frame(height: 34)
        .background(selected ? Tone.ink.opacity(0.08) : .clear, in: Capsule())
        .overlay(RoundedRectangle(cornerRadius: 17, style: .circular)
          .strokeBorder(Tone.ink.opacity(selected ? 0.75 : 0.14)))
        .frame(height: 44)
    }.accessibilityAddTraits(selected ? .isSelected : [])
  }

  private var palette: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 7) {
        swatch(nil)
        ForEach(studio.colours, id: \.rgb) { swatch($0) }
      }.animation(reduce ? .easeInOut(duration: 0.14) : Tone.resize, value: studio.lang)
    }.frame(height: 44)
  }

  private func tile(_ leaf: LeafBook.Leaf, isSaved: Bool) -> some View {
    let selected = draft.photoCode(slot) == leaf.id
    let name = leaf.plant.copy(studio.lang).name + " " + leaf.id
    return ZStack(alignment: .topTrailing) {
      Button { choose(leaf) } label: {
        VStack(spacing: 5) {
          Shot(leaf.texture, size: 345, fill: false)
            .padding(.horizontal, 10).padding(.top, 16)
            .aspectRatio(0.98, contentMode: .fit)
          Text(verbatim: leaf.id).font(.caption.weight(.medium).monospacedDigit())
            .lineLimit(1).minimumScaleFactor(0.68)
        }.padding(.bottom, 10).frame(maxWidth: .infinity)
          .background(selected ? Tone.gold.opacity(0.18) : Tone.ink.opacity(0.045),
                      in: RoundedRectangle(cornerRadius: 16))
          .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected ? Tone.gold : .clear, lineWidth: 2))
      }.accessibilityLabel(name).accessibilityAddTraits(selected ? .isSelected : [])
      Button {
        toggle(leaf.id)
      } label: {
        Image(systemName: isSaved ? "heart.fill" : "heart")
          .font(.system(size: 15, weight: .medium))
          .foregroundStyle(isSaved ? Tone.ink : Tone.ink.opacity(0.7))
          .frame(width: 30, height: 30)
          .background(isSaved ? Tone.gold : Tone.paper.opacity(0.92), in: Circle())
          .frame(width: 44, height: 44)
      }.accessibilityLabel((isSaved ? t("取消收藏","Remove favourite","Rimuovi dai preferiti")
                                   : t("收藏单叶","Favourite leaf","Aggiungi ai preferiti")) + " " + name)
    }
  }

  private func empty(_ message: String, reset: Bool) -> some View {
    VStack(spacing: 12) {
      Image(systemName: "leaf").font(.title2)
      Text(message).translating(studio.letterPhase)
        .font(.subheadline).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      if reset {
        Button { source = nil; filter(nil, savedOnly: false) } label: {
          label(t("查看全部单叶","Show all leaves","Mostra tutte le foglie"))
            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
      }
    }.padding(16).frame(maxWidth: .infinity, minHeight: 154)
  }

  @ViewBuilder private var leaves: some View {
    let choices = visible
    let ids = saved
    if choices.isEmpty {
      empty(onlySaved && ids.isEmpty
        ? t("点按单叶上的爱心，把喜欢的那一片留在这里。",
            "Tap the heart on a leaf to keep it here.",
            "Tocca il cuore su una foglia per ritrovarla qui.")
        : t("没有符合这组条件的单叶。","No leaves match these filters.","Nessuna foglia corrisponde ai filtri."), reset: true)
    } else {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 88, maximum: 156), spacing: 10)], spacing: 10) {
        ForEach(choices) { leaf in
          tile(leaf, isSaved: ids.contains(leaf.id))
        }
      }.padding(.vertical, 4)
    }
  }

  private var page: Int { index / 3 }
  private var pages: Int { (options.count + 2) / 3 }
  private func turn(_ delta: Int) {
    guard pages > 1 else { return }
    withAnimation(motion) { index = ((page + delta + pages) % pages) * 3 }
  }
  private func arrow(_ delta: Int) -> some View {
    Button { turn(delta) } label: {
      Image(systemName: delta < 0 ? "chevron.left" : "chevron.right").frame(width: 44, height: 44)
    }.accessibilityLabel(delta < 0 ? t("上一组","Previous set","Gruppo precedente")
                                   : t("下一组","Next set","Gruppo successivo"))
  }

  @ViewBuilder private func suggestions(height: CGFloat) -> some View {
    if locked {
      empty(t("其余位置都已固定。回到编辑器，取消固定后再试。",
              "All other positions are pinned. Unpin one in the editor.",
              "Le altre posizioni sono bloccate. Sbloccane una nell’editor."), reset: false)
    } else if options.isEmpty {
      empty(t("没有可替换的单叶。试试其他配色或收藏更多叶片。",
              "No new leaves to try. Change the colour or favourite more leaves.",
              "Nessuna foglia da provare. Cambia colore o aggiungi altre foglie ai preferiti."), reset: true)
    } else if let preview {
      let start = page * 3
      let group = options[start..<min(start + 3, options.count)]
      let thumb = (height - 16) / 3
      VStack(spacing: 8) {
        HStack(spacing: 6) {
          if pages > 1 { arrow(-1) }
          VStack(spacing: 3) {
            label(t("保留所选和固定的叶片","Selected and pinned leaves stay","Restano le foglie scelte e bloccate"))
              .font(.caption).opacity(0.76)
            if pages > 1 {
              Text("\(page + 1) / \(pages)").font(.caption.monospacedDigit())
            }
          }.frame(maxWidth: .infinity)
          if pages > 1 { arrow(1) }
        }.frame(height: 44)
        HStack(spacing: 12) {
          VStack(spacing: 8) {
            ForEach(Array(group.enumerated()), id: \.element.id) { offset, item in
              let selected = start + offset == index
              Button { withAnimation(motion) { index = start + offset } } label: {
                ArrangementArt(design: item, branded: false, previewPixels: ArrangementArt.thumbnailPixels)
                  .frame(width: thumb * 0.75, height: thumb)
                  .clipShape(RoundedRectangle(cornerRadius: 10))
                  .overlay(RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? Tone.gold : Tone.ink.opacity(0.11), lineWidth: selected ? 3 : 1))
              }.accessibilityLabel(item.checklist(plants: studio.plants, language: studio.lang))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .transition(.opacity)
            }
          }
          ArrangementArt(design: preview, previewPixels: 780)
            .frame(width: height * 0.75, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        HStack(spacing: 4) {
          ForEach(preview.displayOrder, id: \.self) { i in
            VStack(spacing: 2) {
              HStack(spacing: 4) {
                if i == slot || pins.contains(i) { Image(systemName: "pin.fill") }
                label(position(i))
              }.opacity(0.68)
              Text(verbatim: preview.photoCode(i)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.75)
            }.frame(maxWidth: .infinity)
          }
        }.font(.caption.weight(.medium))
      }.frame(maxWidth: 506).frame(maxWidth: .infinity)
    }
  }

  private var footer: some View {
    let available = preview != nil && preview != original
    return HStack(spacing: 12) {
      if !suggesting {
        ArrangementArt(design: draft, branded: false, previewPixels: 360)
          .frame(width: 60, height: 80).clipShape(RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 5) {
            label(position(slot))
            Text(verbatim: draft.photoCode(slot)).monospacedDigit()
          }.font(.caption).opacity(0.74)
          if let item = studio.plants.first(where: { $0.sku == draft.leaves[slot] }) {
            label(item.copy(studio.lang).name).font(Tone.title(17))
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }
      Button(action: accept) {
        label(suggesting ? t("采用这组搭配","Use this arrangement","Usa questa composizione")
                         : t("选用","Use leaf","Usa foglia"))
          .font(.subheadline.weight(.semibold))
          .frame(maxWidth: suggesting ? .infinity : 100, minHeight: 46)
          .background(Tone.gold, in: Capsule())
      }.disabled(!available).opacity(available ? 1 : 0.48)
    }.frame(minHeight: 52)
  }

  private var filters: some View {
    VStack(spacing: 6) {
      heading
      ChoiceRail(labels: [t("挑选单叶","Choose a leaf","Scegli una foglia"),
                          t("搭配灵感","Ideas","Idee")],
                 selected: suggesting ? 1 : 0, phase: studio.letterPhase, select: changeMode)
      palette
    }
  }
  private var toolbar: some View {
    HStack {
      LanguageStrip()
      Spacer(minLength: 0)
      if !designs.isEmpty {
        CollectionButton(sets: sets, scope: source, source: true) { pickingSource = true }
      }
      Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
        .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 44)
  }

  private func browse(height: CGFloat, scrollingFilters: Bool = false) -> some View {
    ScrollViewReader { reader in
      PageScroll(margin: 14) {
        VStack(spacing: 6) {
          Color.clear.frame(height: 1).id("album-top")
          if scrollingFilters { filters }
          if suggesting { suggestions(height: height) } else { leaves }
        }
      }.onChange(of: suggesting) { _, _ in reader.scrollTo("album-top", anchor: .top) }
        .onChange(of: colour) { _, _ in reader.scrollTo("album-top", anchor: .top) }
        .onChange(of: onlySaved) { _, _ in reader.scrollTo("album-top", anchor: .top) }
        .onChange(of: source) { _, _ in reader.scrollTo("album-top", anchor: .top) }
    }
  }

  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 500
      if short && geo.size.width >= 580 {
        let sidebar = min(345, geo.size.width * 0.46)
        HStack(spacing: 14) {
          VStack(spacing: 5) {
            toolbar
            PageScroll(margin: 14) { filters }.scrollBounceBehavior(.basedOnSize)
            footer
          }.frame(width: sidebar)
          Divider()
          browse(height: max(174, min(geo.size.height - 126, geo.size.width - sidebar - 70)))
        }.padding(.horizontal, 14).padding(.vertical, 6)
          .frame(maxWidth: 1140).frame(maxWidth: .infinity)
      } else {
        let inset: CGFloat = geo.size.width < 380 ? 14 : 20
        let artHeight = max(174, min(492, geo.size.width - 2 * inset - 10,
                                     short ? 250 : max(204, geo.size.height - 415)))
        VStack(spacing: 6) {
          toolbar
          if !short { filters }
          browse(height: artHeight, scrollingFilters: short)
          Divider()
          footer
        }.padding(.horizontal, inset)
          .padding(.vertical, 10).frame(maxWidth: 740).frame(maxWidth: .infinity)
      }
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
      .sheet(isPresented: $pickingSource) {
        CollectionShelf(.leaves, saved: designs, sets: sets, active: source) { _, scope in
          chooseSource(scope)
        }.environmentObject(studio)
      }
      .task { if studio.replayingAlbum { try? await replay() } }
      .sensoryFeedback(.selection, trigger: favourites)
      .onChange(of: favourites) { _, _ in if suggesting { refresh() } }
  }
}

// Only run on explicit console launch. The editor supplies in-memory favourites.
private extension LeafBookView {
  func replay() async throws {
    try await Task.sleep(for: .milliseconds(650))
    guard visible.count == 43, saved.isEmpty else { return }
    pickingSource = true
    while pickingSource { try await Task.sleep(for: .milliseconds(150)) }
    try await Task.sleep(for: .milliseconds(550))
    guard Set(visible.map(\.id)) == ["ANA17/02","BEB08/02","CAB01/02"] else { return }
    changeMode(1)
    guard options.count == 2, options.allSatisfy({ $0.photoCode(2) == "CAB01/02" }) else { return }
    print("CollectionReplay leaves 3 ideas 2 pin kept"); fflush(stdout)
    changeMode(0)
    chooseSource(nil)
    for id in ["CAB02/03","BEB08/02","ANA09/01","BEA11/01","BEB13/01","ANA17/02"] { toggle(id) }
    try await Task.sleep(for: .milliseconds(450))
    filter(nil, savedOnly: true)
    guard visible.count == 6, let leaf = visible.first(where: { $0.id == "ANA17/02" }),
          let shade = leaf.plant.palette.first?.rgb else { return }
    try await Task.sleep(for: .milliseconds(450))
    filter(shade, savedOnly: true)
    guard visible.contains(where: { $0.id == leaf.id }),
          visible.allSatisfy({ saved.contains($0.id) && $0.plant.palette.contains { $0.rgb == shade } }) else { return }
    choose(leaf)
    print("AlbumReplay filters", visible.count, draft.photoCode(slot)); fflush(stdout)
    try await Task.sleep(for: .milliseconds(550))
    filter(nil, savedOnly: true)
    changeMode(1)
    guard options.count == 5 else { return }
    try await Task.sleep(for: .milliseconds(550))
    turn(1)
    guard let item = preview, index == 3, saved.contains(item.photoCode(1)),
          item.photoCode(2) == original.photoCode(2), item.photoCode(slot) == leaf.id else { return }
    for lang in ["zh", "en", "it"] {
      studio.translate(to: lang, reduce: reduce)
      try await Task.sleep(for: .milliseconds(1100))
      guard studio.lang == lang, preview == item, onlySaved else { return }
    }
    studio.translate(to: "en", reduce: reduce)
    studio.translate(to: "zh", reduce: reduce)
    try await Task.sleep(for: .milliseconds(1100))
    guard studio.lang == "zh", preview == item else { return }
    print("AlbumReplay languages zh en it rapid-zh", item.id); fflush(stdout)
    accept()
  }
}
