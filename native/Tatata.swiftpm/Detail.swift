import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct AlbumItem {
  let path: String
  let caption: String
  var macro = false
}
struct Album: Identifiable {
  let id = UUID()
  let items: [AlbumItem]
  let start: Int
  var isGallery = false
  var fromNote = false
  var fromField = false
  static let galleryID = "main-gallery"
  var sourceID: String {
    if isGallery { return Self.galleryID }
    if fromField { return "field-" + items[start].path }
    return (fromNote ? "note-" : "") + items[start].path
  }
}
struct DetailLayout {
  let horizontal, wide: Bool
  let pad, top, photo: CGFloat
  // Measure the visible columns together. The scroll indicator sits beyond
  // the reading measure and must not shift the photo's flight destination.
  static let readingLimit: CGFloat = 720
  let gap, margin, readingWidth, rail: CGFloat
  init(_ size: CGSize, immersive: Bool) {
    horizontal = GalleryLayout(width:size.width,height:size.height).horizontal
    wide = horizontal || (size.width > 745 && size.height >= 510)
    pad = max(20,min(54,0.038 * size.width))
    top = PageHeader(size).top(immersive,normal:horizontal ? 4 : 14)
    if horizontal { photo = max(90,min(size.width*0.39,(size.height-142)*0.75)) }
    else if wide { photo = min(size.width*0.41,(size.height-210-top+14)*0.75) }
    else { photo = max(1,min(376,size.width-2*pad-12)) }
    gap = wide ? min(92, size.width * 0.052) : 0
    let columns = (wide ? photo : 0) + gap + Self.readingLimit
    margin = max(pad, (size.width - columns) / 2)
    readingWidth = max(1, size.width - 2 * margin - (wide ? photo + gap : 0))
    rail = max(8, PageHeader.scrollGutter)
  }
}

// Only the first photo rectangle is needed for the outgoing animation.
// Keep the pager, paragraphs, illustration and editor tasks out of the home tree.
struct DetailPhotoGuide: View {
  let visit: UInt64
  let path: String
  let immersive: Bool
  var body: some View {
    GeometryReader { geo in
      let layout = DetailLayout(geo.size,immersive:immersive)
      VStack(spacing:0) {
        Color.clear.frame(height:44).padding(.top,layout.top).padding(.bottom,layout.horizontal ? 4 : 14)
        Divider().hidden()
        Color.clear.frame(width:layout.photo,height:layout.photo/0.75)
          .background(AlbumAnchor(visit:visit,path:path,macro:false))
          .padding(.top,layout.horizontal ? 10 : layout.wide ? 22 : 16)
          .frame(maxWidth:.infinity,alignment:layout.wide ? .leading : .center)
        Spacer(minLength:0)
      }.padding(.horizontal,layout.margin)
    }
  }
}

struct PlantDetail: View {
  let visit: UInt64
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) var reduce
  @State private var selected = 0
  private enum Stage: Int, CaseIterable {
    case article, controls, title, introduction, record, thumbnails, letter, chapters, observations, fieldPhotos
    var delay: Int {
      switch self {
      case .article: return 24
      case .controls: return 24
      case .title: return 28
      case .introduction: return 32
      case .record: return 26
      case .thumbnails: return 32
      case .letter: return 57
      case .chapters: return 64
      case .observations: return 46
      case .fieldPhotos: return 48
      }
    }
  }
  // Only the matching section observes each insertion. In particular,
  // publishing a chapter must not reconstruct the page controller.
  @MainActor @Observable fileprivate final class Gate { var ready = false }
  @MainActor private final class Sections: ObservableObject {
    let gates = Stage.allCases.map { _ in Gate() }
  }
  @StateObject private var sections = Sections()
  private var gates: [Gate] { sections.gates }
  // Observe the return at the cleanup boundary, outside the layout that
  // owns the album and the reader. Each visit uses its own section gates.
  private struct RetireSections: ViewModifier {
    let sections: Sections
    let visit: UInt64
    @EnvironmentObject private var studio: Studio
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
      content
      .task(id: studio.closingDetail) {
        // The text and strip have finished fading before the photo lands.
        // Keep the full scroll view intact for article returns and reversals.
        guard !reduce, studio.closingDetail, !studio.closingArticle,
              UIDevice.current.userInterfaceIdiom == .phone || UIDevice.current.userInterfaceIdiom == .pad
        else { return }
        for (delay, stages) in [(397, [Stage.fieldPhotos]), (28, [.chapters]), (30, [.letter]), (30, [.thumbnails]), (30, [.introduction])] {
          do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
          guard !Task.isCancelled, studio.detailVisit == visit, studio.closingDetail,
                !studio.closingArticle, studio.flying else { return }
          var transaction = Transaction()
          transaction.disablesAnimations = true
          withTransaction(transaction) {
            for stage in stages { sections.gates[stage.rawValue].ready = false }
          }
        }
      }
    }
  }
  private struct HeaderSlot<Content: View>: View {
    let gate: Gate
    @EnvironmentObject private var studio: Studio
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ViewBuilder let content: () -> Content

    var body: some View {
      if gate.ready || !studio.flying || reduce { content() }
      else { Color.clear.frame(height: 44) }
    }
  }
  private func showChapters() {
    for gate in gates where !gate.ready { gate.ready = true }
  }
  // Keep the generic metadata for the text, disclosures and chapter
  // anchors out of the first frame. Each gate constructs its own subtree
  // lazily. The type behind a given section stays fixed for the visit.
  private struct SectionBody: View {
    let gate: Gate
    let content: () -> AnyView
    var body: some View {
      if gate.ready { content() }
    }
  }

  private struct ChapterTabs: View {
    let width: CGFloat
    let compact: Bool
    let phase: Double
    let choose: (String) -> Void
    @EnvironmentObject private var studio: Studio
    var body: some View {
      let span = min(486, width - (compact ? 248 : 408))
      HStack(spacing: 0) {
        ForEach(["words", "nature", "making"], id: \.self) { key in
          Button { choose(key) } label: {
            Text(studio.t(key)).translating(phase)
              .font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
              .padding(.horizontal, 4)
              .frame(width: span / 3, height: 44, alignment: .center)
              .contentShape(Rectangle())
          }
        }
      }.offset(x: compact ? -70 : 0)
    }
  }
  private struct DelayedStrip<Content: View>: View {
    let gate: Gate
    let height: CGFloat
    @ViewBuilder let content: () -> Content
    var body: some View {
      if gate.ready { content() }
      else { Color.clear.frame(height: height) }
    }
  }
  // The wide layout already has its photo marker in the other column.
  // Reserve the article frame while the initial photo layout is committed.
  private struct ArticleSlot<Content: View>: View {
    let wide: Bool
    @EnvironmentObject private var studio: Studio
    @Environment(\.accessibilityReduceMotion) private var reduce
    let gate: Gate
    @ViewBuilder let content: () -> Content
    var body: some View {
      if wide {
        // The scroll view fills the space left by the fixed photo column.
        // Do not feed intermediate HStack width proposals back through
        // every paragraph and nested stack during a photo return.
        GeometryReader { bounds in
          if gate.ready {
            content().frame(width: bounds.size.width, height: bounds.size.height, alignment: .topLeading)
          }
        }
      } else if gate.ready || reduce || !studio.bridge.usedPreparedTarget || !studio.flying {
        // Once the article has mounted, ownership changes must no longer
        // invalidate the scroll view or its parent GeometryReader.
        content()
      } else {
        // The live guide already owns the destination. Hold the full
        // width while the narrow scroll hierarchy waits for its own frame.
        Color.clear
      }
    }
  }

  private struct PhotoPager<Content: View>: View {
    @EnvironmentObject private var studio: Studio
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var ready = false
    @ViewBuilder let content: () -> Content

    var body: some View {
      ZStack {
        if ready || (!studio.flying && studio.screen == .detail) {
          content()
        } else {
          Color.clear
        }
      }
      .task {
        if (studio.flying || studio.screen == .home) && !reduce {
          let delay = studio.screen == .home ? 105 : (UIDevice.current.userInterfaceIdiom == .pad ? 168 : 130)
          do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
        }
        guard !Task.isCancelled, !studio.closingDetail else { return }
        ready = true
      }
      .task(id: studio.closingDetail) {
        // During a shared photo return UIKit already owns the visible image.
        // Leave the marker and its frame in place, but retire the hidden
        // page controller before the carousel handoff at the end of the flight.
        guard !reduce, studio.closingDetail, !studio.closingArticle,
              UIDevice.current.userInterfaceIdiom == .phone || UIDevice.current.userInterfaceIdiom == .pad
        else { return }
        do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
        guard !Task.isCancelled, studio.closingDetail, studio.flying else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { ready = false }
      }
    }
  }
  @State private var showRecord = false
  @State private var leafNote = 0
  @State private var materials: MaterialPage?
  @State private var atlas: StitchTheme?
  @State private var feature: PieceTag?
  @State private var readingPair: PairedReading?
  @State private var showAssembly = false
  @State private var studyRoute: StudyRoute?
  @State private var fieldDetail = false
  private var studying: Bool { studyRoute != nil }
  @State private var writing = false
  @State private var composing = false
  @State private var photos = AlbumPresentation()
  @State private var chapter: String?
  @State private var entrance = DetailEntrance()
  @Namespace private var selection
  @Namespace private var lightbox
  // A prepared album belongs to its visit, even while the deck moves underneath.
  let p: Plant
  var copy: Message { p.copy(studio.lang) }
  var shots: [AlbumItem] {
    let pot = AlbumItem(path: p.productImages[0], caption: copy.name + " · " + studio.potTitle)
    let leaf = AlbumItem(path: p.foliage, caption: copy.name + " · " + studio.leafTitle)
    var list = studio.leaves ? [leaf, pot] : [pot, leaf]
    list.append(
      AlbumItem(
        path: p.productImages[0], caption: copy.name + " · " + studio.t("thread"), macro: true))
    for (index, path) in p.singles.enumerated() {
      let name = index == 0 ? studio.wording("左叶", "Left leaf", "Foglia sinistra")
        : index == p.leafCount - 1 ? studio.wording("右叶", "Right leaf", "Foglia destra")
        : studio.wording("中叶", "Center leaf", "Foglia centrale")
      list.append(AlbumItem(path: path, caption: copy.name + " · " + name))
    }
    for (n, path) in p.productImages.dropFirst().enumerated() {
      list.append(AlbumItem(path: path, caption: copy.name + " · " + studio.t("photo") + " \(n+2)"))
    }
    return list
  }
  var nature: [AlbumItem] {
    p.botanicalPhotos.map { AlbumItem(path: $0.path, caption: studio.text($0.caption)) }
  }
  var body: some View {
    GeometryReader { geo in
      let layout = DetailLayout(geo.size,immersive:studio.immersive)
      let horizontal = layout.horizontal
      let wide = layout.wide
      let margin = layout.margin
      let headerWidth = geo.size.width - 2 * margin
      let compact = geo.size.width < 920 || headerWidth < 830
      let top = layout.top
      let maxPhoto = layout.photo
      VStack(spacing: 0) {
        let chapters = wide && geo.size.width >= 630
        HeaderSlot(gate: gates[Stage.controls.rawValue]) {
          HeaderBar(compact: compact, chapters: chapters).overlay {
            if chapters {
              ChapterTabs(width: headerWidth, compact: compact,
                          phase: studying ? 0 : studio.letterPhase) { key in
                showChapters()
                chapter = key
              }
            }
          }.modifier(SectionEntrance())
        }.frame(height: 44).padding(.top, top).padding(.bottom, horizontal ? 4 : 14)
          .padding(.horizontal, margin)
        Divider().padding(.horizontal, margin)
        HStack(alignment: .top, spacing: layout.gap) {
          if wide {
            gallery(width: maxPhoto, horizontal: horizontal).padding(.top, horizontal ? 10 : 22)
          }
          // A missing guide or an interactive visit needs a live marker
          // immediately. Never postpone that scroll view.
          ArticleSlot(wide: wide, gate: gates[Stage.article.rawValue]) {
            ScrollViewReader { proxy in
              ScrollView {
                // Reserve the entire visible column up front. The top stays put
                // when the next section takes the article past the fold.
                let viewport = max(1, geo.size.height - top - 44 - (horizontal ? 4 : 14) - 1)
                VStack(alignment: .leading, spacing: 20) {
                  if !wide {
                    gallery(width: layout.photo).frame(maxWidth: .infinity)
                  }
                  SectionBody(gate: gates[Stage.title.rawValue]) {
                    AnyView(
                      Group {
                        HStack {
                          localized({ $0.t("object").uppercased() + " · " + p.sku }).tracking(1.7)
                            .font(.caption.weight(.semibold)).opacity(0.7)
                          Spacer()
                          SavePiece(plant: p, inDetail: true)
                        }
                        localized({ p.copy($0.lang).name }).font(
                          Tone.title(wide ? min(45, geo.size.width * 0.049) : 35)
                        )
                        .lineLimit(wide && layout.readingWidth >= 690 ? 1 : nil)
                        .minimumScaleFactor(0.66)
                        .fixedSize(horizontal: false, vertical: true)
                      }.modifier(Reveal(entrance: entrance, delay: 0.05))
                        .modifier(SectionEntrance())
                    )
                  }
                  SectionBody(gate: gates[Stage.introduction.rawValue]) {
                    AnyView(
                      Group {
                        paragraph({ p.copy($0.lang).introduction })
                        if StitchStudy.studies[p.sku] != nil, !p.botanicalPhotos.isEmpty {
                          studyLink
                        }
                        SectionBody(gate: gates[Stage.record.rawValue]) { AnyView(record) }
                      }.modifier(Reveal(entrance: entrance, delay: 0.08))
                        .modifier(SectionEntrance())
                    )
                  }
                  SectionBody(gate: gates[Stage.letter.rawValue]) {
                    AnyView(
                      letter.foregroundStyle(Tone.ink).modifier(Reveal(entrance: entrance, delay: 0.13))
                        .id("words").modifier(SectionEntrance())
                    )
                  }
                  SectionBody(gate: gates[Stage.chapters.rawValue]) {
                    // Stable chapter IDs let ScrollViewReader reach unmeasured sections.
                    AnyView(
                      LazyVStack(alignment:.leading, spacing:16) {
                        botany.modifier(Reveal(entrance: entrance, delay: 0.19)).id("nature")
                        SectionBody(gate: gates[Stage.fieldPhotos.rawValue]) { AnyView(botanicalFacts) }
                        SectionBody(gate: gates[Stage.fieldPhotos.rawValue]) {
                          AnyView(making.modifier(Reveal(entrance: entrance, delay: 0.24)))
                        }.id("making")
                        SectionBody(gate: gates[Stage.fieldPhotos.rawValue]) { AnyView(assembly) }
                      }.modifier(SectionEntrance())
                    )
                  }
                }.padding(.vertical, horizontal ? 10 : (wide ? 28 : 16)).padding(.bottom, 40).frame(
                  maxWidth: DetailLayout.readingLimit, minHeight: wide ? viewport : nil, alignment: .topLeading
                )
                .background(ArticleAnchor(visit: visit))
                .padding(.trailing, layout.rail)
              }.defaultScrollAnchor(wide ? .top : nil)
                .modifier(ArticleInteraction()).onChange(of: chapter, initial: true) {
                _, value in
                guard let value else { return }
                withAnimation(reduce ? nil : .easeInOut(duration: 0.35)) {
                  proxy.scrollTo(value, anchor: .top)
                }
                chapter = nil
              }
            }
          }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }.padding(.leading, margin).padding(.trailing, margin - layout.rail)
      }
    }.modifier(VisitEntrance(visit: visit, sku: p.sku, entrance: entrance))
      .modifier(RetireSections(sections: sections, visit: visit))
      .task(id: visit) {
        if let probe = PhotoReplay.current {
          probe.selection = { selected }
          probe.open = { mode in
            if mode == "scroll" { showChapters(); chapter = "nature"; return }
            let next = mode == "nature"
              ? Album(items: nature, start: 0)
              : Album(items: shots, start: selected, isGallery: true)
            probe.target = next.items[next.start].path
            photos.open(next)
          }
        }
        // Append below the fixed first section. An early chapter tap loads all anchors.
        for next in Stage.allCases {
          do { try await Task.sleep(for:.milliseconds(next.delay)) } catch { return }
          let gate = gates[next.rawValue]
          guard !gate.ready, !studio.closingDetail, !Task.isCancelled else { return }
          // Commit the final geometry once. Animate only the inserted sections.
          gate.ready = true
          if PageSample.tracingEntry {
            print("DetailStage", visit, next.rawValue, CACurrentMediaTime())
          }
        }
      }
      .onReceive(NotificationCenter.default.publisher(for: .init("TatataMeasureCard"))) { _ in
        if PageSample.enabled { writing = true }
      }
      .fullScreenCover(isPresented: $composing) {
        let workshop = ArrangementEditor(plant: p).environmentObject(studio)
        if #available(iOS 18.0, macCatalyst 18.0, *), !reduce {
          workshop.navigationTransition(.zoom(sourceID: "mix-" + p.sku, in: lightbox))
        } else { workshop }
      }
      .fullScreenCover(isPresented: $writing) {
        let editor = FlowerEditor(plant: p, language: studio.lang, plants: studio.plants)
        if #available(iOS 18.0, macCatalyst 18.0, *), !reduce {
          editor.navigationTransition(.zoom(sourceID: "letter-" + p.sku, in: lightbox))
        } else {
          editor
        }
      }
      .fullScreenCover(item: $materials) { page in
        MaterialBook(plant: p, page: page).environmentObject(studio)
      }
      .fullScreenCover(item: $atlas) { theme in
        StitchAtlas(sku: p.sku, theme: theme).environmentObject(studio)
      }
      .fullScreenCover(item: $feature) { tag in
        TraitIndex(candidates: studio.plants, anchor: p.sku, selection: TraitSelection(tag))
          .environmentObject(studio)
      }
      .fullScreenCover(item: $readingPair) { start in
        PairReader(start: start).environmentObject(studio)
      }
      .fullScreenCover(item: $studyRoute) { route in
        if let study = StitchStudy.studies[p.sku], !p.botanicalPhotos.isEmpty {
          let start = route == .stitches ? FieldStudy.studies[p.sku]?.stop : nil
          let reader = EmbroideryReader(plant: p, study: study, initialStop: start).environmentObject(studio)
          if #available(iOS 18.0, macCatalyst 18.0, *), !reduce {
            reader.navigationTransition(.zoom(sourceID: route.source(p), in: lightbox))
          } else {
            reader
          }
        }
      }
      .modifier(DetailAlbumPresenter(session: photos, selected: $selected, lightbox: lightbox))
  }
  private var studyLink: some View {
    Button { studyRoute = .original } label: {
      HStack(spacing: 14) {
        Shot(p.foliage, size: 200)
          .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 12))
          .modifier(AlbumSource(path: p.foliage, namespace: lightbox))
        VStack(alignment: .leading, spacing: 4) {
          localized { $0.wording("探索刺绣", "Explore the embroidery", "Esplora il ricamo") }.font(.headline)
          localized({ $0.text(p.motif) }).font(.subheadline).opacity(0.75)
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        Image(systemName: "arrow.up.right").font(.headline)
      }.padding(9).padding(.trailing, 9)
        .foregroundStyle(Tone.paper).background(Tone.ink, in: RoundedRectangle(cornerRadius: 18))
    }.buttonStyle(TouchStyle())
  }
  // Reserve the same line boxes at the actual column width for all three
  // translations. Only text is measured, never a second album or disclosure.
  private func localized(_ text: (MenuCopy) -> String) -> some View {
    let ui = studio.catalog.ui
    let motion = studying || writing || composing || atlas != nil ? 0 : studio.letterPhase
    let zh = text(MenuCopy(lang: "zh", ui: ui))
    let en = text(MenuCopy(lang: "en", ui: ui))
    let it = text(MenuCopy(lang: "it", ui: ui))
    let visible = Text(studio.lang == "zh" ? zh : (studio.lang == "it" ? it : en))
    return ZStack(alignment: .leading) {
      Text(zh).hidden()
      if en != zh { Text(en).hidden() }
      if it != en && it != zh { Text(it).hidden() }
    }.accessibilityHidden(true)
      .overlay(alignment: .topLeading) {
        visible.translating(motion)
      }
  }
  private func recordRow(_ value: (MenuCopy) -> String, systemImage: String) -> some View {
    Label {
      localized(value)
    } icon: {
      Image(systemName: systemImage)
    }
  }
  func paragraph(_ text: (MenuCopy) -> String) -> some View {
    localized(text).font(.system(size: 17)).lineSpacing(6)
      .fixedSize(horizontal: false, vertical: true)
  }
  func gallery(width: CGFloat, horizontal: Bool = false) -> some View {
    let list = shots
    let item = list[selected]
    let thumb =
      horizontal
      ? 33 : max(35, min(54, (width - CGFloat(list.count - 1) * 10) / CGFloat(list.count)))
    // Give the placeholder and native strip identical vertical proposals.
    let stripHeight = max(44, thumb / 0.75) + 14
    return VStack(spacing: horizontal ? 6 : 16) {
      ZStack(alignment: .bottomTrailing) {
        // Commit the photo destination in the first layout. The travelling
        // image already covers it. Let the native pager and its neighbours
        // mount after the flight has started, well before it hands off.
        PhotoPager {
          TabView(selection: $selected) {
            ForEach(list.indices, id: \.self) { i in
              let shot = list[i]
              Shot(shot.path, macro: shot.macro)
                .contentShape(Rectangle())
                .onTapGesture {
                  withAnimation(reduce ? nil : .smooth(duration: 0.36)) {
                    selected = (i + 1) % list.count
                  }
                }.accessibilityAddTraits(.isButton).accessibilityLabel(shot.caption).tag(i)
            }
          }.tabViewStyle(.page(indexDisplayMode: .never))
        }
          .frame(width: width, height: width / 0.75)
          .modifier(AlbumSource(path: Album.galleryID, namespace: lightbox))
          .background(AlbumAnchor(visit: visit, path: item.path, macro: item.macro))
          .modifier(AlbumHandoff(zoom: false))
        Button {
          photos.open(Album(items: list, start: selected, isGallery: true))
        } label: {
          RoundIcon(symbol: "arrow.up.left.and.arrow.down.right", size: 44)
        }.buttonStyle(PhotoPress()).padding(14).accessibilityLabel(studio.t("zoom"))
          .modifier(AlbumHandoff(zoom: true))
      }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .modifier(ArticleInteraction())
      // Reserve the entire strip before mounting thumbnail image tasks.
      DelayedStrip(gate: gates[Stage.thumbnails.rawValue], height: stripHeight) {
        ScrollViewReader { proxy in
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: thumb < 44 ? 2 : 10) {
              ForEach(list.indices, id: \.self) { i in
                Button {
                  withAnimation(reduce ? nil : .easeInOut(duration: 0.24)) { selected = i }
                } label: {
                  Shot(list[i].path, size: list[i].macro ? 500 : 200, macro: list[i].macro)
                    .frame(width: thumb, height: thumb / 0.75)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay {
                      if selected == i {
                        RoundedRectangle(cornerRadius: 12).inset(by: -3).stroke(
                          Tone.gold, lineWidth: 3
                        )
                        .matchedGeometryEffect(id: "thumbnail", in: selection)
                      }
                    }
                    .offset(y: selected == i ? -2 : 0)
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }.accessibilityLabel(list[i].caption).accessibilityAddTraits(
                  selected == i ? .isSelected : []
                ).id(i)
              }
            }.padding(.vertical, 7).padding(.horizontal, 5)
              .frame(minWidth: width)
          }.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onChange(of: width) { _, _ in proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { _, i in
              withAnimation(reduce ? nil : .smooth(duration: 0.28)) {
                proxy.scrollTo(i, anchor: .center)
              }
            }
        }.frame(height: stripHeight)
          .animation(reduce ? nil : .spring(duration: 0.34, bounce: 0.13), value: selected)
          .modifier(Reveal(entrance: entrance, delay: 0.16))
          .modifier(SectionEntrance())
      }
    }.frame(width: width)
  }
  var letter: some View {
    Button { writing = true } label: {
      letterFace
        .modifier(AlbumSource(path: "letter-" + p.sku, namespace: lightbox))
    }.buttonStyle(TouchStyle())
      .accessibilityHint(studio.wording("翻面写赠言", "Turn over to write a note", "Gira per scrivere un messaggio"))
  }
  private var letterFace: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack(spacing: 10) {
        VStack(alignment: .leading, spacing: 10) {
          localized({ $0.t("meaning") }).font(.caption.weight(.semibold))
          localized({ p.copy($0.lang).symbolism }).font(Tone.title(32)).minimumScaleFactor(0.65).lineLimit(1)
          localized({ p.copy($0.lang).flowerMessage }).font(Tone.title(18)).lineSpacing(5).fixedSize(
            horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
        Shot("leaf-" + p.sku + ".png", size: 580, fill: false).aspectRatio(
          160.0 / 204, contentMode: .fit
        )
        .frame(minWidth: 72, idealWidth: 112, maxWidth: 145, maxHeight: 175)
        .modifier(LeafEntrance(entrance: entrance))
      }
      Divider()
      recordRow({ p.copy($0.lang).dedication }, systemImage: "envelope").font(.subheadline)
      HStack(spacing: 8) {
        Image(systemName: "square.and.pencil")
        localized({ $0.wording("制作花语卡片", "Create a flower card", "Crea un biglietto") })
        Spacer()
        Image(systemName: "arrow.up.right")
      }.font(.subheadline.weight(.semibold))
    }.padding(25).background(Tone.card, in: RoundedRectangle(cornerRadius: 20))
      .multilineTextAlignment(.leading).contentShape(Rectangle())
      .overlay(
        RoundedRectangle(cornerRadius: 13).inset(by: 9).stroke(
          Tone.ink.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
  }
  func strip(_ items: [AlbumItem]) -> some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: min(3, max(1, items.count))), spacing: 9) {
      ForEach(items.indices, id: \.self) { i in
        Button {
          photos.open(Album(items: items, start: i))
        } label: {
          Shot(items[i].path, size: 880).aspectRatio(items[i].path.hasPrefix("plants/") ? 4000.0 / 5334 : 0.77, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .modifier(AlbumSource(path: items[i].path, namespace: lightbox))
            .overlay(alignment: .bottomTrailing) {
              Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.caption).foregroundStyle(.white).padding(9)
                .background(.black.opacity(0.4), in: Circle()).padding(7)
            }
        }.buttonStyle(PhotoPress()).accessibilityLabel(items[i].caption)
      }
    }
  }
  var botany: some View {
    VStack(alignment: .leading, spacing: 16) {
      Divider().padding(.vertical, 6)
      localized({ $0.t("real") }).font(Tone.title(29))
      localized({ p.scientificName + " · " + $0.text(p.common) }).font(.headline.italic())
      // The title is the chapter anchor. Insert the notes and photos below
      // it on separate frames, never measure the entire field guide at once.
      if let guide = BotanicalGuide.guides[p.sku] {
        SectionBody(gate: gates[Stage.observations.rawValue]) {
          AnyView(BotanicalNotes(plant: p, guide: guide, lightbox: lightbox, openPhoto: { i in
            photos.open(Album(items: nature, start: i, fromNote: true))
          }, tab: $leafNote).modifier(SectionEntrance()))
        }
      }
      SectionBody(gate: gates[Stage.fieldPhotos.rawValue]) {
        AnyView(strip(nature).modifier(SectionEntrance()))
      }
    }
  }
  private var botanicalFacts: some View {
    VStack(alignment: .leading, spacing: 16) {
      paragraph({ $0.text(p.botanicalDescription) })
      VStack(alignment: .leading, spacing: 6) {
        localized({ $0.t("closer") }).font(.headline)
        paragraph({ p.copy($0.lang).fieldNote })
      }.padding(.leading, 16).overlay(alignment: .leading) {
        Rectangle().fill(Tone.gold).frame(width: 3)
      }
      fact("taxon") { _ in p.genus + " · " + p.family }
      fact("region") { $0.text(p.origin) }
      if let field = FieldStudy.studies[p.sku] {
        HabitatNote(plant: p, field: field)
      }
      fact("care") { $0.text(p.careInformation) }
      if let url = URL(string: p.source) {
        Link(destination: url) { localized({ $0.t("source") + " ↗" }) }.font(
          .subheadline.weight(.semibold))
      }
    }
  }
  func fact(_ key: String, _ value: (MenuCopy) -> String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      localized({ $0.t(key) }).font(.caption.bold()).opacity(0.72)
      paragraph(value)
    }
  }
  private func kit(_ words: MenuCopy) -> String {
    let n = p.leafCount
    switch words.lang {
    case "zh": return "1 个花盆 · \(n) 根磁吸花杆 · \(n) 片绣叶 · 1 包铺面石"
    case "it":
      return "1 vaso · \(n) steli magnetici · \(n) foglie ricamate · 1 sacchetto di sassolini"
    default: return "1 pot · \(n) magnetic stems · \(n) embroidered leaves · 1 bag of pebbles"
    }
  }
  private var record: some View {
    DetailFold(expanded: $showRecord) {
      VStack(alignment: .leading, spacing: 12) {
        recordRow({ $0.t(p.collection) + " · " + $0.text(p.motif) }, systemImage: "leaf")
        ForEach(MaterialPage.allCases) { page in
          Button { materials = page } label: {
            HStack(spacing: 10) {
              Image(systemName: page.symbol).frame(width: 20)
              VStack(alignment: .leading, spacing: 3) {
                localized({ $0.text(page.label) }).font(.subheadline.weight(.semibold))
                if page == .colours {
                  localized { words in p.palette.map { words.text($0.name) }.joined(separator: " · ") }
                    .font(.caption).opacity(0.82)
                } else if p.hasManualSize {
                  localized { $0.t("sizeCM") }.font(.caption).opacity(0.82)
                }
              }
              Spacer(minLength: 0)
              Image(systemName: "chevron.right").font(.caption.weight(.medium))
            }.multilineTextAlignment(.leading).padding(.horizontal, 12).padding(.vertical, 8)
              .frame(minHeight: 46).background(Tone.paper.opacity(0.82), in: RoundedRectangle(cornerRadius: 12))
          }.buttonStyle(TouchStyle())
        }
        recordRow(kit, systemImage: "shippingbox")
        if let traits = PieceTraits.pieces[p.sku] {
          Divider()
          Label {
            localized({ $0.wording("辨认线索", "How to recognise it", "Come riconoscerla") })
          } icon: { Image(systemName: "viewfinder") }
            .font(.subheadline.weight(.semibold))
          FieldText(passages: [traits.cue], selection: 0)
          TraitLinks(group: .form, tags: traits.forms.map(PieceTag.form)) { feature = $0 }
          if let guide = PairGuide.suggestions[p.sku],
             let peer = studio.plants.first(where: { $0.sku == guide.other }) {
            Button {
              readingPair = PairedReading(p.sku, among: studio.plants.map(\.sku))
            } label: {
              HStack(spacing: 10) {
                Shot(peer.foliage, size: 200, fill: false)
                  .frame(width: 42, height: 56).clipShape(RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 4) {
                  localized({ $0.wording("相近款对读", "Compare a similar piece", "Confronta un’opera simile") })
                    .font(.subheadline.weight(.semibold))
                  localized({ $0.text(guide.tag.label) + "  ·  " + peer.copy($0.lang).name })
                    .font(.caption).opacity(0.8)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.medium))
              }.padding(10).background(Tone.paper.opacity(0.82), in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(TouchStyle())
          }
        }
        StitchTags(sku: p.sku) { atlas = $0 }
      }.font(.subheadline).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
    } heading: {
      HStack(spacing: 10) {
        localized({ $0.t("record") }).font(.headline)
        Spacer(minLength: 0)
        localized({ $0.t(p.leafCount == 2 ? "pair" : "triple") }).font(.subheadline)
        HStack(spacing: -4) {
          ForEach(p.palette, id: \.rgb) { shade in
            Circle().fill(Color(uiColor: shade.uiColor)).frame(width: 21, height: 21)
              .overlay(Circle().stroke(Tone.paper, lineWidth: 1.5))
          }
        }.accessibilityHidden(true)
      }.padding(.trailing, 4).frame(minHeight: 44)
    }.tint(studio.detailInk).padding(.horizontal, 15).padding(.vertical, 3)
      .background(studio.detailInk.opacity(0.085), in: RoundedRectangle(cornerRadius: 15))
  }
  var making: some View {
    VStack(alignment: .leading, spacing: 16) {
      Divider().padding(.vertical, 6)
      localized({ $0.t("story") }).font(Tone.title(29))
      paragraph({ p.copy($0.lang).designStory })
      if let field = FieldStudy.studies[p.sku], let i = field.photoIndex(in: p),
         let site = StitchTour.tours[p.sku]?[field.stop] {
        FieldSpread(plant: p, field: field, site: site, photo: i, lightbox: lightbox, detailed: $fieldDetail,
                    openPhoto: { photos.open(Album(items: nature, start: $0, fromField: true)) },
                    inspect: { studyRoute = $0 })
      }
      localized({ $0.t("stitch") }).font(.headline)
      paragraph({ $0.t("craft") })
      if let traits = PieceTraits.pieces[p.sku] {
        TraitLinks(group: .thread, tags: traits.threads.map(PieceTag.thread)) { feature = $0 }
      }
      localized({ $0.t("sound") }).font(Tone.title(17)).lineSpacing(5)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 16).overlay(alignment: .leading) {
          Rectangle().fill(Tone.gold).frame(width: 3)
        }
    }
  }
  private var assembly: some View {
    VStack(alignment: .leading, spacing: 16) {
      Divider().padding(.vertical, 6)
      localized({ $0.t("collect") }).font(Tone.title(29))
      HStack(spacing: 12) {
        ForEach(["white", "black"], id: \.self) { c in
          Shot(p.planter(c), size: 600, fill: false)
            .aspectRatio(0.75, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .accessibilityLabel(planterLabel(c))
        }
      }
      Button { composing = true } label: {
        HStack {
          Image(systemName: "leaf")
          localized({ $0.wording("搭配你的植物", "Create your Tatata", "Crea la tua Tatata") })
          Spacer()
          Image(systemName: "arrow.up.right")
        }.font(.headline).padding(.horizontal, 18).frame(minHeight: 52)
          .foregroundStyle(Tone.ink).background(Tone.gold, in: Capsule())
          .modifier(AlbumSource(path: "mix-" + p.sku, namespace: lightbox))
      }
      DetailFold(expanded: $showAssembly) {
        VStack(alignment: .leading, spacing: 14) {
          ForEach(Array(["adjust", "attach", "finishPot"].enumerated()), id: \.offset) { i, key in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
              Text("0\(i+1)").monospacedDigit().font(.caption.bold())
              paragraph({ $0.t(key) })
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14)
      } heading: {
        localized({ $0.t("assembly") })
      }.tint(studio.detailInk).font(.headline).frame(minHeight: 44)
      paragraph({ $0.t("club") })
      if let url = URL(string: p.productUrl) {
        Link(destination: url) { localized({ $0.t("visit") + " ↗" }) }.font(.headline).padding(
          .horizontal, 22
        )
        .foregroundStyle(Tone.ink).padding(.vertical, 16).background(Tone.gold, in: Capsule())
      }
    }
  }
  private func planterLabel(_ color: String) -> String {
    let white = color == "white"
    switch studio.lang {
    case "zh": return (white ? "白石盆" : "黑石盆") + "，\(p.leafCount) 根支柱"
    case "it": return (white ? "Vaso bianco" : "Vaso nero") + ", \(p.leafCount) supporti"
    default: return (white ? "White pot" : "Black pot") + ", \(p.leafCount) supports"
    }
  }
}
// Keep the reference image and copy anchored while the language or tab
// changes. Use the existing photo reader for its full tile pyramid.
struct BotanicalNotes: View {
  let plant: Plant
  let guide: BotanicalGuide
  let lightbox: Namespace.ID
  let openPhoto: (Int) -> Void
  @Binding var tab: Int
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce

  private var labels: [String] {
    [studio.wording("叶形", "Shape", "Forma"), studio.wording("纹理", "Pattern", "Disegno"),
     studio.wording("生长", "Growth", "Crescita")]
  }
  private var phase: Double { studio.letterPhase }
  private var entry: BotanicalGuide.Note { guide.notes[tab] }
  private func changing(_ value: String) -> some View {
    Text(verbatim: value).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private var words: some View {
    // All translations reserve their own line breaks at the actual width.
    ZStack(alignment: .topLeading) {
      ForEach(guide.notes.indices, id: \.self) { i in
        ForEach(["zh", "en", "it"], id: \.self) { language in
          Text(verbatim: guide.notes[i].body[language] ?? "").hidden()
        }
      }
    }
      .overlay(alignment: .topLeading) {
        Text(verbatim: studio.text(entry.body)).translating(phase)
          .id(tab).transition(.opacity)
      }
      .lineSpacing(4).font(.system(size: 16)).fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .ignore).accessibilityLabel(studio.text(entry.body))
  }
  private func image(_ i: Int, width: CGFloat) -> some View {
    let path = plant.botanicalPhotos[i].path
    return Button { openPhoto(i) } label: {
      ZStack {
        Shot(path, size: 880).id(path).transition(.opacity)
      }.frame(width: width, height: width * 4 / 3)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .modifier(AlbumSource(path: "note-" + path, namespace: lightbox))
        .overlay(alignment: .bottomTrailing) {
          Image(systemName: "arrow.up.left.and.arrow.down.right").font(.caption.bold())
            .frame(width: 26, height: 26).background(Tone.paper.opacity(0.92), in: Circle()).padding(6)
        }
    }.buttonStyle(PhotoPress())
      .accessibilityLabel(studio.wording("放大实拍", "Enlarge photo", "Ingrandisci la foto") + " " + entry.photo)
  }
  private var scope: String {
    if tab < 2 { return studio.wording("实拍观察", "In the photo", "Nella foto") }
    if guide.species { return studio.wording("物种特性", "Species", "Specie") }
    return studio.wording("属级特性", "Genus", "Genere")
  }
  private var reference: some View {
    let source = guide.reference ?? plant.source
    let provider = source.contains("wisc.edu") ? "UW–Madison" :
      source.contains("ufl.edu") ? "UF/IFAS" : source.contains("rhs.org") ? "RHS" : "NC State"
    return HStack(spacing: 6) {
      changing(scope).font(.caption.weight(.medium))
      if tab == 2, let url = URL(string: source) {
        Text(verbatim: guide.species ? plant.scientificName : plant.genus)
          .italic().lineLimit(1).minimumScaleFactor(0.68)
        Spacer(minLength: 0)
        Link(destination: url) {
          HStack(spacing: 3) {
            Text(verbatim: provider)
            Image(systemName: "arrow.up.right")
          }.frame(minHeight: 44)
        }.accessibilityLabel(studio.t("source") + " " + provider)
      } else {
        Text(verbatim: "·  " + plant.sku + "  /  " + entry.photo).monospacedDigit()
        Spacer(minLength: 0)
        if let i = guide.photoIndex(tab, for: plant) {
          Button { openPhoto(i) } label: {
            changing(studio.wording("查看实拍", "Open photo", "Apri foto"))
              .fontWeight(.semibold).frame(minHeight: 44)
          }
        }
      }
    }.font(.caption).frame(height: 44).opacity(0.85)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Image(systemName: "leaf")
        changing(studio.wording("读叶笔记", "Leaf notes", "Note sulla foglia"))
          .font(.headline).accessibilityAddTraits(.isHeader)
      }
      ChoiceRail(labels: labels, selected: tab, phase: phase) { value in
        withAnimation(reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.36)) { tab = value }
      }
      if let i = guide.photoIndex(tab, for: plant) {
        HStack(alignment: .top, spacing: 12) {
          image(i, width: 86)
          words
        }
      }
      reference
    }.padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 2)
      .background(studio.detailInk.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
      .tint(studio.detailInk)
      .animation(reduce ? .easeOut(duration: 0.16) : Tone.resize, value: studio.lang)
  }
}

// Each route keeps a separate transition anchor. The same embroidery can
// already be visible in the study link, the overview and the locator.
enum StudyRoute: String, Identifiable {
  case original, design, locator, stitches
  var id: String { rawValue }
  func source(_ plant: Plant) -> String {
    self == .original ? plant.foliage : "study-\(rawValue)-\(plant.sku)"
  }
}

struct HabitatNote: View {
  let plant: Plant
  let field: FieldStudy
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce

  var body: some View {
    let species = BotanicalGuide.guides[plant.sku]?.species == true
    let scope = species ? studio.wording("物种", "Species", "Specie") : studio.wording("属", "Genus", "Genere")
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 7) {
        Image(systemName: "mountain.2").font(.subheadline)
        Text(studio.wording("原生环境", "Native habitat", "Habitat naturale"))
          .translating(studio.letterPhase).font(.headline).accessibilityAddTraits(.isHeader)
          .lineLimit(1).minimumScaleFactor(0.75)
      }
      FieldText(passages: [field.habitat], selection: 0)
      HStack(spacing: 6) {
        Text(scope).translating(studio.letterPhase)
        Text(verbatim: species ? plant.scientificName : plant.genus).italic()
        Spacer(minLength: 0)
        if let url = URL(string: field.source.link) {
          Link(destination: url) {
            HStack(spacing: 4) {
              Text(verbatim: field.source.provider)
              Image(systemName: "arrow.up.right")
            }.frame(minHeight: 44)
          }.accessibilityLabel(studio.t("source") + " " + field.source.provider)
        }
      }.font(.caption).lineLimit(1).minimumScaleFactor(0.72).opacity(0.84)
    }
    .tint(studio.detailInk)
    .animation(reduce ? .easeOut(duration: 0.16) : Tone.resize, value: studio.lang)
  }
}

private struct FieldText: View {
  let passages: [Translation]
  let selection: Int
  @EnvironmentObject private var studio: Studio
  private func passage(_ words: String, _ language: String) -> some View {
    Text(verbatim: words).font(.system(size: language == "zh" ? 17 : 16))
      .lineSpacing(language == "zh" ? 6 : 5)
  }
  var body: some View {
    let text = studio.text(passages[selection])
    ZStack(alignment: .topLeading) {
      ForEach(passages.indices, id: \.self) { i in
        ForEach(["zh", "en", "it"], id: \.self) { lang in
          passage(passages[i][lang] ?? "", lang).hidden()
        }
      }
    }
    .overlay(alignment: .leading) {
      passage(text, studio.lang).translating(studio.letterPhase)
        .id(selection).transition(.opacity)
    }
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .ignore).accessibilityLabel(text)
  }
}

struct FieldSpread: View {
  let plant: Plant
  let field: FieldStudy
  let site: StitchSite
  let photo: Int
  let lightbox: Namespace.ID
  @Binding var detailed: Bool
  let openPhoto: (Int) -> Void
  let inspect: (StudyRoute) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce

  private var phase: Double { studio.letterPhase }
  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.38) }
  private var title: String { studio.wording("从叶到绣", "From leaf to thread", "Dalla foglia al ricamo") }
  private var labels: [String] {
    [studio.wording("设计对照", "Design", "Disegno"), studio.wording("工艺细读", "Stitches", "Punti")]
  }
  private var stopName: String {
    switch field.stop {
    case .direction: return studio.wording("走线", "Direction", "Direzione")
    case .colour: return studio.wording("配色", "Colour", "Colore")
    case .border: return studio.wording("包边", "Edging", "Bordatura")
    }
  }
  private func photograph(_ left: Bool) -> some View {
    let isReference = left && !detailed
    let isDetail = !left && detailed
    let route: StudyRoute = isDetail ? .stitches : (left ? .locator : .design)
    let path = isReference ? plant.botanicalPhotos[photo].path : plant.foliage
    let anchor = isReference ? "field-" + path : route.source(plant)
    let label = isReference ? studio.wording("实拍", "Photo", "Foto") + " " + field.photo
      : isDetail ? stopName + " · 5.8×" : studio.wording("绣叶全貌", "Embroidery", "Ricamo")
    return Button {
      if isReference { openPhoto(photo) } else { inspect(route) }
    } label: {
      VStack(spacing: 0) {
        GeometryReader { area in
          ZStack {
            if isDetail {
              closeup(area.size).transition(.opacity)
            } else {
              Shot(path, size: 880, fill: false).id(path).transition(.opacity)
              if detailed {
                let frame = FieldStudy.window(site, in: area.size)
                RoundedRectangle(cornerRadius: 3)
                  .strokeBorder(.white, lineWidth: 1.6)
                  .background(Tone.gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 3))
                  .shadow(color: Tone.ink, radius: 2)
                  .frame(width: frame.width, height: frame.height)
                  .position(x: frame.midX, y: frame.midY).transition(.opacity)
              }
            }
          }.frame(width: area.size.width, height: area.size.height)
        }.aspectRatio(0.75, contentMode: .fit)
          .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
          .modifier(AlbumSource(path: anchor, namespace: lightbox))
        HStack(spacing: 4) {
          Text(verbatim: label).translating(phase).lineLimit(1).minimumScaleFactor(0.7)
            .id(detailed).transition(.opacity)
          Image(systemName: "arrow.up.left.and.arrow.down.right").font(.caption2)
        }.font(.caption.weight(.medium)).frame(height: 36)
      }.contentShape(Rectangle())
    }.buttonStyle(PhotoPress())
      .accessibilityLabel(label)
      .accessibilityHint(isReference ? studio.wording("查看实拍", "Open photo", "Apri foto") : studio.studyTitle)
  }
  private func closeup(_ size: CGSize) -> some View {
    let shift = site.offset(in: size)
    return ZStack {
      Shot(plant.foliage, size: 1920)
      MagnifiedDetail(path: plant.foliage, size: size, zoom: StitchSite.zoom, shift: shift)
        .allowsHitTesting(false)
    }.scaleEffect(StitchSite.zoom).offset(shift)
  }
  func select(_ index: Int) {
    withAnimation(motion) { detailed = index == 1 }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 7) {
        Image(systemName: "square.split.2x1")
        Text(title).translating(phase).font(.headline).accessibilityAddTraits(.isHeader)
          .lineLimit(1).minimumScaleFactor(0.75)
        Spacer(minLength: 0)
        Text(verbatim: plant.sku).font(.caption.monospaced()).opacity(0.68)
      }
      ChoiceRail(labels: labels, selected: detailed ? 1 : 0, phase: phase, select: select)
      HStack(alignment: .top, spacing: 10) {
        photograph(true)
        photograph(false)
      }.frame(maxWidth: 404).frame(maxWidth: .infinity)
      FieldText(passages: [field.design, field.craft], selection: detailed ? 1 : 0)
    }
    .padding(15)
    .background(studio.detailInk.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    .animation(reduce ? .easeOut(duration: 0.16) : Tone.resize, value: studio.lang)
  }
}

// Keep rows alive only through the expansion and collapse animation.
private struct FoldReveal: ViewModifier, Animatable {
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }
  func body(content: Content) -> some View {
    FoldHeight(progress: progress) { content }.clipped().opacity(progress)
  }
}
private struct FoldHeight: Layout {
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let rows = subviews.first else { return .zero }
    let size = rows.sizeThatFits(.init(width: proposal.width, height: nil))
    return CGSize(width: size.width, height: size.height * max(0, min(1, progress)))
  }
  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews.first?.place(
      at: bounds.origin, anchor: .topLeading,
      proposal: .init(width: bounds.width, height: nil))
  }
}

private struct DetailFold<Rows: View, Heading: View>: View {
  @Binding var expanded: Bool
  @ViewBuilder let rows: () -> Rows
  @ViewBuilder let heading: () -> Heading
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    VStack(spacing: 0) {
      Button {
        withAnimation(reduce ? nil : .spring(duration: expanded ? 0.39 : 0.51, bounce: 0.08)) {
          expanded.toggle()
        }
      } label: {
        HStack(spacing: 8) {
          heading().frame(maxWidth: .infinity, alignment: .leading)
          Image(systemName: "chevron.right").font(.subheadline.bold())
            .rotationEffect(.degrees(expanded ? 90 : 0))
            .frame(width: 20).accessibilityHidden(true)
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain)
        .accessibilityValue(
          studio.text(
            expanded
              ? ["zh": "已展开", "en": "Expanded", "it": "Aperto"]
              : ["zh": "已收起", "en": "Collapsed", "it": "Chiuso"]))
      if expanded {
        rows().fixedSize(horizontal: false, vertical: true)
          .transition(.modifier(active: FoldReveal(progress:0), identity: FoldReveal(progress:1)))
      }
    }
  }
}

// Keep presentation changes out of the article and its thumbnail grids.
// The same source stays mounted during interactive dismissal and cancellation.
@MainActor @Observable private final class AlbumPresentation {
  var album: Album?
  func open(_ next: Album) {
    guard album == nil, next.items.indices.contains(next.start) else { return }
    album = next
  }
}

private struct DetailAlbumPresenter: ViewModifier {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Bindable var session: AlbumPresentation
  @Binding var selected: Int
  let lightbox: Namespace.ID

  func body(content: Content) -> some View {
    content.fullScreenCover(item: $session.album) { a in
      let reader = PhotoReader(a) { page in
        // Commit the new source while the detail is covered, without a second
        // pager animation competing with the reader's return.
        if a.isGallery, selected != page {
          var transaction = Transaction()
          transaction.disablesAnimations = true
          withTransaction(transaction) { selected = page }
        }
      }.environmentObject(studio)
      if #available(iOS 18.0, macCatalyst 18.0, *), !reduce {
        reader.navigationTransition(.zoom(sourceID: a.sourceID, in: lightbox))
      } else {
        reader
      }
    }
  }
}

// A scale spring on release moves the zoom's source while UIKit is measuring it.
private struct PhotoPress: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.contentShape(Rectangle())
      .opacity(configuration.isPressed ? 0.91 : 1)
      .animation(.easeOut(duration: 0.09), value: configuration.isPressed)
  }
}

// Local replay only. Exercise the same presentation, paging and close actions
// as the detail screen. Timings are app callbacks, not physical touch latency.
@MainActor final class PhotoReplay {
  static var current: PhotoReplay?
  var open: ((String) -> Void)?
  var close: (() -> Void)?
  var turn: (() -> Void)?
  var selection: (() -> Int)?
  var target = ""
  weak var frame: ZoomPhoto.Canvas?

  static func run(_ studio: Studio, root: UIViewController) async throws {
    let test = PhotoReplay()
    current = test
    defer {
      current = nil
      test.open = nil
      test.selection = nil
      test.close = nil
      test.turn = nil
    }
    studio.navigate(.detail)
    try await Task.sleep(for: .milliseconds(1550))
    guard studio.screen == .detail, test.open != nil else { return }
    for mode in ["first", "early", "page", "zoom", "nature"] {
      if mode == "nature" {
        test.open?("scroll")
        try await Task.sleep(for: .milliseconds(960))
      }
      test.frame = nil
      test.close = nil
      let start = CACurrentMediaTime()
      PageSample.shared.begin("open-" + mode)
      test.open?(mode)
      for _ in 0..<140 {
        if test.close != nil, test.frame?.window != nil { break }
        try await Task.sleep(for: .milliseconds(10))
      }
      guard let close = test.close, let frame = test.frame, frame.window != nil,
            let host = root.presentedViewController else { return }
      let display = Int((CACurrentMediaTime() - start) * 1000)
      try await Task.sleep(for: .milliseconds(mode == "early" ? 100 : 690))
      PageSample.shared.end()
      if mode == "page" {
        test.turn?()
        try await Task.sleep(for: .milliseconds(690))
        guard test.selection?() == 1, test.frame !== frame else { return }
      }
      if mode == "zoom" {
        frame.setZoomScale(2.5, animated: true)
        try await Task.sleep(for: .milliseconds(640))
        guard frame.zoomScale > 2.4 else { return }
      }
      let end = CACurrentMediaTime()
      PageSample.shared.begin("close-" + mode)
      close()
      var response = -1
      for _ in 0..<170 {
        if response < 0 && (host.isBeingDismissed || root.presentedViewController == nil) {
          response = Int((CACurrentMediaTime() - end) * 1000)
        }
        if root.presentedViewController == nil { break }
        try await Task.sleep(for: .milliseconds(10))
      }
      PageSample.shared.end()
      guard root.presentedViewController == nil, test.selection?() == (["first", "early"].contains(mode) ? 0 : 1)
      else { print("PhotoReplay incomplete", mode); fflush(stdout); return }
      print("PhotoReplay", mode, "visible", display, "dismiss", response, "returned",
            Int((CACurrentMediaTime() - end) * 1000))
      fflush(stdout)
      try await Task.sleep(for: .milliseconds(350))
    }
    studio.navigate(.home)
    try await Task.sleep(for: .milliseconds(1900))
    guard studio.screen == .home else { return }
    print("PhotoReplay complete"); fflush(stdout)
  }
}

struct PhotoReader: View {
  @Environment(\.dismiss) private var dismiss
  private func close() {
    // Let the system reverse its own interactive zoom in this event.
    dismiss()
  }
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) var reduce
  let album: Album
  @State private var index: Int
  private let pageChanged: (Int) -> Void
  init(_ a: Album, pageChanged: @escaping (Int) -> Void) {
    self.pageChanged = pageChanged
    album = a
    _index = State(initialValue: a.start)
  }
  func turn(_ n: Int) {
    withAnimation(reduce ? nil : .smooth(duration: 0.34)) {
      index = wrap(index + n, album.items.count)
    }
  }
  var body: some View {
    GeometryReader { geo in
      reader(top: PageHeader(geo.size).top(studio.immersive, normal: 10, control: 48))
    }
    .onAppear {
      if let test = PhotoReplay.current {
        test.close = { close() }
        test.turn = { turn(1) }
      }
    }
    .onChange(of: index) { _, page in
      pageChanged(page)
      PhotoReplay.current?.target = album.items[page].path
    }
    .accessibilityAction(.escape) { close() }
    .pageOrigin(studio.immersive)
    .statusBarHidden(studio.immersive)
    .persistentSystemOverlays(studio.immersive ? .hidden : .automatic)
  }
  private func reader(top: CGFloat) -> some View {
    let item = album.items[index]
    return VStack(spacing: 8) {
      HStack {
        Text(String(format: "%02d / %02d", index + 1, album.items.count)).monospacedDigit()
          .contentTransition(.numericText(value: Double(index)))
          .foregroundStyle(Tone.gold)
        Spacer()
        Button {
          close()
        } label: {
          Image(systemName: "xmark").frame(width: 48, height: 48)
        }.buttonStyle(PhotoPress()).accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      }
      TabView(selection: $index) {
        ForEach(album.items.indices, id: \.self) { i in
          ZoomPhoto(item: album.items[i], active: index == i)
            .accessibilityLabel(album.items[i].caption).tag(i)
        }
      }.tabViewStyle(.page(indexDisplayMode: .never))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      HStack {
        Button {
          turn(-1)
        } label: {
          Image(systemName: "arrow.left").frame(width: 52, height: 52)
        }.accessibilityLabel(studio.t("left")).keyboardShortcut(.leftArrow, modifiers: [])
        Spacer()
        VStack(spacing: 6) {
          Text(item.caption).font(.subheadline)
        }.multilineTextAlignment(.center)
          .id(index).transition(.opacity)
        Spacer()
        Button {
          turn(1)
        } label: {
          Image(systemName: "arrow.right").frame(width: 52, height: 52)
        }.accessibilityLabel(studio.t("right")).keyboardShortcut(.rightArrow, modifiers: [])
      }.animation(reduce ? nil : .easeOut(duration: 0.22), value: index)
    }.padding(.horizontal, 18).padding(.top, top).padding(.bottom, 10)
      .background(Color(red: 0.06, green: 0.15, blue: 0.11).ignoresSafeArea())
      .foregroundStyle(Tone.paper).tint(Tone.gold).buttonStyle(TouchStyle())
  }
}

// Let UIKit track fingers and decelerate the photo. The parent pager handles
// horizontal travel at the base scale, including when a trackpad is connected.
struct ZoomPhoto: UIViewRepresentable {
  let item: AlbumItem
  let active: Bool
  final class Canvas: UIScrollView, UIScrollViewDelegate {
    private let photo = UIImageView()
    private let details = DetailTiles()
    private var lastSize = CGSize.zero
    private var request: Task<Void, Never>?
    private var source = ""
    private var initial: CGFloat = 1
    private var macro = false
    private var pageActive = false
    override init(frame: CGRect) {
      super.init(frame: frame)
      delegate = self
      contentInsetAdjustmentBehavior = .never
      showsVerticalScrollIndicator = false
      showsHorizontalScrollIndicator = false
      bouncesZoom = true
      decelerationRate = .fast
      photo.contentMode = .scaleAspectFit
      photo.addSubview(details)
      addSubview(photo)
      let gesture = UITapGestureRecognizer(target: self, action: #selector(zoomHere(_:)))
      gesture.numberOfTapsRequired = 2
      addGestureRecognizer(gesture)
    }
    required init?(coder: NSCoder) { fatalError() }
    func configure(_ item: AlbumItem, active: Bool) {
      defer {
        pageActive = active
        if active { setNeedsLayout() } else { details.clear() }
      }
      let changed = source != item.path || item.macro != macro
      if changed {
        request?.cancel()
        details.clear()
        source = item.path
        macro = item.macro
        lastSize = .zero
        // A botanical tile already owns an 880 px image. Put it in the
        // scroll view synchronously so the first zoom frame has a picture.
        let full = Resources.cached(item.path, 1920)
        photo.image = full ?? Self.preview(item.path)
        sharp = full != nil
        setNeedsLayout()
      } else if pageActive && !active && lastSize != .zero {
        resetZoom()
      }
      if !sharp && (changed || (active && !pageActive)) {
        request?.cancel()
        request = Task { [weak self] in
          // Yield the two decoder slots to the tapped page first. A swipe
          // promotes the new current page immediately, even during entry.
          if !active {
            do { try await Task.sleep(for: .milliseconds(260)) } catch { return }
          }
          guard !Task.isCancelled,
                let decoded = await Resources.load(item.path, 1920, retainPreview: false),
                !Task.isCancelled, let self, self.source == item.path, self.macro == item.macro else { return }
          self.sharp = true
          if self.photo.image == nil { self.lastSize = .zero }
          // Preserve the live pinch scale and centre as the preview sharpens.
          self.photo.image = decoded
          self.setNeedsLayout()
        }
      }
    }
    private var sharp = false
    private static func preview(_ path: String) -> UIImage? {
      for size in [1440, 880, 500, 200] {
        if let hit = Resources.cached(path, size) { return hit }
      }
      return nil
    }
    override func layoutSubviews() {
      super.layoutSubviews()
      defer { updateTiles() }
      guard let image = photo.image, bounds.width > 0, bounds.height > 0, bounds.size != lastSize
      else { return }
      // Preserve the inspected point across rotation, split view and caption
      // height changes. A new picture always starts at its intended framing.
      let retainedScale = zoomScale
      let focus =
        lastSize != .zero && pageActive
        ? PhotoViewport.focus(offset: contentOffset, viewport: lastSize, content: contentSize) : nil
      lastSize = bounds.size
      minimumZoomScale = 1
      maximumZoomScale = source.hasSuffix(".jpg") ? 10 : 5
      setZoomScale(1, animated: false)
      let ratio = min(bounds.width / image.size.width, bounds.height / image.size.height)
      let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
      photo.frame = CGRect(origin: .zero, size: size)
      contentSize = size
      initial = macro ? 2.35 : 1
      if let focus {
        setZoomScale(retainedScale, animated: false)
        centerPhoto()
        contentOffset = PhotoViewport.offset(
          focus: focus, viewport: bounds.size, content: contentSize)
      } else {
        resetZoom()
      }
    }
    private func resetZoom() {
      setZoomScale(initial, animated: false)
      centerPhoto()
      contentOffset = CGPoint(
        x: max(0, (contentSize.width - bounds.width) * 0.5),
        y: max(0, (contentSize.height - bounds.height) * 0.34))
    }
    private func centerPhoto() {
      photo.center = CGPoint(
        x: max(bounds.width, contentSize.width) * 0.5,
        y: max(bounds.height, contentSize.height) * 0.5)
    }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { photo }
    private func updateTiles() {
      guard pageActive, photo.image != nil, lastSize != .zero else { return }
      if let test = PhotoReplay.current, test.target == source { test.frame = self }
      details.frame = photo.bounds
      details.show(source, image: photo.bounds, viewport: convert(bounds, to: photo),
                   pixels: photo.bounds.height * zoomScale * traitCollection.displayScale)
    }
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
      centerPhoto()
      setNeedsLayout()
    }
    @objc private func zoomHere(_ g: UITapGestureRecognizer) {
      let animate = !UIAccessibility.isReduceMotionEnabled
      if zoomScale > 1.04 {
        setZoomScale(1, animated: animate)
        return
      }
      let p = g.location(in: photo)
      let size = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
      zoom(
        to: CGRect(
          x: p.x - size.width / 2, y: p.y - size.height / 2, width: size.width, height: size.height),
        animated: animate)
    }
    func stop() {
      pageActive = false
      request?.cancel()
      request = nil
      details.clear()
      photo.image = nil
      sharp = false
      source = ""
      lastSize = .zero
    }
  }
  func makeUIView(context: Context) -> Canvas { Canvas(frame: .zero) }
  func updateUIView(_ uiView: Canvas, context: Context) { uiView.configure(item, active: active) }
  static func dismantleUIView(_ uiView: Canvas, coordinator: ()) { uiView.stop() }
}

struct AlbumSource: ViewModifier {
  let path: String
  let namespace: Namespace.ID
  func body(content: Content) -> some View {
    if #available(iOS 18.0, macCatalyst 18.0, *) {
      content.matchedTransitionSource(id: path, in: namespace)
    } else {
      content
    }
  }
}
// A prepared visit only needs to activate its two markers and its
// entrance. Keep page visibility out of the article and gallery builders.
private struct ArticleAnchor: View {
  let visit: UInt64
  @EnvironmentObject private var studio: Studio
  var body: some View {
    DetailScrollTarget(studio: studio, visit: visit, active: studio.screen == .detail)
  }
}

private struct AlbumAnchor: View {
  let visit: UInt64
  let path: String
  let macro: Bool
  @EnvironmentObject private var studio: Studio
  var body: some View {
    PhotoTarget(studio: studio, visit: visit, active: studio.screen == .detail, path: path, macro: macro)
  }
}

// Fading the newly mounted content does not animate the article's height
// or ask the three language variants to fit every intermediate proposal.
private struct SectionEntrance: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var visible = false
  func body(content: Content) -> some View {
    content.opacity(visible ? 1 : 0)
      .onAppear {
        guard !visible else { return }
        withAnimation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.42)) {
          visible = true
        }
      }
  }
}

private struct VisitEntrance: ViewModifier {
  let visit: UInt64
  let sku: String
  let entrance: DetailEntrance
  @EnvironmentObject private var studio: Studio
  func body(content: Content) -> some View {
    content.onChange(of: studio.screen == .detail, initial: true) { _, visible in
      if visible && studio.detailVisit == visit { entrance.visible = true }
    }
      .task(id: entrance.visible) {
        guard entrance.visible else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        guard studio.screen == .detail, studio.detailVisit == visit else { return }
        await FlowerEditor.prepare(sku)
      }
  }
}

// Publish the entrance only to the elements that actually move.
@MainActor @Observable private final class DetailEntrance {
  var visible = false
}

// A change of photo ownership should not rebuild the album or its thumbnails.
private struct AlbumHandoff: ViewModifier {
  let zoom: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    if zoom {
      content.opacity(studio.flying || (studio.closingDetail && !studio.closingArticle) ? 0 : 1)
        .animation(reduce ? nil : .easeOut(duration: 0.1), value: studio.closingDetail)
    } else {
      content.opacity(studio.flying ? 0 : 1).animation(nil, value: studio.flying)
    }
  }
}

private struct ArticleInteraction: ViewModifier {
  @EnvironmentObject private var studio: Studio
  func body(content: Content) -> some View {
    content.allowsHitTesting(!studio.flying && !studio.closingDetail)
  }
}

private struct LeafEntrance: ViewModifier {
  let entrance: DetailEntrance
  @State private var unfolded = false
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    content
      .rotationEffect(.degrees(unfolded || reduce ? 0 : -13), anchor: .bottom)
      .scaleEffect(unfolded || reduce ? 1 : 0.76, anchor: .bottom)
      .shadow(color: .brown.opacity(0.14), radius: 3, y: 3)
      .onChange(of: entrance.visible, initial: true) { _, visible in
        guard visible else { return }
        withAnimation(reduce ? nil : .spring(duration: 0.85, bounce: 0.26).delay(0.19)) {
          unfolded = true
        }
      }
  }
}

private struct Reveal: ViewModifier {
  @EnvironmentObject private var studio: Studio
  let entrance: DetailEntrance
  let delay: Double
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    let closing = studio.closingDetail && !studio.closingArticle
    let shown = reduce || (entrance.visible && !closing)
    let exit = Animation.easeInOut(duration: 0.27).delay(max(0, 0.24 - delay) * 0.5)
    content.offset(y: closing && !reduce ? 32 : 0)
      .opacity(shown ? 1 : 0)
      .animation(
        reduce ? nil : (closing ? exit : .smooth(duration: 0.41).delay(delay)), value: shown)
  }
}

// Give the content a gentle lead-in before handing the view to the native zoom.
// Each presented reader owns its state, so repeated close events cannot stack.
// The magnet positions are measured in the original 3:4 planter photos.
struct ArrangementArt: View {
  let design: PlantArrangement
  var exporting = false
  var branded = true
  static let thumbnailPixels = 448
  // At 245 pt and 3x, regular leaves need up to 426 px, the long leaf 830.
  // Request the same resolution for preloading, display and prepared prints.
  nonisolated static func resolution(_ path: String, _ pixels: Int) -> Int {
    path.hasPrefix("mix/ANA17-") ? min(2048, pixels * 2) : pixels
  }
  var previewPixels = 780
  var activeSlot: Int? = nil
  var onMove: ((Int, Int) -> Void)? = nil
  var tokens = [0, 1, 2]
  // Keep the decoded texture and its shadow independent of pointer coordinates.
  private struct Texture: View, Equatable {
    let path: String
    let pixels: Int
    let exporting: Bool
    var body: some View {
      if exporting {
        // ImageRenderer supplies the prepared high-resolution cutout synchronously.
        Image(uiImage: Resources.image(path, pixels)).resizable().interpolation(.high).scaledToFit()
      } else {
        Shot(path, size: pixels, fill: false)
      }
    }
  }
  // The product photo already contains the warm paper and the cast shadow.
  // Never apply background tint to the planter or the embroidery.
  private struct Pot: View, Equatable {
    let path: String
    var body: some View {
      Image(uiImage: Resources.image(path, 1000)).resizable()
    }
  }
  private struct Leaf: Identifiable {
    let id: Int
    let index: Int
    let texture: String
  }
  @Observable final class Pointer {
    @ObservationIgnored var replayOrder: [Int]?
    @ObservationIgnored var commits = 0
    var center = CGPoint.zero
  }
  @State private var pointer = Pointer()
  private struct FollowPointer: ViewModifier {
    let pointer: Pointer
    let moving: Bool
    let anchor: CGPoint
    func body(content: Content) -> some View {
      let center = moving ? pointer.center : anchor
      content.position(center)
    }
  }
  private struct Hold {
    let token: Int
    let origin: Int
    let target: Int?
  }
  @State private var held: Hold?
  @State private var raised: Int?
  @State private var stroke = 0
  @GestureState private var touching = false
  private func follow(_ start: CGPoint, _ point: CGPoint, in size: CGSize) {
    guard let i = held?.origin ?? design.target(at: start, in: size),
          design.leaves.indices.contains(i) else { return }
    let anchor = design.magnet(i, in: size)
    let center = CGPoint(x: anchor.x + point.x - start.x, y: anchor.y + point.y - start.y)
    let next = design.target(at: point, in: size, previous: held?.target)
    withTransaction(Transaction(animation: nil)) {
      let token = held?.token ?? pointer.replayOrder?[i] ?? tokens[i]
      if held == nil { stroke += 1; raised = token }
      // Only a new drop zone changes the stack. All other samples move one leaf.
      pointer.center = center
      if held == nil || held?.target != next {
        held = Hold(token: token, origin: i, target: next)
      }
    }
  }
  private func settle(_ point: CGPoint?, in size: CGSize) {
    guard let drag = held else { return }
    let generation = stroke
    let destination = point.flatMap { design.target(at: $0, in: size, previous: drag.target) }
    withAnimation(reduce ? nil : .spring(duration: 0.43, bounce: 0.10), completionCriteria: .removed) {
      held = nil
      if let destination { onMove?(drag.origin, destination) }
    } completion: {
      if stroke == generation { raised = nil }
    }
  }
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let h = geo.size.height
      let leaves = design.textures.enumerated().map { Leaf(id: tokens[$0.offset], index: $0.offset, texture: $0.element) }
      let target = held?.target
      ZStack {
        Pot(path: design.pot).equatable()
          .id(design.pot).transition(.opacity)
        ForEach(leaves.sorted { $0.id < $1.id }) { leaf in
          let i = leaf.index
          let placement = design.placement(i, in: geo.size)
          let center = design.magnet(i, in: geo.size)
          let moving = held?.token == leaf.id
          let receiving = held != nil && !moving && target == i
          Texture(path: leaf.texture, pixels: Self.resolution(leaf.texture, exporting ? 1600 : previewPixels), exporting: exporting).equatable()
            .transition(.opacity)
            .frame(width: placement.frame.width, height: placement.frame.height)
            .rotationEffect(.degrees(placement.degrees))
            // A stable blur kernel lets Core Animation translate the same silhouette.
            .shadow(color: .black.opacity(0.21), radius: w * 0.012, y: w * 0.018)
            .scaleEffect(reduce ? 1 : moving ? 1.055 : receiving ? 0.94 : 1)
            .animation(reduce ? nil : .smooth(duration: 0.19), value: moving)
            .animation(reduce ? nil : .smooth(duration: 0.21), value: receiving)
            .id(leaf.texture).transition(.opacity)
            .offset(placement.offset)
            .modifier(FollowPointer(pointer: pointer, moving: moving, anchor: center))
            .zIndex(raised == leaf.id ? 4 : placement.layer)
        }
        if let activeSlot, onMove != nil {
          ZStack {
            ForEach(design.leaves.indices, id: \.self) { i in
              let selected = (target ?? activeSlot) == i
              Circle().fill(selected ? Tone.gold : Tone.paper.opacity(0.82))
                .frame(width: selected ? 14 : 10, height: selected ? 14 : 10)
                .overlay(Circle().stroke(Tone.ink.opacity(0.85), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.35), radius: 3)
                .position(design.magnet(i, in: geo.size))
            }
          }.frame(width: w, height: h).contentShape(Rectangle()).zIndex(5)
            .animation(reduce ? nil : .spring(duration: 0.28), value: target ?? activeSlot)
            .gesture(DragGesture(minimumDistance: 0)
              .updating($touching) { _, state, _ in state = true }
              .onChanged { follow($0.startLocation, $0.location, in: geo.size) }
              .onEnded { settle($0.location, in: geo.size) })
            .onChange(of: touching) { _, down in
              guard !down, held != nil else { return }
              let generation = stroke
              Task { @MainActor in
                await Task.yield()
                if !touching && stroke == generation { settle(nil, in: geo.size) }
              }
            }
            .onChange(of: geo.size) { _, _ in settle(nil, in: geo.size) }
            .onChange(of: design) { _, _ in settle(nil, in: geo.size) }
            .onChange(of: tokens) { old, new in
              guard PageSample.exhibit else { return }
              var expected = old
              expected.swapAt(0, 1)
              if expected == new { pointer.commits += 1 }
              pointer.replayOrder = new
            }
        }
        if branded {
          StoryMark().frame(width: w * 0.21, height: w * 0.052)
            .foregroundStyle(Tone.ink)
            .position(x: w / 2, y: h * 0.9)
        }
      }.clipped()
        .task {
          guard PageSample.exhibit, onMove != nil else { return }
          do {
            try await Task.sleep(for: .seconds(1))
            let log = PageSample.shared
            let size = geo.size
            let a = design.magnet(0, in: size)
            let b = design.magnet(1, in: size)
            var start: Double?
            var swaps = 0
            log.begin("drag")
            defer { log.stop() }
            log.replay = { time in
              if start == nil { start = time }
              let elapsed = time - (start ?? time)
              guard elapsed < 6 else { return }
              let round = Int(elapsed)
              let t = min(1, (elapsed - Double(round)) / 0.7)
              let from = round.isMultiple(of: 2) ? a : b
              let to = round.isMultiple(of: 2) ? b : a
              if t < 1 {
                follow(from, CGPoint(x: from.x + (to.x-from.x)*t,
                  y: from.y + (to.y-from.y)*t - sin(t * .pi)*size.width*0.06), in: size)
              } else if held != nil {
                if held?.token == tokens[0], held?.target == (round.isMultiple(of: 2) ? 1 : 0) { swaps += 1 }
                settle(to, in: size)
              }
            }
            try await Task.sleep(for: .seconds(6))
            print("ReplayTargets", swaps, "commits", pointer.commits)
          } catch { return }
        }
    }.aspectRatio(0.75, contentMode: .fit)
  }
}

// The catalogue is immutable. A swap normally carries the selection with
// the moving leaf, so there is no need to re-evaluate every thumbnail.
private struct LeafPicker: View, Equatable {
  let plants: [Plant]
  let lang: String
  let selected: String
  let photo: Int
  let reduce: Bool
  let pick: (String, Int) -> Void
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.selected == rhs.selected && lhs.photo == rhs.photo && lhs.lang == rhs.lang && lhs.reduce == rhs.reduce
  }
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      LazyHStack(spacing: 10) {
        ForEach(plants) { plant in
          HStack(spacing: 2) {
            ForEach(1...plant.leafCount, id: \.self) { i in
              let active = selected == plant.sku && photo == i
              Button { pick(plant.sku, i) } label: {
                Shot("mix/\(plant.sku)-\(i)", size: 180, fill: false)
                  .frame(width: 48, height: 58).padding(6)
                  .background(active ? Tone.gold.opacity(0.52) : .clear, in: RoundedRectangle(cornerRadius: 11))
              }.accessibilityLabel(plant.copy(lang).name + " " + String(i))
                .accessibilityAddTraits(active ? .isSelected : [])
            }
          }.padding(3).background(Tone.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        }
      }
    }.frame(height: 78)
  }
}

// Keep the undo stack off the view graph. Publish only the projections
// that actually change, so swapping two copies does not refresh the form.
@MainActor @Observable private final class ArrangementSession {
  let archive: DraftArchive
  @ObservationIgnored private let seed: PlantArrangement
  @ObservationIgnored private var activeName = ""
  private(set) var draftID: UUID?
  var writeFailed = false
  var snapshot: ArrangementDraft {
    ArrangementDraft(id: draftID ?? UUID(), name: activeName, history: stack, slot: index)
  }
  func checkpoint() {
    let item = snapshot
    do {
      try archive.write(item)
      draftID = item.id
      writeFailed = false
    } catch { writeFailed = true }
  }
  func select(_ slot: Int) {
    guard slot != index, current.leaves.indices.contains(slot) else { return }
    index = slot
    if draftID != nil { checkpoint() }
  }
  func resume(_ item: ArrangementDraft) {
    draftID = item.id
    activeName = item.name
    edit(selecting: item.slot, autosave: false) { $0 = item.history }
  }
  func rename(_ item: ArrangementDraft) {
    if item.id == draftID { activeName = item.name }
  }
  func detach(_ id: UUID?) {
    if id == draftID {
      activeName = ""
      draftID = nil
    }
  }
  func startFresh() {
    detach(draftID)
    edit(selecting: 0, autosave: false) { $0 = ArrangementHistory(seed) }
  }
  func load(_ item: PlantArrangement) {
    detach(draftID)
    edit(selecting: 0, autosave: false) { $0.restore(item) }
  }
  @ObservationIgnored private var stack: ArrangementHistory
  private(set) var current: PlantArrangement
  private(set) var tokens = [0, 1, 2]
  private(set) var pins = Set<Int>()
  private(set) var canUndo = false
  private(set) var canRedo = false
  private(set) var count: Int
  private(set) var black: Bool
  private(set) var selected: String
  private(set) var selectedPhoto: Int
  private(set) var storedID: String?
  @ObservationIgnored private var savedIDs = Set<String>()
  var index = 0 {
    didSet { updateSelection() }
  }
  init(_ design: PlantArrangement, archive: DraftArchive) {
    self.archive = archive
    seed = design
    current = design
    count = design.leaves.count
    black = design.black
    selected = design.leaves[0]
    selectedPhoto = design.photoIndices[0]
    stack = ArrangementHistory(design)
  }
  private func updateSelection() {
    let sku = current.leaves[min(index, count - 1)]
    if selected != sku { selected = sku }
    let photo = current.photoIndices[min(index, count - 1)]
    if selectedPhoto != photo { selectedPhoto = photo }
  }
  func setSaved(_ designs: [PlantArrangement]) {
    savedIDs = Set(designs.map(\.id))
    updateStored()
  }
  private func updateStored() {
    let id = savedIDs.contains(current.id) ? current.id : nil
    if storedID != id { storedID = id }
  }
  func edit(selecting destination: Int? = nil, autosave: Bool = true, _ change: (inout ArrangementHistory) -> Void) {
    let prior = stack
    change(&stack)
    if current != stack.current {
      current = stack.current
      if count != current.leaves.count { count = current.leaves.count }
      if black != current.black { black = current.black }
      updateStored()
    }
    if tokens != stack.tokens { tokens = stack.tokens }
    if pins != stack.pins { pins = stack.pins }
    if canUndo != stack.canUndo { canUndo = stack.canUndo }
    if canRedo != stack.canRedo { canRedo = stack.canRedo }
    // Resolve selection against the new order only. Publishing the old
    // slot first would briefly select the other SKU and reload the picker.
    let next = min(destination ?? index, count - 1)
    if index != next { index = next } else { updateSelection() }
    if autosave && prior != stack { checkpoint() }
  }
}

private struct ArrangementStage: View {
  let session: ArrangementSession
  let exchange: (Int, Int) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let motion: Animation? = reduce ? nil : .spring(duration: 0.43, bounce: 0.10)
    ArrangementArt(design: session.current, activeSlot: session.index, onMove: exchange, tokens: session.tokens)
      .animation(motion, value: session.current)
      .animation(motion, value: session.tokens)
  }
}

private struct PositionRail: View {
  let session: ArrangementSession
  let labels: [String]
  let phase: Double
  var body: some View {
    ChoiceRail(labels: labels, selected: session.index, phase: phase) { session.select($0) }
  }
}

private struct ArrangementUndo: View {
  @EnvironmentObject private var studio: Studio
  let history: ArrangementSession
  let motion: Animation
  var body: some View {
    Group {
      Button {
        withAnimation(motion) { history.edit { $0.undo() } }
      } label: { Image(systemName: "arrow.uturn.backward").frame(width: 40, height: 44) }
        .disabled(!history.canUndo).opacity(history.canUndo ? 1 : 0.3)
        .accessibilityLabel(studio.wording("撤销","Undo","Annulla"))
      Button {
        withAnimation(motion) { history.edit { $0.redo() } }
      } label: { Image(systemName: "arrow.uturn.forward").frame(width: 40, height: 44) }
        .disabled(!history.canRedo).opacity(history.canRedo ? 1 : 0.3)
        .accessibilityLabel(studio.wording("重做","Redo","Ripeti"))
    }
  }
}

struct ArrangementEditor: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @AppStorage("tatata.arrangements") private var data = Data()
  @AppStorage(PlantArrangement.coverKey) private var cover = ""

  private func exchange(_ from: Int, _ to: Int) {
    guard design.leaves.indices.contains(from), design.leaves.indices.contains(to) else { return }
    // Keep the drop spring local to the artwork. Undo, saved designs
    // and the editor controls must not join its animation transaction.
    withTransaction(Transaction(animation: nil)) {
      history.edit(selecting: to) { $0.exchange(from,to) }
    }
  }
  @State private var history: ArrangementSession
  private var design: PlantArrangement {
    get { history.current }
    nonmutating set { history.edit { $0.record(newValue) } }
  }
  private var slot: Int {
    get { history.index }
    nonmutating set { history.index = newValue }
  }
  @State private var sharing: PlantArrangement?
  @State private var gallery = false
  @State private var album = false
  @State private var posing = false
  @AppStorage(LeafBook.storageKey) private var favouriteLeaves = Data()
  @State private var testLeaves = Data()
  @State private var filing: PlantArrangement?
  @AppStorage(ArrangementSets.storageKey) private var setData = Data()
  @State private var draftSheet: ArrangementDraft?
  @State private var hasPortfolios = false
  @State private var testSets = ArrangementSets()
  @State private var replayingSets = false
  private var collections: Binding<ArrangementSets> {
    if studio.replayingAlbum { return $testSets }
    return Binding(get: { ArrangementSets(setData) }, set: { next in
      if let data = next.encoded() { setData = data }
    })
  }
  private var collectionItems: [PlantArrangement] {
    guard studio.replayingAlbum, let plant = studio.plants.first(where: { $0.sku == "CAB01" }) else { return saved }
    var a = PlantArrangement(plant)
    let original = a
    a.choose("ANA17", photo: 2, at: 0)
    a.choose("BEB08", photo: 2, at: 1)
    var b = a
    b.rotate(0, byDegreesFromDefault: -12)
    return [a, b, original]
  }
  @State private var removal: PlantArrangement?
  @State private var naming: PlantArrangement?
  @AppStorage(ArrangementEditions.storageKey) private var printData = Data()
  @AppStorage(PlantArrangement.namesKey) private var nameData = Data()
  private var titles: [String:String] { PlantArrangement.titles(nameData) }
  private func writeTitles(_ names: [String:String]) {
    if let encoded = try? JSONEncoder().encode(names) { nameData = encoded }
  }
  init(plant: Plant, replayPartner: String? = nil, draftArchive: DraftArchive? = nil) {
    var initial = PlantArrangement(plant)
    if PageSample.exhibit, let replayPartner { initial.leaves[1] = replayPartner }
    let testing = PageSample.tracingEntry || PageSample.exhibit || PageSample.enabled
    let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("TatataDraftReplay-" + UUID().uuidString)
    let storage = draftArchive ?? (testing ? DraftArchive(directory: scratch) : DraftArchive())
    _history = State(initialValue: ArrangementSession(initial, archive: storage))
  }
  @State private var saved = [PlantArrangement]()
  private func refreshSaved() {
    saved = PlantArrangement.saved(data, plants: studio.plants)
    history.setSaved(saved)
  }
  private var phase: Double { studio.letterPhase }
  private var motion: Animation { reduce ? .linear(duration: 0.15) : .spring(duration: 0.58, bounce: 0.15) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func label(_ text: String) -> some View {
    Text(text).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func persist(_ list: [PlantArrangement]) {
    guard let encoded = try? JSONEncoder().encode(list) else { return }
    let keep = Set(list.map(\.id))
    let existing = titles
    if list.count < saved.count {
      var groups = collections.wrappedValue
      var prints = ArrangementEditions(printData)
      prints.retain(keep)
      if let data = prints.encoded() { printData = data }
      groups.retain(keep)
      collections.wrappedValue = groups
    }
    if !existing.keys.allSatisfy(keep.contains) { writeTitles(existing.filter { keep.contains($0.key) }) }
    data = encoded
    saved = list
    history.setSaved(list)
    if !cover.isEmpty && !list.contains(where: { $0.id == cover }) { cover = "" }
  }
  private func save() {
    if saved.contains(design) { removal = design }
    else { persist(design.promoted(in: saved)) }
  }
  private var controls: some View {
    VStack(alignment: .leading, spacing: 14) {
      ChoiceRail(labels: [t("白石盆","White pot","Vaso bianco"),t("黑石盆","Black pot","Vaso nero")],
                 selected: history.black ? 1 : 0, phase: phase) { design.black = $0 == 1 }
      ChoiceRail(labels: [t("两片叶","Two leaves","Due foglie"),t("三片叶","Three leaves","Tre foglie")],
                 selected: history.count - 2, phase: phase) { i in
        slot = min(slot, i + 1)
        history.edit { $0.resize(i + 2) }
      }
      HStack(spacing: 8) {
        Button { album = true } label: {
          HStack(spacing: 5) {
            Image(systemName: "square.grid.2x2")
            label(t("选叶册","Leaf album","Album foglie"))
          }.font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
            .background(Tone.ink.opacity(0.06), in: Capsule())
        }
        Button { posing = true } label: {
          HStack(spacing: 5) {
            Image(systemName: "angle")
            label(t("调整叶姿","Leaf angles","Posa foglie"))
          }.font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
            .background(design.hasPose ? Tone.gold.opacity(0.38) : Tone.ink.opacity(0.06), in: Capsule())
        }
        Button {
          withAnimation(motion) { exchange(slot, (slot + 1) % history.count) }
        } label: {
          Image(systemName: "arrow.left.arrow.right").frame(width: 44, height: 44)
        }.accessibilityLabel(t("交换相邻叶片","Swap leaves","Scambia le foglie"))
      }
      PositionRail(session: history, labels: Array([t("左","Left","Sinistra"), t("右","Right","Destra"), t("中","Centre","Centro")].prefix(history.count)),
                 phase: phase)
      let selected = history.selected
      if let plant = studio.plants.first(where: { $0.sku == selected }) {
        let code = design.photoCode(slot)
        let liked = LeafBook.favourites(favouriteLeaves).contains(code)
        HStack(spacing: 4) {
          label(plant.copy(studio.lang).name + "  ·  " + code).font(Tone.title(20))
          Spacer(minLength: 0)
          Button {
            withAnimation(motion) { favouriteLeaves = LeafBook.toggling(code, in: favouriteLeaves) }
          } label: {
            Image(systemName: liked ? "heart.fill" : "heart")
              .frame(width: 32, height: 32)
              .background(liked ? Tone.gold : .clear, in: Circle()).frame(width: 44, height: 44)
          }.accessibilityLabel((liked ? t("取消收藏单叶","Remove favourite leaf","Rimuovi dai preferiti")
                                   : t("收藏单叶","Favourite leaf","Aggiungi ai preferiti")) + " " + code)
        }
      }
      LeafPicker(plants: studio.plants, lang: studio.lang, selected: selected,
                 photo: history.selectedPhoto, reduce: reduce) { sku, index in
        withAnimation(motion) { design.choose(sku, photo: index, at: slot) }
      }.equatable()
      let pinned = !history.pins.isEmpty && history.pins.contains(slot)
      let canMix = history.pins.isEmpty || history.pins.union([slot]).count < history.count
      Button {
        withAnimation(motion) { history.edit { $0.togglePin(slot) } }
      } label: {
        HStack {
          Image(systemName: pinned ? "pin.fill" : "pin").contentTransition(.symbolEffect(.replace))
          label(pinned ? t("取消固定此位置","Unpin this position","Sblocca posizione")
            : t("自动搭配时固定此位置","Pin for remix","Blocca per gli abbinamenti"))
          Spacer()
          ForEach(0..<history.count, id: \.self) { i in
            if history.pins.contains(i) {
              label([t("左","L","S"), t("右","R","D"), t("中","C","C")][i])
                .font(.caption.bold()).frame(width: 24,height: 24).background(Tone.gold, in: Circle())
            }
          }
        }.frame(minHeight: 44).contentShape(Rectangle())
      }
      HStack(spacing: 10) {
        ForEach(0..<3, id: \.self) { mode in
          Button {
            withAnimation(motion) {
              design.suggest(keeping: slot, from: studio.plants, pinned: history.pins, matching: mode == 1, contrast: mode == 2)
            }
          } label: {
            HStack(spacing: 6) {
              Image(systemName: ["shuffle","swatchpalette","circle.lefthalf.filled"][mode])
              label([t("随机搭配","Shuffle","Casuale"), t("同色搭配","Match","Affinità"),
                     t("撞色搭配","Contrast","Contrasto")][mode])
            }.font(.subheadline.weight(.medium))
              .frame(maxWidth: .infinity, minHeight: 44)
              .background(Tone.ink.opacity(0.06), in: Capsule())
          }
        }
      }.disabled(!canMix).opacity(canMix ? 1 : 0.5)
      label(canMix ? t("保留所选和固定的叶片","Keeps selected and pinned leaves","Mantiene le foglie selezionate e bloccate")
            : t("请先解锁其他位置","Unpin another position first","Sblocca un’altra posizione"))
        .font(.caption).opacity(0.72).frame(height: 18)
      if !saved.isEmpty {
        if let storedID = history.storedID {
          Button { filing = design } label: {
            HStack {
              Image(systemName: "folder.badge.plus")
              label(t("加入搭配集","Add to collections","Aggiungi alle raccolte"))
              Spacer()
              let n = collections.wrappedValue.containing(design).count
              if n > 0 { Text(String(n)).monospacedDigit() }
            }.frame(minHeight: 44).contentShape(Rectangle())
          }
          Button { naming = design } label: {
            HStack {
              Image(systemName: "pencil")
              label(titles[storedID] ?? t("为搭配命名","Name arrangement","Dai un nome"))
              Spacer()
            }.frame(minHeight: 44).contentShape(Rectangle())
          }
          Button {
            withAnimation(motion) {
              if cover == storedID { cover = "" }
              else { cover = storedID; studio.exhibitOptions.welcome = true }
            }
          } label: {
            HStack {
              Image(systemName: cover == storedID ? "checkmark.seal.fill" : "photo")
              label(cover == storedID ? t("已设为展览封面","Exhibition cover set","Copertina impostata") :
                    t("设为展览封面","Use as exhibition cover","Usa come copertina"))
              Spacer()
            }.frame(minHeight: 44)
          }
        }
        HStack {
          label(t("我的搭配","My arrangements","Le mie composizioni")).font(.headline)
          Spacer()
          Button { gallery = true } label: {
            HStack(spacing: 5) {
              Image(systemName: "square.grid.2x2")
              label(t("查看全部","View all","Vedi tutte"))
              Text(String(saved.count)).monospacedDigit()
            }.font(.subheadline.weight(.medium)).frame(minHeight:44)
          }
        }.animation(reduce ? .linear(duration:0.15) : Tone.resize, value: studio.lang)
        HStack {
          label(t("长按管理","Hold to manage","Tieni premuto per gestire")).font(.caption).opacity(0.7)
          Spacer()
        }
        ScrollView(.horizontal, showsIndicators: false) {
          let names = titles
          LazyHStack(spacing: 12) {
            ForEach(saved) { item in
              let title = names[item.id] ?? item.leaves.first ?? ""
              let selected = history.storedID == item.id
              Button { withAnimation(motion) { history.load(item) } } label: {
                VStack(spacing: 6) {
                  ArrangementArt(design: item).frame(width: 96, height: 128)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Tone.ink.opacity(selected ? 0.8 : 0.09), lineWidth: selected ? 2 : 1))
                  Text(verbatim: title).font(.caption.weight(.medium)).lineLimit(1)
                    .minimumScaleFactor(0.8).frame(width: 96,height: 18)
                  HStack(spacing: 5) {
                    ForEach(item.displayOrder,id: \.self) { i in
                      if let shade = studio.plants.first(where: { $0.sku == item.leaves[i] })?.palette.first {
                        Capsule().fill(Color(uiColor: shade.uiColor)).frame(width: 16,height: 4)
                      }
                    }
                  }.frame(height: 5)
                }.animation(motion, value: selected)
              }.overlay(alignment: .topTrailing) {
                if cover == item.id {
                  Image(systemName: "checkmark.seal.fill").foregroundStyle(Tone.ink, Tone.gold)
                    .padding(4).allowsHitTesting(false)
                }
              }.accessibilityLabel(title + ", " + item.leaves.joined(separator: ", "))
                .contextMenu {
                  Button { filing = item } label: {
                    Label { label(t("加入搭配集","Add to collections","Aggiungi alle raccolte")) }
                      icon: { Image(systemName: "folder.badge.plus") }
                  }
                  Button { naming = item } label: {
                    Label { label(t("编辑名称","Edit name","Modifica nome")) }
                      icon: { Image(systemName: "pencil") }
                  }
                  Button { sharing = item } label: {
                    Label { label(t("预览与分享","Preview & share","Anteprima e invio")) }
                      icon: { Image(systemName: "square.and.arrow.up") }
                  }
                  if saved.first != item {
                    Button { withAnimation(motion) { persist(item.promoted(in: saved)) } } label: {
                      Label { label(t("移到最前","Move to front","Sposta in cima")) }
                        icon: { Image(systemName: "arrow.up.to.line") }
                    }
                  }
                  Button {
                    withAnimation(motion) { history.load(item) }
                  } label: {
                    Label { label(t("载入搭配","Load arrangement","Carica composizione")) }
                      icon: { Image(systemName: "square.and.pencil") }
                  }
                  Button {
                    withAnimation(motion) {
                      if cover == item.id { cover = "" }
                      else { cover = item.id; studio.exhibitOptions.welcome = true }
                    }
                  } label: {
                    Label { label(cover == item.id ? t("取消展览封面","Clear cover","Rimuovi copertina") :
                                    t("设为展览封面","Use as exhibition cover","Usa come copertina")) }
                      icon: { Image(systemName: cover == item.id ? "checkmark.seal.fill" : "photo") }
                  }
                  Button(role: .destructive) { removal = item } label: {
                    Label { label(t("移除搭配","Remove arrangement","Rimuovi composizione")) }
                      icon: { Image(systemName: "trash") }
                  }
                }
            }
          }
        }.frame(height: 172)
      } else if hasPortfolios {
        Button { gallery = true } label: {
          HStack(spacing: 8) {
            Image(systemName: "books.vertical")
            label(t("本机作品册","My portfolios","I miei portfolio"))
            Spacer()
            Image(systemName: "chevron.right").font(.caption)
          }.frame(minHeight: 44).contentShape(Rectangle())
        }
      }
    }.padding(.vertical, 8)
  }
  private var actions: some View {
    let stored = history.storedID != nil
    return HStack {
      Button { withAnimation(motion) { save() } } label: {
        HStack {
          Image(systemName: stored ? "bookmark.fill" : "bookmark")
          label(stored ? t("已保存","Saved","Salvata") : t("保存","Save","Salva"))
        }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
      }.accessibilityLabel(stored ? t("移除搭配","Remove arrangement","Rimuovi composizione") : t("保存","Save","Salva"))
      Button {
        sharing = design
      } label: {
        HStack {
          Image(systemName: "square.and.arrow.up")
          label(t("预览与分享","Preview & share","Anteprima e invio"))
        }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.ink.opacity(0.09), in: Capsule())
      }
    }.font(.subheadline.weight(.semibold))
  }
  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 510
      let wide = short ? geo.size.width >= 520 && geo.size.width > geo.size.height * 1.25
        : geo.size.width > 690 && geo.size.width > geo.size.height * 0.84
      let gap: CGFloat = short ? 14 : 28
      let stage = min(geo.size.width * 0.43, max(1, geo.size.height - 70) * 0.75)
      VStack(spacing: 10) {
        HStack(spacing: 0) {
          LanguageStrip()
          Spacer(minLength: 0)
          Button { draftSheet = history.snapshot } label: {
            ViewThatFits(in: .horizontal) {
              HStack(spacing: 4) {
                Image(systemName: "square.and.pencil")
                label(t("草稿","Drafts","Bozze")).font(.caption.weight(.medium))
              }.fixedSize().padding(.horizontal, 10)
              Image(systemName: "square.and.pencil").frame(width: 42)
            }.frame(height: 32)
              .background(history.draftID == nil ? Tone.ink.opacity(0.055) : Tone.gold.opacity(0.58), in: Capsule())
              .frame(height: 44)
          }.accessibilityLabel(t("创作草稿","Drafts","Bozze"))
            .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
          ArrangementUndo(history: history, motion: motion)
          Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
            .accessibilityLabel(t("关闭","Close","Chiudi"))
        }
        let axis = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: 12))
        axis {
          ArrangementStage(session: history, exchange: exchange)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .background {
              RoundedRectangle(cornerRadius: 22).fill(Tone.paper)
                .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
            }
            .frame(maxWidth: wide ? stage : .infinity,
                   maxHeight: wide ? .infinity : geo.size.height * 0.35)
          VStack(spacing: 8) {
            label(t("搭配预览","Arrangement preview","Anteprima composizione")).font(Tone.title(24))
            label(t("轻点圆点选叶，拖到另一点交换","Tap a dot to select, drag to swap","Tocca un punto o trascina per scambiare"))
              .font(.caption).opacity(0.73)
            PageScroll { controls.padding(.horizontal, 10) }
              .scrollIndicators(.hidden).frame(maxHeight: .infinity)
            actions
          }.frame(maxWidth: 510, maxHeight: wide ? 710 : .infinity)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      }.frame(maxWidth: wide ? stage + gap + 510 : .infinity)
        .padding(.horizontal, wide && !short ? 32 : 18).padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }.background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .onChange(of: data, initial: true) { _, _ in refreshSaved() }
      .sheet(item: $draftSheet) { item in
        DraftShelf(archive: history.archive, snapshot: item, active: history.draftID,
                   resume: { next in withAnimation(motion) { history.resume(next) } },
                   renamed: history.rename, removed: history.detach,
                   fresh: { withAnimation(motion) { history.startFresh() } })
          .environmentObject(studio).presentationDetents([.large])
      }
      .alert(t("草稿尚未存到本机","Draft not saved","Bozza non salvata"),
             isPresented: Binding(get: { history.writeFailed }, set: { history.writeFailed = $0 })) {
        Button { history.checkpoint() } label: { label(t("重试","Retry","Riprova")) }
        Button(role: .cancel) {} label: { label(t("关闭","Close","Chiudi")) }
      }
      .task {
        guard studio.replayingAlbum, history.pins.isEmpty else { return }
        let base = design
        history.edit { $0.togglePin(2) }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        replayingSets = true
        while replayingSets && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled, testSets.groups.first?.members.count == 2 else { return }
        album = true
        while album && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
        try? await Task.sleep(for: .milliseconds(620))
        let applied = design
        guard !Task.isCancelled, applied.photoCode(0) == "ANA17/02",
              applied.photoCode(2) == base.photoCode(2) else { return }
        history.edit { $0.undo() }
        guard design == base, history.pins == [2] else { return }
        history.edit { $0.redo() }
        guard design == applied, history.pins == [2] else { return }
        print("AlbumReplay undo-redo", applied.id); fflush(stdout)
        posing = true
        while posing && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
        try? await Task.sleep(for: .milliseconds(600))
        let posed = design
        guard !Task.isCancelled, posed.angle(0) == -12, posed.angle(2) == 9,
              posed.backToFront == [1,0,2], slot == 2 else { return }
        history.edit { $0.undo() }
        guard design == applied, history.pins == [2] else { return }
        history.edit { $0.redo() }
        guard design == posed, history.pins == [2] else { return }
        print("LeafPose undo-redo", posed.id); fflush(stdout)
        history.edit { $0.resize(2) }
        history.select(1)
        history.edit { $0.exchange(0,1) }
        history.edit { $0.undo() }
        guard let recovered = try? history.archive.read(plants: studio.plants).first,
              recovered.history.canRedo, recovered.slot == 1 else { return }
        history.startFresh()
        history.resume(recovered)
        history.edit { $0.redo() }
        guard design.photoCode(1) == posed.photoCode(0) else { return }
        history.edit { $0.undo() }
        history.edit { $0.resize(3) }
        guard design == posed, history.pins == [2] else { return }
        let fork = history.snapshot.copy(named: "Finestra")
        try? history.archive.write(fork)
        history.resume(fork)
        design.black.toggle()
        guard let items = try? history.archive.read(plants: studio.plants), items.count == 2,
              items.first(where: { $0.id == recovered.id })?.design == posed,
              items.first(where: { $0.id == fork.id })?.design.black != posed.black else { return }
        print("DraftReplay restore redo centre pins independent copy"); fflush(stdout)
        if history.archive.directory.lastPathComponent.hasPrefix("TatataDraftReplay-") {
          for item in items { try? history.archive.remove(item.id) }
          try? FileManager.default.removeItem(at: history.archive.directory)
        }
        dismiss()
      }
      .sheet(isPresented: $posing) {
        LeafPoseView(design: design, slot: slot) { preview, selected in
          withAnimation(motion) {
            history.edit(selecting: selected) { $0.record(preview) }
          }
        }.environmentObject(studio)
          .presentationDetents([.large])
      }
      .sheet(item: $filing) { item in
        CollectionShelf(.file(item), saved: saved, titles: titles, sets: collections.wrappedValue) { next, _ in
          if saved.contains(item) { collections.wrappedValue = next }
        }.environmentObject(studio)
      }
      .sheet(isPresented: $album) {
        LeafBookView(design: design, slot: slot, pins: history.pins, plants: studio.plants,
                     favourites: studio.replayingAlbum ? $testLeaves : $favouriteLeaves,
                     designs: collectionItems, sets: collections) { preview in
          withAnimation(motion) { design = preview }
        }.environmentObject(studio)
          .presentationDetents([.large])
      }
      .sheet(isPresented: $replayingSets) {
        ArrangementGallery(saved: collectionItems, titles: [:], cover: "", sets: $testSets, load: { _ in })
          .environmentObject(studio)
      }
      .onAppear { hasPortfolios = FolioArchive().hasFiles }
      .fullScreenCover(isPresented: $gallery, onDismiss: { hasPortfolios = FolioArchive().hasFiles }) {
        ArrangementGallery(saved: saved, titles: titles, cover: cover, sets: collections) { item in
          withAnimation(motion) { history.load(item) }
        }.environmentObject(studio)
      }
      .sheet(item: $sharing) { snapshot in
        ArrangementShare(design: snapshot, title: titles[snapshot.id] ?? "", saved: saved.contains(snapshot)).environmentObject(studio)
      }
      .sheet(item: $naming) { item in
        ArrangementNaming(initial: titles[item.id] ?? "") { value in
          guard saved.contains(item) else { return }
          var names = titles
          names[item.id] = value.isEmpty ? nil : value
          withAnimation(motion) { writeTitles(names) }
        }.environmentObject(studio)
          .presentationDetents([.medium, .large])
      }
      .alert(t("移除已保存的搭配？","Remove saved arrangement?","Rimuovere la composizione?"),
             isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
             presenting: removal) { item in
        Button(role: .destructive) {
          withAnimation(motion) { persist(saved.filter { $0.id != item.id }) }
        } label: { label(t("移除","Remove","Rimuovi")) }
        Button(role: .cancel) {} label: { label(t("取消","Cancel","Annulla")) }
      } message: { item in
        Text(item.checklist(plants: studio.plants, language: studio.lang, title: titles[item.id] ?? "") +
             (ArrangementEditions(printData).entries[item.id] != nil ?
                t("\n同时删除这份作品笺的题字和边框设置。","\nThis also removes its saved print text and border.",
                  "\nSaranno rimossi anche il testo e il bordo salvati per la stampa.") : "") +
             (item.id == cover ? t("\n同时取消展览封面。","\nThis also clears the exhibition cover.","\nVerrà rimossa anche la copertina.") : ""))
          .translating(phase)
      }
  }
}

private struct ArrangementNaming: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @State private var draft: String
  let commit: (String) -> Void
  init(initial: String, commit: @escaping (String) -> Void) {
    _draft = State(initialValue: initial)
    self.commit = commit
  }
  private func finish() {
    guard draft.count <= 24 else { return }
    commit(PlantArrangement.cleanTitle(draft))
    dismiss()
  }
  var body: some View {
    let phase = studio.letterPhase
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack {
          LanguageStrip()
          Spacer()
          Button { dismiss() } label: { Image(systemName: "xmark").frame(width:44,height:44) }
            .accessibilityLabel(studio.t("close"))
        }
        Text(studio.wording("搭配名称","Arrangement name","Nome della composizione"))
          .font(Tone.title(24)).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
        TextField("", text: $draft)
          .accessibilityLabel(studio.wording("搭配名称","Arrangement name","Nome della composizione"))
          .submitLabel(.done).onSubmit(finish)
          .overlay(alignment: .leading) {
            if draft.isEmpty {
              Text(studio.wording("例如，窗边的花园","My window garden","Giardino alla finestra"))
                .translating(phase).opacity(0.5).allowsHitTesting(false)
            }
          }.padding(14).background(Tone.ink.opacity(0.06),in: RoundedRectangle(cornerRadius:12))
        HStack {
          Text(studio.wording("留空恢复默认名称","Leave blank to reset","Lascia vuoto per ripristinare"))
            .translating(phase).lineLimit(1).minimumScaleFactor(0.7)
          Spacer()
          Text("\(draft.count) / 24").monospacedDigit().foregroundStyle(draft.count > 24 ? Color.red : Tone.ink)
        }.font(.caption)
        Button(action: finish) {
          Text(studio.wording("保存","Save","Salva")).translating(phase)
            .frame(maxWidth:.infinity,minHeight:46).background(Tone.gold,in:Capsule())
        }.disabled(draft.count > 24).opacity(draft.count > 24 ? 0.45 : 1)
      }.frame(maxWidth:480).padding(24).frame(maxWidth:.infinity)
    }.frame(maxWidth: 540, maxHeight: 340)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
  }
}

private struct ArrangementPrint: View {
  var title = ""
  var collector = false
  var instagram = false
  let design: PlantArrangement
  let plants: [Plant]
  let language: String
  let phase: Double
  private func text(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  var body: some View {
    let positions = [text("左","Left","Sinistra"), text("右","Right","Destra"), text("中","Centre","Centro")]
    let order = design.displayOrder
    let heading = title.isEmpty ? text("我的搭配","My arrangement","La mia composizione") : title
    if collector {
      collectorPrint(heading, order: order)
    } else {
    VStack(spacing: 0) {
      HStack {
        StoryMark().frame(width: 104, height: 26)
        Spacer()
        Text(verbatim: heading).lineLimit(2).minimumScaleFactor(0.66).multilineTextAlignment(.trailing)
          .font(Tone.title(22)).translating(phase)
      }.frame(height: 68)
      ArrangementArt(design: design, exporting: true, branded: false)
        .clipShape(RoundedRectangle(cornerRadius: 18)).frame(height: 400)
      Spacer(minLength: 10)
      ForEach(order, id: \.self) { i in
        let sku = design.leaves[i]
        let plant = plants.first { $0.sku == sku }
        HStack(spacing: 10) {
          Text(positions[i]).translating(phase).frame(width: 67, alignment: .leading)
          Text(plant?.copy(language).name ?? sku).font(Tone.title(20))
            .translating(phase).lineLimit(1).minimumScaleFactor(0.58)
          Spacer(minLength: 0)
          Text(design.photoCode(i)).font(.system(size: 15, design: .monospaced))
        }.frame(height: 44)
          .overlay(alignment: .top) { Rectangle().fill(Tone.ink.opacity(0.2)).frame(height: 1) }
      }
      HStack {
        Image(systemName: "circle.fill").foregroundStyle(design.black ? Color.black : Color.white)
          .overlay(Circle().stroke(Tone.ink.opacity(0.3)))
        Text(design.black ? text("黑石盆","Black pot","Vaso nero") : text("白石盆","White pot","Vaso bianco"))
          .translating(phase)
        Spacer()
        Text(instagram ? "Instagram  @tatatastudio" : "tatatastudio.com").font(.system(size: 15, weight: .medium))
        if let qr = StudioCode.image(.paper, instagram: instagram) {
          Image(uiImage: qr).renderingMode(.template).resizable().frame(width: 72,height: 72)
        }
      }.frame(height: 92)
    }.font(.system(size: 17)).padding(.horizontal, 32).frame(width: 540,height: 720)
      .background(Tone.paper).foregroundStyle(Tone.ink)
    }
  }
  private func collectorPrint(_ heading: String, order: [Int]) -> some View {
    let shades = order.compactMap { i in plants.first { $0.sku == design.leaves[i] }?.palette }
    let ink = Tone.ink
    return ZStack {
      Tone.paper
      Image(uiImage: Resources.image("paper-light.png",1600)).resizable().scaledToFill()
        .frame(width:540,height:720).clipped().opacity(0.8)
      RoundedRectangle(cornerRadius:18).stroke(ink.opacity(0.55),lineWidth:1).padding(15)
      RoundedRectangle(cornerRadius:15).stroke(ink.opacity(0.55),style:StrokeStyle(lineWidth:1,dash:[5,4])).padding(21)
      VStack(spacing:0) {
        HStack {
          StoryMark().frame(width:110,height:28)
          Spacer()
          Text("BOTANICAL  ATELIER").font(.system(size:12,weight:.medium)).tracking(3)
        }.frame(height:56)
        Rectangle().fill(ink.opacity(0.4)).frame(height:1)
        ArrangementArt(design:design, exporting:true, branded:false)
          .frame(width:294,height:392).clipShape(RoundedRectangle(cornerRadius:147))
          .overlay(RoundedRectangle(cornerRadius:147).stroke(ink.opacity(0.3),lineWidth:1))
          .shadow(color:.black.opacity(0.12),radius:8,y:5).padding(.vertical,14)
        Text(verbatim:heading).font(Tone.title(31)).translating(phase).multilineTextAlignment(.center)
          .lineLimit(2).minimumScaleFactor(0.64).frame(height:76)
        HStack(spacing:10) {
          ForEach(shades.indices,id: \.self) { i in
            HStack(spacing:2) {
              ForEach(Array(shades[i].prefix(3).enumerated()),id: \.offset) { _, shade in
                Capsule().fill(Color(uiColor:shade.uiColor)).frame(width:21,height:7)
              }
            }
          }
        }.frame(height:16)
        Spacer(minLength:0)
        HStack {
          VStack(alignment:.leading,spacing:7) {
            Text(order.map { design.photoCode($0) }.joined(separator:" · ")).font(.system(size:14,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.75)
            Text(design.black ? text("黑石盆","Black pot","Vaso nero") : text("白石盆","White pot","Vaso bianco"))
              .font(Tone.title(18)).translating(phase)
          }
          Spacer()
          if let qr = StudioCode.image(.paper,instagram:instagram) {
            Image(uiImage:qr).renderingMode(.template).resizable().interpolation(.none).frame(width:68,height:68)
          }
        }.frame(height:78)
      }.padding(.horizontal,44).padding(.vertical,32)
    }.foregroundStyle(ink).frame(width:540,height:720).clipped()
  }
}

struct ArrangementShare: View {
  let design: PlantArrangement
  let title: String
  let saved: Bool
  @AppStorage(ArrangementEditions.storageKey) private var stored = Data()
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var style = 0
  @State private var image: UIImage?
  @State private var copied: CopyKind?
  @State private var rendered: Request?
  @State private var failed = false
  @State private var instagram = false
  @State private var edition = ArrangementEdition()
  @State private var remember = false
  @State private var loaded = false
  @State private var editing = false
  @State private var enlarging = false
  @State private var exporting = false
  @State private var exportFailed = false
  @State private var file: CardPNG?
  @State private var saving = false
  @State private var fileName = ""
  private enum CopyKind { case list, caption }
  private struct Request: Equatable {
    let style: Int
    let language: String
    let instagram: Bool
    let edition: ArrangementEdition?
    var size: CGSize { edition?.format.size ?? CGSize(width: 540, height: 720) }
    var fileName: String {
      if let edition { return "Tatata-" + edition.format.ratio.replacingOccurrences(of: ":", with: "x") }
      return style == 0 ? "Tatata-Image" : style == 1 ? "Tatata-Details" : "Tatata-Collector"
    }
  }
  private var key: Request {
    Request(style: style, language: style == 0 ? "" : studio.lang,
            instagram: (style == 1 || style == 2) && instagram, edition: style == 3 ? edition : nil)
  }
  private var threads: [ThreadColor] { ArrangementEdition.threads(design, plants: studio.plants) }
  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.36) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func restore() {
    guard !loaded else { return }
    loaded = true
    if saved, let previous = ArrangementEditions(stored).entries[design.id] {
      edition = previous.cleaned(threads: threads)
      remember = true
    }
  }
  private func persist(_ value: ArrangementEdition?) {
    guard saved else { return }
    var book = ArrangementEditions(stored)
    book.set(value, for: design.id)
    if let data = book.encoded() { stored = data }
  }
  private func accept(_ value: ArrangementEdition, _ keep: Bool) {
    if remember || keep { persist(keep ? value : nil) }
    remember = keep
    edition = value
    withAnimation(motion) { editing = false }
  }
  @ViewBuilder private func artwork(_ request: Request, phase: Double) -> some View {
    if let page = request.edition {
      EditionPrint(design: design, savedName: title, edition: page, threads: threads,
                   language: request.language, phase: phase)
    } else if request.style != 0 {
      ArrangementPrint(title: title, collector: request.style == 2, instagram: request.instagram, design: design,
                       plants: studio.plants, language: request.language, phase: phase)
    } else {
      ArrangementArt(design: design, exporting: true).frame(width: 540,height: 720)
    }
  }
  private func render(_ request: Request) async -> UIImage? {
    var files = [(design.pot, 1000)] + design.textures.map { ($0, ArrangementArt.resolution($0, 1600)) }
    if request.edition != nil { files.append(("paper-light.png",1600)) }
    return await Resources.render(files, scale: 4, size: request.size) { artwork(request, phase: 0) }
  }
  private var ready: Bool {
    image != nil && rendered == key && (style == 0 || studio.selectedLanguage == studio.lang)
  }
  private var preview: some View {
    GeometryReader { geo in
      let size = key.size
      artwork(key, phase: studio.letterPhase)
        .id(style == 3 ? 10 + edition.format.rawValue : style * 2 + (key.instagram ? 1 : 0))
        .transition(.opacity)
        .clipShape(RoundedRectangle(cornerRadius: style == 3 ? 3 : 16))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 7)
        .scaleEffect(min(geo.size.width / size.width, geo.size.height / size.height))
        .position(x: geo.size.width/2, y: geo.size.height/2)
    }.contentShape(Rectangle()).clipped()
      .onTapGesture { if ready { withAnimation(motion) { enlarging = true } } }
      .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
      .accessibilityLabel(t("放大分享图","Enlarge preview","Ingrandisci anteprima"))
      .accessibilityAction { if ready { enlarging = true } }
  }
  private var styles: some View {
    ChoiceRail(labels: [t("纯图","Image","Immagine"), t("搭配卡","Details","Scheda"),
                        t("典藏卡","Collector","Collezione"), t("作品笺","Print","Stampa")],
               selected: style, phase: studio.letterPhase) { index in
      withAnimation(motion) { style = index }
    }
  }
  @ViewBuilder private var options: some View {
    if style == 3 {
      HStack(spacing: 10) {
        EditionFormatRail(edition: $edition)
        Button { withAnimation(motion) { editing = true } } label: {
          HStack(spacing: 6) {
            Image(systemName: "pencil")
            line(t("定制","Customise","Personalizza")).font(.subheadline.weight(.medium))
          }.frame(minHeight: 46).padding(.horizontal, 12).background(Tone.ink.opacity(0.085), in: Capsule())
        }
      }.transition(.opacity)
    } else if style > 0 {
      ChoiceRail(labels: [t("官网二维码","Website QR","QR del sito"),"Instagram"],
                 selected: instagram ? 1 : 0, phase: studio.letterPhase) { index in
        withAnimation(motion) { instagram = index == 1 }
      }.transition(.opacity)
    }
  }
  private func copyButton(_ kind: CopyKind) -> some View {
    let label = kind == .list ? t("复制搭配清单","Copy arrangement list","Copia elenco") : t("复制题字","Copy caption","Copia testo")
    return Button {
      UIPasteboard.general.string = kind == .list
        ? design.checklist(plants: studio.plants, language: studio.lang, title: title)
        : edition.caption(title, language: studio.lang)
      withAnimation(.easeOut(duration: 0.18)) { copied = kind }
    } label: {
      HStack(spacing: 6) {
        Image(systemName: copied == kind ? "checkmark" : "doc.on.doc")
        line(copied == kind ? t("已复制","Copied","Copiato") : label)
      }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
    }.disabled(studio.selectedLanguage != studio.lang)
  }
  private var actions: some View {
    VStack(spacing: 6) {
      HStack(spacing: 8) {
        copyButton(.list)
        if style == 3 { copyButton(.caption) }
      }.font(style == 3 ? .subheadline : .body)
      ZStack {
        if let image, rendered == key {
          HStack(spacing: 10) {
            Button { exporting = true } label: {
              Image(systemName: "folder").frame(width: 46, height: 46)
                .background(Tone.ink.opacity(0.08), in: Circle()).opacity(exporting ? 0 : 1)
                .overlay { if exporting { ProgressView() } }
            }.accessibilityLabel(t("保存到文件","Save to Files","Salva su File"))
            ShareLink(item: CardShare(image: image), preview: SharePreview("Tatata", image: Image(uiImage: image))) {
              HStack {
                Image(systemName: "square.and.arrow.up")
                line(t("分享","Share","Condividi"))
              }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
            }
          }.disabled(!ready || exporting)
        } else if failed {
          line(t("无法生成图片","Could not render image","Immagine non disponibile"))
        } else { ProgressView() }
      }.frame(height: 46)
    }
  }
  private var page: some View {
    GeometryReader { geo in
      let wide = geo.size.width > 580 && geo.size.width > geo.size.height * 1.06
      VStack(spacing: wide ? 5 : 10) {
        HStack {
          LanguageStrip()
          Spacer()
          Button { withAnimation(motion) { enlarging = true } } label: {
            Image(systemName: "plus.magnifyingglass").frame(width: 44, height: 44)
          }.accessibilityLabel(t("放大分享图","Enlarge preview","Ingrandisci anteprima"))
            .disabled(!ready).opacity(ready ? 1 : 0.4)
          Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44,height: 44) }
            .accessibilityLabel(studio.t("close"))
        }
        if wide {
          HStack(spacing: 18) {
            preview
            VStack(spacing: 9) {
              styles
              options
              actions
            }.frame(width: min(440, geo.size.width*0.52))
          }
        } else {
          styles
          options
          preview
          actions
        }
      }.frame(maxWidth: 850).frame(maxWidth: .infinity)
    }.padding(.horizontal, 18).padding(.vertical, 10)
  }
  // Explicit local replay only. No pasteboard access, file picker or share sheet.
  private func replayPrint() async throws {
    guard studio.replayingPrint, !saved else { return }
    try await Task.sleep(for: .milliseconds(750))
    style = 3
    editing = true
    for _ in 0..<100 {
      if !editing { break }
      try await Task.sleep(for: .milliseconds(100))
    }
    guard !editing, edition.title == "Finestra", edition.signature == "Erica", !remember else { return }
    for format in ArrangementEdition.Format.allCases {
      edition.format = .story
      edition.format = format
      for _ in 0..<90 {
        if ready { break }
        try await Task.sleep(for: .milliseconds(100))
      }
      guard ready, let image, let bytes = await image.cardPNG(), let decoded = UIImage(data: bytes)?.cgImage,
            decoded.width == Int(format.size.width * 4), decoded.height == Int(format.size.height * 4) else { return }
      print("EditionReplay PNG", decoded.width, decoded.height, bytes.count); fflush(stdout)
    }
    enlarging = true
    try await Task.sleep(for: .milliseconds(550))
    enlarging = false
    try await Task.sleep(for: .milliseconds(350))
    guard ready else { return }
    print("EditionReplay zoom returned"); fflush(stdout)
    dismiss()
  }
  var body: some View {
    ZStack {
      if editing {
        EditionEditor(design: design, savedName: title, threads: threads, saved: saved,
                      draft: edition, remember: remember, apply: { value, keep, _ in accept(value, keep) },
                      cancel: { withAnimation(motion) { editing = false } }).transition(.opacity)
      } else if enlarging, let image {
        VStack(spacing: 0) {
          HStack {
            Text(verbatim: "\(Int(key.size.width * 4)) × \(Int(key.size.height * 4))")
              .font(.subheadline.monospacedDigit()).opacity(0.8)
            Spacer()
            Button { withAnimation(motion) { enlarging = false } } label: {
              Image(systemName: "xmark").frame(width: 44,height: 44)
            }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
          }.padding(.horizontal, 18)
          CardMagnifier(image: image)
        }.transition(.opacity)
      } else {
        page.transition(.opacity)
      }
    }.background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink)
      .buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .onAppear(perform: restore)
      .task { try? await replayPrint() }
      .disabled(exporting)
      .task(id: exporting) {
        guard exporting, let image, ready else { exporting = false; return }
        defer { exporting = false }
        let request = key
        guard let data = await image.cardPNG() else { exportFailed = true; return }
        guard !Task.isCancelled, request == key else { return }
        fileName = request.fileName
        file = CardPNG(data: data)
        saving = true
      }
      .fileExporter(isPresented: $saving, document: file, contentType: .png, defaultFilename: fileName) {
        if case .failure(let issue) = $0, (issue as? CocoaError)?.code != .userCancelled { exportFailed = true }
        file = nil
      }
      .alert(t("无法保存图片","Could not save image","Salvataggio non riuscito"), isPresented: $exportFailed) {
        Button("OK") {}
      }
      .onChange(of: edition.format) { _,_ in if remember { persist(edition) } }
      .onChange(of: key) { _,_ in copied = nil }
      .task(id: copied) {
        guard copied != nil else { return }
        do { try await Task.sleep(for: .seconds(1.6)) } catch { return }
        withAnimation(.easeOut(duration: 0.18)) { copied = nil }
      }
      .task(id: key) {
        let requested = key
        image = nil
        failed = false
        do { try await Task.sleep(for: .milliseconds(reduce ? 170 : (style != 0 ? 680 : 430))) } catch { return }
        let result = await render(requested)
        guard !Task.isCancelled, requested == key else { return }
        image = result
        failed = result == nil
        rendered = requested
      }
  }
}

// A gallery can mount many plants at once. Resolve the visible assets on
// the image queue, then reveal a complete pot instead of individual leaves.
private struct GalleryArt: View, Equatable {
  let item: PlantArrangement
  let pixels: Int
  var suspended = false
  @State private var loaded = false
  @Environment(\.accessibilityReduceMotion) private var reduce
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.item == rhs.item && lhs.pixels == rhs.pixels && lhs.suspended == rhs.suspended }
  var body: some View {
    Tone.ink.opacity(0.045).aspectRatio(0.75,contentMode:.fit)
      .overlay {
        if loaded && !suspended { ArrangementArt(design:item,branded:false,previewPixels:pixels).transition(.opacity) }
      }
      .task(id:suspended) {
        if suspended { loaded = false; return }
        guard !loaded else { return }
        _ = await Resources.load(item.pot,1000)
        for texture in Set(item.textures) {
          _ = await Resources.load(texture,ArrangementArt.resolution(texture, pixels))
        }
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration:reduce ? 0.1 : 0.23)) { loaded = true }
      }
  }
}

struct ArrangementGallery: View {
  @State private var scope = ArrangementSets.Scope.all
  @State private var browsingSets = false
  @State private var filing: PlantArrangement?
  let saved: [PlantArrangement]
  let titles: [String:String]
  let cover: String
  @Binding var sets: ArrangementSets
  let load: (PlantArrangement) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var poster = false
  @State private var replacing: PlantArrangement?
  @State private var assembling = false
  @State private var reading = false
  @State private var library = FolioLibrary()
  @State private var shelf = false
  @State private var confirmExit = false
  @State private var loadOnExit: PlantArrangement?
  private var unsaved: Bool { library.dirty || (library.current == nil && !folio.items.isEmpty) }
  private func leave(_ design: PlantArrangement? = nil) {
    if unsaved {
      loadOnExit = design
      confirmExit = true
    } else {
      if let design { load(design) }
      dismiss()
    }
  }
  private var folio: ArrangementFolio {
    get { library.book }
    nonmutating set { library.change(newValue) }
  }
  private func browseBooks() {
    searching = false
    library.refresh()
    withAnimation(motion) { shelf = true }
  }
  private func selectPages(read: Bool) {
    withAnimation(motion) {
      query = ""
      scope = .all
      potFilter = 0
      leafFilter = 0
      assembling = true
      shelf = false
    }
    if read { reading = true }
  }
  private func portfolioAction() {
    searching = false
    if assembling {
      if saved.isEmpty { browseBooks() }
      else { withAnimation(motion) { assembling = false } }
    } else {
      library.refresh()
      withAnimation(motion) {
        if library.records.isEmpty { assembling = true }
        else { shelf = true }
      }
    }
  }
  @State private var choosing = false
  @State private var selection = ArrangementSelection()
  @State private var previousSelection: ArrangementSelection?
  @State private var viewing: [PlantArrangement] = []
  @State private var sharing: PlantArrangement?
  @State private var zoom = 0
  private var motion: Animation { reduce ? .linear(duration:0.16) : .smooth(duration:0.44) }
  private var phase: Double { studio.letterPhase }
  private func t(_ zh:String,_ en:String,_ it:String) -> String { studio.wording(zh,en,it) }
  private func line(_ value:String) -> some View {
    Text(verbatim:value).translating(phase).lineLimit(1).minimumScaleFactor(0.62)
  }
  private func title(_ item:PlantArrangement) -> String {
    let index = saved.firstIndex(of: item) ?? folio.items.firstIndex(of: item) ?? 0
    let name = (assembling ? library.names[item.id] : nil) ?? titles[item.id] ?? ""
    return name.isEmpty ? t("搭配","Design","Opera") + String(format:" %02d",index+1) : name
  }
  private func art(_ item:PlantArrangement, focus:Int, thumbnail:Bool = true) -> some View {
    GalleryArt(item:item, pixels: thumbnail ? ArrangementArt.thumbnailPixels : 780,
               suspended: thumbnail && (reading || (poster && !viewing.isEmpty))).equatable().id(item.id)
      .scaleEffect(focus == 0 ? 1 : focus == 1 ? 1.48 : 1.88,
                   anchor:UnitPoint(x:0.5,y:focus == 2 ? 0.66 : 0.25))
      .clipShape(RoundedRectangle(cornerRadius:15))
      .allowsHitTesting(false)
  }
  private func palette(_ item:PlantArrangement) -> some View {
    HStack(spacing:4) {
      ForEach(item.displayOrder,id:\.self) { i in
        if let shade = studio.plants.first(where: { $0.sku == item.leaves[i] })?.palette.first {
          Capsule().fill(Color(uiColor:shade.uiColor)).frame(width:19,height:5)
        }
      }
    }.frame(height:6)
  }
  private func thumbnail(_ item:PlantArrangement) -> some View {
    let order = (assembling ? folio.items : selection.items).firstIndex(of:item)
    let last = assembling && library.current != nil && order != nil && folio.items.count == 1
    let blocked = last || (choosing && order == nil && selection.items.count == 3)
    return Button {
      withAnimation(motion) {
        if assembling { folio.toggle(item) }
        else if choosing { selection.toggle(item) }
        else { viewing = [item] }
      }
    } label: {
      VStack(spacing:8) {
        art(item,focus:0)
          .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Tone.ink.opacity(order == nil ? 0.08 : 1),lineWidth:order == nil ? 1 : 2))
          .overlay(alignment:.topTrailing) {
            if choosing || assembling {
              Text(order.map { String($0+1) } ?? "").font(.subheadline.bold())
                .frame(width:29,height:29).background(order == nil ? Tone.paper : Tone.gold,in:Circle())
                .overlay(Circle().strokeBorder(Tone.ink.opacity(0.4))).padding(9)
            } else if cover == item.id {
              Image(systemName:"checkmark.seal.fill").foregroundStyle(Tone.ink,Tone.gold).padding(10)
            }
          }
        line(title(item)).font(Tone.title(18)).frame(height:24)
        palette(item)
      }.contentShape(Rectangle())
    }.disabled(blocked).opacity(blocked ? 0.46 : 1)
      .accessibilityLabel(title(item)).accessibilityAddTraits(order == nil ? [] : .isSelected)
  }
  @State private var query = ""
  @FocusState private var searching: Bool
  @State private var potFilter = 0
  @State private var leafFilter = 0
  @State private var showOrder = false
  @State private var order: PlantArrangement.SortOrder = .saved
  private var filtered: [PlantArrangement] {
    // A book remains editable even when every source bookmark is gone.
    let detached = assembling ? library.originalItems.filter { !saved.contains($0) } : []
    let pool = sets.designs(saved + detached, in: scope)
    let labels = assembling ? titles.merging(library.names) { _, snapshot in snapshot } : titles
    let matches = PlantArrangement.matching(pool,query:query,titles:labels,plants:studio.plants).filter { (potFilter == 0 || $0.black == (potFilter == 2))
      && (leafFilter == 0 || $0.leaves.count == leafFilter + 1) }
    return order.arrange(matches, titles:labels)
  }
  private var filters: some View {
    ViewThatFits(in:.horizontal) {
      HStack { filterBars.frame(minWidth:300) }
      VStack(spacing:6) { filterBars }
    }.frame(maxWidth:760)
  }
  @ViewBuilder private var filterBars: some View {
    ChoiceRail(labels:[t("全部盆色","All pots","Tutti i vasi"),t("白盆","White","Bianco"),t("黑盆","Black","Nero")],
               selected:potFilter,phase:phase) { value in withAnimation(motion) { potFilter = value } }
    ChoiceRail(labels:[t("全部叶数","All leaves","Tutte"),t("两片叶","2 leaves","2 foglie"),t("三片叶","3 leaves","3 foglie")],
               selected:leafFilter,phase:phase) { value in withAnimation(motion) { leafFilter = value } }
  }
  private var orderLabels: [String] {
    [t("原顺序","Original","Originale"),t("名称","Name","Nome"),t("叶片编号","Leaf code","Codice foglia")]
  }
  private var searchBar: some View {
    HStack(spacing:8) {
      Image(systemName:"magnifyingglass").accessibilityHidden(true)
      let hint = t("搜索搭配名称、植物或编号","Search by title, plant or code","Cerca per nome, pianta o codice")
      TextField("", text:$query)
        .focused($searching).autocorrectionDisabled().submitLabel(.search)
        .overlay(alignment:.leading) {
          if query.isEmpty { line(hint).opacity(0.65).allowsHitTesting(false).accessibilityHidden(true) }
        }.accessibilityLabel(hint).onSubmit { searching = false }
      if !query.isEmpty {
        Button { query = "" } label: { Image(systemName:"xmark").frame(width:44,height:44) }
          .accessibilityLabel(t("清空搜索","Clear search","Cancella ricerca")).transition(.opacity)
      }
    }.font(.subheadline).padding(.leading,16).padding(.trailing,8)
      .frame(maxWidth:760,minHeight:44).background(Tone.ink.opacity(0.055),in:Capsule())
      .animation(motion,value:query.isEmpty)
  }
  private var grid: some View {
    let matches = filtered
    return VStack(spacing:6) {
      HStack(spacing:6) {
        searchBar
        Button {
          searching = false
          withAnimation(motion) { showOrder.toggle() }
        } label: {
          Image(systemName:"arrow.up.arrow.down").frame(width:44,height:44)
            .background(order == .saved ? Tone.ink.opacity(showOrder ? 0.13 : 0.055) : Tone.gold,in:Circle())
        }.accessibilityLabel(t("排序","Sort","Ordina"))
          .accessibilityValue(orderLabels[order.rawValue])
      }.frame(maxWidth:760)
      if showOrder {
        ChoiceRail(labels:orderLabels,selected:order.rawValue,phase:phase) { value in
          withAnimation(motion) { order = PlantArrangement.SortOrder(rawValue:value) ?? .saved }
        }.frame(maxWidth:760)
          .transition(reduce ? .opacity : .move(edge:.top).combined(with:.opacity))
      }
      filters
      PageScroll(margin: 16, indicators: true) {
      LazyVGrid(columns:[GridItem(.adaptive(minimum:135,maximum:245),spacing:16)],spacing:24) {
        ForEach(matches) { item in thumbnail(item) }
      }.padding(.vertical,12)
      }.scrollDismissesKeyboard(.immediately).animation(motion,value:matches).overlay {
        if matches.isEmpty {
          VStack(spacing:12) {
            line(t("没有符合条件的搭配","No matching arrangements","Nessuna composizione trovata"))
            Button { searching = false; withAnimation(motion) { query = ""; potFilter = 0; leafFilter = 0; scope = .all } } label: {
              line(t("清除筛选","Clear filters","Azzera filtri")).padding(.horizontal,18)
                .frame(minHeight:44).background(Tone.gold,in:Capsule())
            }
          }.transition(.opacity)
        }
      }
    }
    .safeAreaInset(edge:.bottom) {
      if assembling {
        bookBar(matches)
      } else if choosing {
        VStack(spacing:4) {
          if !selection.items.isEmpty {
            HStack(spacing:6) {
              ForEach(selection.items) { item in
                Button {
                  withAnimation(motion) { selection.toggle(item) }
                } label: {
                  HStack(spacing:4) {
                    art(item,focus:0).frame(width:34,height:34).clipped()
                    line(title(item)).font(.caption)
                    Image(systemName:"xmark").font(.caption2)
                  }.padding(.horizontal,6).frame(minHeight:44)
                    .background(Tone.ink.opacity(0.06),in:Capsule())
                }.accessibilityLabel(t("取消选择","Deselect","Deseleziona") + " " + title(item))
              }
            }.frame(maxWidth:620).transition(.opacity)
          }
        Button { withAnimation(motion) { viewing = selection.items } } label: {
          HStack {
            line(selection.canCompare ? t("并排对比","Compare","Confronta") : t("选择 2–3 款","Select 2–3","Scegli 2–3"))
            Text("\(selection.items.count) / 3").monospacedDigit()
          }.frame(maxWidth:360,minHeight:48).background(Tone.gold,in:Capsule())
        }.disabled(!selection.canCompare).opacity(selection.canCompare ? 1 : 0.65)
        }
          .padding(.vertical,8).frame(maxWidth:.infinity).background(Tone.paper)
          .transition(reduce ? .opacity : .move(edge:.bottom).combined(with:.opacity))
      }
    }
  }
  private func bookBar(_ matches: [PlantArrangement]) -> some View {
    HStack(spacing: 10) {
      Button {
        searching = false
        withAnimation(motion) { folio.add(matches) }
      } label: {
        line(t("加入全部","Add all","Aggiungi tutte")).frame(minHeight: 44).padding(.horizontal, 6)
      }.disabled(matches.allSatisfy { folio.items.contains($0) })
      Button {
        searching = false
        reading = true
      } label: {
        HStack(spacing: 7) {
          Image(systemName: "book")
          line(t("预览作品册","Preview book","Anteprima"))
          Text(String(folio.items.count)).monospacedDigit()
        }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
      }.disabled(folio.items.isEmpty).opacity(folio.items.isEmpty ? 0.5 : 1)
    }.font(.subheadline.weight(.medium)).frame(maxWidth: 490).padding(.vertical, 8)
      .frame(maxWidth: .infinity).background(Tone.paper)
      .transition(reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity))
  }
  private func replace(_ item:PlantArrangement, with next:PlantArrangement) {
    guard item != next, saved.contains(next), viewing.contains(item), viewing == selection.items else { return }
    withAnimation(motion) {
      previousSelection = selection
      if viewing.contains(next) { selection.swap(item,next) }
      else { selection.replace(item,with:next) }
      viewing = selection.items
    }
  }
  private func undoChange() {
    guard let previousSelection, viewing == selection.items else { return }
    withAnimation(motion) {
      selection = previousSelection
      viewing = previousSelection.items
      self.previousSelection = nil
    }
  }
  private func alternatives(_ item:PlantArrangement) -> some View {
    VStack(spacing:12) {
      HStack {
        LanguageStrip()
        Spacer()
        Button { replacing = nil } label: { Image(systemName:"xmark").frame(width:44,height:44) }
          .accessibilityLabel(studio.t("close"))
      }
      line(title(item)).font(Tone.title(24)).frame(height:34)
      PageScroll(indicators: true) {
        VStack(spacing:14) {
          line(t("交换位置","Swap positions","Scambia posizione")).font(.headline).frame(height:24)
          HStack(spacing:10) {
            ForEach(viewing.filter { $0 != item }) { next in
              Button {
                replace(item,with:next)
                replacing = nil
              } label: {
                HStack(spacing:6) {
                  Image(systemName:"arrow.left.arrow.right")
                  line(title(next))
                }.font(.subheadline.weight(.medium)).frame(maxWidth:.infinity,minHeight:46)
                  .padding(.horizontal,8).background(Tone.ink.opacity(0.07),in:Capsule())
              }
            }
          }
          if saved.count > viewing.count {
            Divider()
            line(t("替换搭配","Replace design","Sostituisci composizione")).font(.headline).frame(height:24)
          }
        }.padding(.vertical,10)
        LazyVGrid(columns:[GridItem(.adaptive(minimum:128,maximum:220),spacing:14)],spacing:20) {
          ForEach(saved.filter { !viewing.contains($0) }) { next in
            Button {
              replace(item,with:next)
              replacing = nil
            } label: {
              VStack(spacing:7) {
                art(next,focus:0)
                line(title(next)).font(Tone.title(17)).frame(height:23)
                palette(next)
              }.contentShape(Rectangle())
            }
          }
        }.padding(.vertical,8)
      }
    }.padding(18).background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink)
      .buttonStyle(TouchStyle()).presentationDetents([.medium,.large])
  }
  private func column(_ item:PlantArrangement) -> some View {
    let positions = [t("左","Left","Sinistra"),t("中","Centre","Centro"),t("右","Right","Destra")]
    return VStack(spacing:8) {
      art(item,focus:zoom,thumbnail:false)
        .overlay(alignment:.topTrailing) {
          if viewing.count > 1 {
            Button { replacing = item } label: {
              Image(systemName:"arrow.left.arrow.right").font(.subheadline.weight(.medium))
                .frame(width:32,height:32).background(Tone.paper.opacity(0.94),in:RoundedRectangle(cornerRadius:10))
                .frame(width:44,height:44).contentShape(Rectangle())
            }.accessibilityLabel(t("调整位置或替换","Reorder or replace","Riordina o sostituisci") + " " + title(item))
          }
        }
      Text(verbatim:title(item)).font(Tone.title(19)).translating(phase)
        .lineLimit(2).minimumScaleFactor(0.55).frame(height:50)
      palette(item)
      HStack(spacing:4) {
        line(item.black ? t("黑石盆","Black pot","Vaso nero") : t("白石盆","White pot","Vaso bianco"))
        Image(systemName:"leaf").font(.caption2)
        Text(String(item.leaves.count)).monospacedDigit()
      }.font(.subheadline.weight(.medium)).frame(height:20)
      ForEach([0,2,1],id:\.self) { slot in
        VStack(spacing:4) {
          Divider()
          let sku = item.leaves.indices.contains(slot) ? item.leaves[slot] : nil
          line(positions[slot == 0 ? 0 : slot == 2 ? 1 : 2] + " · " + (sku == nil ? "—" : item.photoCode(slot)))
            .font(.caption2.weight(.semibold)).opacity(0.7).frame(height:15)
          let plant = studio.plants.first { $0.sku == sku }
          Text(verbatim:plant?.copy(studio.lang).name ?? "—").translating(phase)
            .font(.subheadline).lineLimit(3).minimumScaleFactor(0.65).frame(height:50)
        }
      }
      HStack(spacing:0) {
        Button { leave(item) } label: {
          Image(systemName:"square.and.pencil").frame(maxWidth:.infinity,minHeight:44)
        }.accessibilityLabel(t("载入搭配","Load arrangement","Carica composizione"))
        Button { sharing = item } label: {
          Image(systemName:"square.and.arrow.up").frame(maxWidth:.infinity,minHeight:44)
        }.accessibilityLabel(t("分享","Share","Condividi"))
      }.background(Tone.ink.opacity(0.06),in:Capsule())
    }.multilineTextAlignment(.center).frame(maxWidth:360)
  }
  private var comparison: some View {
    VStack(spacing:8) {
      ChoiceRail(labels:[t("全貌","Full view","Intera"),t("叶片","Leaves","Foglie"),t("花盆","Pot","Vaso")],
                 selected:zoom,phase:phase) { i in withAnimation(motion) { zoom = i } }
        .frame(maxWidth:460)
      PageScroll(margin: 16, indicators: true) {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(minimum:0),spacing:10,alignment:.top),count:max(1,viewing.count))) {
          ForEach(viewing) { item in column(item) }
        }.frame(maxWidth:CGFloat(viewing.count)*370).frame(maxWidth:.infinity).padding(.vertical,10)
      }
    }
  }
  private func galleryTitle(width: CGFloat) -> some View {
    let compact = width < 345
    return HStack(spacing: 6) {
      Text(verbatim: viewing.count > 1 ? t("搭配对比","Compare designs","Confronto") :
           assembling ? t("选择作品","Select designs","Scegli le opere") :
           width < 410 ? t("我的搭配","My designs","Le mie opere") :
           t("我的搭配","My arrangements","Le mie composizioni")).font(Tone.title(26))
        .translating(phase).lineLimit(1).minimumScaleFactor(0.49)
      Spacer(minLength:6)
      if viewing.count > 1 {
        Button { poster = true } label: {
          HStack(spacing:5) {
            Image(systemName:"square.and.arrow.up")
            line(t("分享海报","Poster","Poster"))
          }.font(.subheadline.weight(.medium)).padding(.horizontal,14).frame(minHeight:44)
            .background(Tone.gold,in:Capsule())
        }
      } else if viewing.isEmpty {
        if !choosing {
          if assembling && !saved.isEmpty {
            Button(action: browseBooks) {
              Image(systemName: "books.vertical").frame(width: 44, height: 44)
                .background(Tone.ink.opacity(0.07), in: Circle())
            }.accessibilityLabel(t("本机作品册","My portfolios","I miei portfolio"))
          }
          Button(action: portfolioAction) {
            HStack(spacing: 4) {
              if !assembling { Image(systemName: "book.closed") }
              line(assembling ? t("返回","Back","Indietro") : t("作品册","Portfolio","Portfolio"))
            }.font(.subheadline.weight(.medium)).padding(.horizontal, 11)
              .frame(minHeight: 44).background(Tone.ink.opacity(0.07), in: Capsule())
          }.layoutPriority(1)
        }
        if saved.count > 1 && !assembling {
          Button {
            withAnimation(motion) { choosing.toggle(); selection = ArrangementSelection() }
          } label: {
            Group {
              if compact && !choosing {
                Image(systemName: "rectangle.split.2x1").frame(width: 44)
              } else {
                line(choosing ? t("取消","Cancel","Annulla") : t("对比","Compare","Confronta"))
                  .padding(.horizontal, 12)
              }
            }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
              .background(Tone.ink.opacity(0.07), in: Capsule())
          }.layoutPriority(1)
            .accessibilityLabel(choosing ? t("取消","Cancel","Annulla") : t("对比","Compare","Confronta"))
        }
      }
    }
  }
  var body: some View {
    galleryContent
      .disabled(shelf).accessibilityHidden(shelf)
      .overlay {
        if shelf {
          FolioShelf(library: library, canCreate: !saved.isEmpty,
                     create: { selectPages(read: false) }, read: { selectPages(read: true) }) {
            if saved.isEmpty { leave() }
            else {
              withAnimation(motion) {
                if library.book.items.isEmpty { assembling = false }
                shelf = false
              }
            }
          }
          .transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 14)))
        }
      }
      .onAppear {
        let scratch = studio.replayingFolio || studio.replayingAlbum ||
          ProcessInfo.processInfo.environment["TATATA_GALLERY_REPLAY"] == "1"
        let archive = scratch ? FolioArchive(directory: FileManager.default.temporaryDirectory
          .appendingPathComponent("TatataFolioReplay-" + UUID().uuidString)) : FolioArchive()
        library.configure(plants: studio.plants, titles: titles, archive: archive)
        if saved.isEmpty && !assembling { shelf = true }
      }
      .interactiveDismissDisabled(unsaved)
      .alert(t("作品册还没保存","Unsaved portfolio","Portfolio non salvato"), isPresented: $confirmExit) {
        Button { selectPages(read: true) } label: { line(t("返回预览","Back to preview","Torna all’anteprima")) }
        Button(role: .destructive) {
          if let item = loadOnExit { load(item) }
          dismiss()
        } label: { line(t("放弃并退出","Discard and exit","Scarta ed esci")) }
        Button(role: .cancel) {} label: { line(t("取消","Cancel","Annulla")) }
      } message: {
        Text(t("返回预览即可把这本作品册保存到本机。","Return to the preview to save this portfolio on your device.",
               "Torna all’anteprima per salvare il portfolio sul dispositivo."))
      }
      .alert(t("请检查本机作品册","Check your portfolios","Controlla i portfolio"),
             isPresented: Binding(get: { !reading && library.failed }, set: { library.failed = $0 })) {
        Button(role: .cancel) {} label: { line(studio.t("close")) }
      } message: {
        Text(t("无法读写文件。请检查设备空间，未存的改动可从预览另存为副本。",
               "Could not access a file. Check free space or save a copy from the preview.",
               "File non disponibile. Controlla lo spazio o salva una copia dall’anteprima."))
      }
      .sheet(isPresented: $reading) {
        FolioReader(library: library).environmentObject(studio)
      }
  }
  private var galleryContent: some View {
    VStack(spacing:6) {
      HStack {
        if !viewing.isEmpty {
          Button { withAnimation(motion) { viewing = []; zoom = 0; previousSelection = nil } } label: {
            Image(systemName:"arrow.left").frame(width:44,height:44)
          }.accessibilityLabel(t("返回","Back","Indietro"))
        }
        LanguageStrip()
        Spacer(minLength:0)
        if viewing.isEmpty && !saved.isEmpty {
          CollectionButton(sets: sets, scope: scope) {
            searching = false
            browsingSets = true
          }
        } else if viewing.count == 1, let item = viewing.first {
          Button { filing = item } label: {
            Image(systemName: "folder.badge.plus").frame(width: 44, height: 44)
          }.accessibilityLabel(t("加入搭配集","Add to collections","Aggiungi alle raccolte"))
        }
        if previousSelection != nil {
          Button { undoChange() } label: {
            Image(systemName:"arrow.uturn.backward").frame(width:44,height:44)
          }.accessibilityLabel(t("撤销上次调整","Undo last change","Annulla ultima modifica"))
            .transition(reduce ? .opacity : .scale(scale:0.72).combined(with:.opacity))
        }
        Button { leave() } label: { Image(systemName:"xmark").frame(width:44,height:44) }
          .accessibilityLabel(studio.t("close"))
      }
      GeometryReader { geo in
        galleryTitle(width: geo.size.width).frame(height: 48)
      }.frame(height:48).animation(reduce ? .linear(duration:0.15) : Tone.resize,value:studio.lang)
      if assembling, let current = library.current {
        HStack(spacing: 6) {
          Image(systemName: "book.closed")
          line(current.name)
          Spacer(minLength: 4)
          if library.dirty { line(t("未保存","Unsaved","Non salvato")) }
          else { line(t("自动保存","Autosave on","Salvataggio automatico")) }
        }.font(.caption).opacity(0.82).frame(maxWidth: 760).frame(height: 20)
      }
      ZStack {
        grid.opacity(viewing.isEmpty ? 1 : 0).allowsHitTesting(viewing.isEmpty).accessibilityHidden(!viewing.isEmpty)
        if !viewing.isEmpty {
          comparison.transition(reduce ? .opacity : .opacity.combined(with:.offset(y:16)))
        }
      }
    }.padding(.horizontal,16).padding(.vertical,8).frame(maxWidth:1150)
      .frame(maxWidth:.infinity,maxHeight:.infinity).background(Tone.paper.ignoresSafeArea())
      .foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .onChange(of:viewing) { _, items in if !items.isEmpty { searching = false } }
      .sheet(isPresented: $browsingSets) {
        CollectionShelf(.gallery, saved: saved, titles: titles, sets: sets, active: scope) { next, chosen in
          withAnimation(motion) {
            if sets != next { sets = next }
            scope = chosen ?? .all
          }
        }.environmentObject(studio)
      }
      .sheet(item: $filing) { item in
        CollectionShelf(.file(item), saved: saved, titles: titles, sets: sets, active: scope) { next, _ in
          sets = next
        }.environmentObject(studio)
      }
      .task { await replayGallery() }
      .task(id:viewing) {
        guard viewing.count > 1 else { return }
        _ = await Resources.load("paper-light.png",1600)
        _ = await Resources.load("tatata.png",760)
      }
      .sheet(item:$replacing) { item in alternatives(item).environmentObject(studio) }
      #if targetEnvironment(macCatalyst)
      // AppKit runs a nested sheet animation on dismissal. Keep the poster
      // in this window so the comparison keeps its scroll and zoom state.
      .disabled(poster)
      .accessibilityHidden(poster)
      .overlay {
        ZStack {
          if poster {
            Color.black.opacity(0.24).ignoresSafeArea().transition(.opacity)
            PosterPreview(designs:viewing,saved:saved,titles:titles,closeWindowPreview: { poster = false })
              .environmentObject(studio)
              .frame(maxWidth: 850, maxHeight: 930)
              .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
              .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
              .padding(18)
              .accessibilityAddTraits(.isModal)
              .transition(reduce ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
          }
        }
        .animation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.32), value: poster)
      }
      #else
      .sheet(isPresented:$poster) {
        PosterPreview(designs:viewing,saved:saved,titles:titles).environmentObject(studio)
      }
      #endif
      .sheet(item:$sharing) { item in
        ArrangementShare(design:item,title:titles[item.id] ?? "",saved:true).environmentObject(studio)
      }
  }
}

private extension ArrangementGallery {
  func replayGallery() async {
    if studio.replayingFolio, saved.count == 3 {
      try? await Task.sleep(for: .milliseconds(700))
      assembling = true
      folio.toggle(saved[1])
      folio.add(filtered)
      guard folio.items == [saved[1],saved[0],saved[2]], !Task.isCancelled else { return }
      print("FolioReplay selected 3"); fflush(stdout)
      try? await Task.sleep(for: .milliseconds(500))
      reading = true
      while reading && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(130)) }
      try? await Task.sleep(for: .milliseconds(510))
      guard !Task.isCancelled, folio.cover == saved[0], folio.items == saved,
            folio.jacket.note == "灯影落在叶间。", folio.captions[saved[0].id]?.title == "Luna" else { return }
      guard library.archive.directory.lastPathComponent.hasPrefix("TatataFolioReplay-") else { return }
      browseBooks()
      try? await Task.sleep(for: .milliseconds(650))
      guard library.records.count == 1, let stored = library.records.first, stored.page == 3,
            stored.book == folio, stored.names[saved[1].id] == "Bosco",
            stored.book.withoutLegend == [saved[0].id], stored.name == "Erbario" else { return }
      print("BooksReplay shelf and page restored"); fflush(stdout)
      try? FileManager.default.removeItem(at: library.archive.directory)
      print("FolioReplay selection preserved"); fflush(stdout)
      dismiss()
      return
    }
    if studio.replayingAlbum && saved.count == 3 {
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled else { return }
      browsingSets = true
      while browsingSets && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled, let group = sets.groups.first, group.name == "Finestra",
            scope == .group(group.id), filtered == Array(saved.prefix(2)) else { return }
      scope = .unfiled
      guard filtered == [saved[2]] else { return }
      print("CollectionReplay saved 2 unfiled 1"); fflush(stdout)
      dismiss()
      return
    }
    guard ProcessInfo.processInfo.environment["TATATA_GALLERY_REPLAY"] == "1", saved.count == 8 else { return }
    let log = PageSample.shared
    defer { log.stop() }
    func step(_ label:String, _ action:() -> Void) async throws {
      log.begin(label)
      withAnimation(motion, action)
      try await Task.sleep(for:.milliseconds(720))
      log.end()
    }
    do {
      try await Task.sleep(for:.milliseconds(800))
      log.end()
      try await step("choose") { choosing = true }
      try await step("white") { potFilter = 1 }
      try await step("two") { leafFilter = 1 }
      guard filtered == [saved[1],saved[5],saved[7]] else { return }
      try await step("select") { selection.toggle(saved[1]) }
      try await step("searchTitle") { query = "窗边" }
      guard filtered == [saved[1]] else { return }
      try await step("searchSKU") { query = saved[1].leaves[0].lowercased() }
      guard filtered.contains(saved[1]) else { return }
      try await step("emptySearch") { query = "no-such-design" }
      guard filtered.isEmpty else { return }
      try await step("three") { query = ""; leafFilter = 2 }
      guard filtered == [saved[2],saved[4]] else { return }
      try await step("select") { selection.toggle(saved[2]) }
      try await step("black") { potFilter = 2 }
      guard filtered == [saved[0],saved[6]] else { return }
      try await step("select") { selection.toggle(saved[0]) }
      try await step("clearFilters") { potFilter = 0; leafFilter = 0 }
      guard filtered == saved, selection.items == [saved[1],saved[2],saved[0]] else { return }
      try await step("sortTitle") { showOrder = true; order = .title }
      guard filtered.first == saved[1] else { return }
      try await step("sortSKU") { order = .code }
      guard filtered == saved.sorted(by: { $0.leaves.lexicographicallyPrecedes($1.leaves) }),
            selection.items == [saved[1],saved[2],saved[0]] else { return }
      try await step("sortReset") { order = .saved; showOrder = false }
      guard filtered == saved else { return }
      try await step("compare") { viewing = selection.items }
      for i in [1,2,0] {
        try await step("zoom") { zoom = i }
        if i == 1 && saved.count > 3 {
          try await step("picker") { replacing = saved[2] }
          try await step("dismissPicker") { replacing = nil }
          try await step("swap") { replace(saved[1],with:saved[0]) }
          guard viewing == [saved[0],saved[2],saved[1]], zoom == 1 else { return }
          try await step("undoSwap") { undoChange() }
          guard viewing == [saved[1],saved[2],saved[0]], zoom == 1, previousSelection == nil else { return }
          try await step("replace") { replace(saved[2],with:saved[3]) }
          guard viewing == [saved[1],saved[3],saved[0]], zoom == 1 else { return }
          try await step("undoReplace") { undoChange() }
          guard viewing == [saved[1],saved[2],saved[0]], zoom == 1, previousSelection == nil else { return }
        }
      }
      log.begin("poster")
      poster = true
      try await Task.sleep(for:.milliseconds(580))
      log.begin("export")
      // Include PNG encoding on older hardware, without changing user timing.
      try await Task.sleep(for:.milliseconds(2700))
      log.end()
      try await step("closePoster") { poster = false }
      try await step("return") { viewing = []; zoom = 0; previousSelection = nil }
      guard selection.items == [saved[1],saved[2],saved[0]] else { return }
      try await step("remove") { selection.toggle(saved[2]) }
      try await step("pair") { viewing = selection.items }
      if viewing == [saved[1],saved[0]] { print("GalleryReplay complete"); fflush(stdout) }
    } catch { return }
  }
}

@MainActor func measureGallery(_ studio: Studio) async {
  try? await Task.sleep(for:.seconds(2))
  guard let host = studio.bridge.flow?.window?.rootViewController, host.presentedViewController == nil,
        studio.plants.count >= 8 else { return }
  let items = studio.plants
  let designs = (0..<8).map { i in
    var a = PlantArrangement(items[i])
    a.leaves = [items[i].sku,items[(i+3)%items.count].sku]
    if i.isMultiple(of:2) { a.leaves.append(items[i+1].sku) }
    a.black = i.isMultiple(of:3)
    return a
  }
  let page = ArrangementGallery(saved:designs,titles:[designs[1].id:"窗边的花园"],cover:designs[0].id,sets:.constant(ArrangementSets()),load:{ _ in })
  let vc = UIHostingController(rootView:page.environmentObject(studio))
  vc.modalPresentationStyle = .fullScreen
  PageSample.shared.begin("gallery")
  host.present(vc,animated:true)
  try? await Task.sleep(for:.seconds(31))
  if host.presentedViewController === vc { host.dismiss(animated:true) }
}

private struct ComparisonPoster: View {
  let designs: [PlantArrangement]
  let saved: [PlantArrangement]
  let titles: [String:String]
  let plants: [Plant]
  let language: String
  let phase: Double
  var preview = false
  var previewPixels = 780
  var panels: [String: UIImage] = [:]
  var width: CGFloat { designs.count == 3 ? 960 : 720 }
  private func t(_ zh:String,_ en:String,_ it:String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  // The sheet and its provider share the exact same three print panels.
  // Never lay out or composite the live leaf textures a second time.
  @MainActor func thumbnail() async -> UIImage? {
    guard panels.count == designs.count else { return nil }
    var small = self
    small.thumbnailOnly = true
    guard let icon = await Resources.render([("paper-light.png", 1600)], scale: 0.5, opaque: true,
                                             content: { small }) else { return nil }
    #if targetEnvironment(macCatalyst)
    samplePoster("iconDrawn")
    return await Resources.materializeIcon(icon)
    #else
    return icon
    #endif
  }
  var thumbnailOnly = false

  // The comparison remains visible behind the sheet on iPad. Share
  // its resident leaves instead of decoding a second set at grid size.
  // Choose once on presentation, before the print job trims the cache.
  var canReuseComparison: Bool {
    Resources.useMappedPanels && designs.allSatisfy { design in
      design.textures.allSatisfy { Resources.cached($0, ArrangementArt.resolution($0, 780)) != nil }
    }
  }

  func previewSized(scale: CGFloat, reuseComparison: Bool) -> Self {
    var page = self
    if !reuseComparison && 264 * scale <= CGFloat(ArrangementArt.thumbnailPixels) {
      page.previewPixels = ArrangementArt.thumbnailPixels
    }
    return page
  }

  @MainActor func prepared(reusing previous: PosterFile? = nil, leaves: Resources.PosterLeaves? = nil,
                           deferPanels: Bool = false) async -> ComparisonPoster? {
    guard !Task.isCancelled else { return nil }
    // A panel contains only the pot and leaves. Labels, titles and the
    // share thumbnail always come from this new language selection.
    if let previous, let panels = await previous.availablePanels(),
       panels.count == designs.count, designs.allSatisfy({ panels[$0.id] != nil }) {
      guard !Task.isCancelled else { return nil }
      var poster = self
      poster.panels = panels
      return poster
    }
    // Visible shots keep their own images. Remove both gallery sizes from
    // the preview cache before allocating full-resolution cutouts.
    for path in Set(designs.flatMap(\.textures)) {
      for size in [ArrangementArt.thumbnailPixels, 780] {
        Resources.discardPreview(path, ArrangementArt.resolution(path, size))
      }
    }
    // The phone preview already has the comparison's screen-size leaves.
    // Hold only the reusable cutouts until a provider asks for print pixels.
    if deferPanels { return self }
    var poster = self
    // Finish the bounded leaf queue before starting any panel storage.
    // Avoid overlapping the last JPEG and mask decode with panel two.
    return await withTaskGroup(of: (String, UIImage).self) { group in
      defer { group.cancelAll() }
      for (index, item) in designs.enumerated() {
        guard !Task.isCancelled else { return nil }
        let files = item.textures.map { ($0, ArrangementArt.resolution($0, 1600)) } + [(item.pot, 1000)]
        guard let panel = await Resources.render(files, scale: 3, opaque: true,
                                                 posterPanel: true, leaves: leaves, content: {
          ArrangementArt(design: item, exporting: true, branded: false)
            .frame(width: 264, height: 352)
        }) else { return nil }
        if let (k, image) = await group.next() { poster.panels[k] = image }
        guard !Task.isCancelled else { return nil }
        let id = item.id
        // Finish the mobile copy before using this panel in either output.
        if Resources.useMappedPanels {
          group.addTask { (id, await Resources.storePanel(panel)) }
        } else { poster.panels[id] = panel }
        samplePoster("panel-\(index + 1)")
      }
      if let (k, image) = await group.next() {
        poster.panels[k] = image
        samplePoster("lastStored")
      }
      return Task.isCancelled ? nil : poster
    }
  }

  @MainActor func png() async -> Data? {
    guard !Task.isCancelled, panels.count == designs.count else { return nil }
    return await Resources.posterPNG(self, size: CGSize(width: width, height: 840))
  }

  private func label(_ text:String) -> some View {
    Text(verbatim:text).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func panel(_ item:PlantArrangement, number:Int) -> some View {
    let name = titles[item.id] ?? t("搭配","Design","Opera") + String(format:" %02d",(saved.firstIndex(of:item) ?? 0)+1)
    let slots = [t("左","Left","Sinistra"),t("右","Right","Destra"),t("中","Centre","Centro")]
    return VStack(spacing:0) {
      Group {
        if let image = panels[item.id] {
          Image(uiImage: image).resizable().interpolation(thumbnailOnly ? .high : .none)
        } else {
          ArrangementArt(design: item, exporting: !preview, branded: false, previewPixels: previewPixels)
        }
      }.frame(width:264,height:352)
        .clipShape(RoundedRectangle(cornerRadius:20))
        .overlay(alignment:.topLeading) {
          Text(String(format:"%02d",number)).font(.system(size:14,weight:.medium,design:.serif))
            .frame(width:34,height:34).background(Tone.paper,in:Circle()).padding(12)
        }
      Text(verbatim:name).font(Tone.title(24)).translating(phase).lineLimit(2)
        .minimumScaleFactor(0.52).multilineTextAlignment(.center).frame(height:65)
      let pot = item.black ? t("黑石盆","Black pot","Vaso nero") : t("白石盆","White pot","Vaso bianco")
      label(pot).font(.system(size:16)).frame(height:24)
      HStack(spacing:6) {
        ForEach(item.displayOrder,id:\.self) { i in
          if let plant = plants.first(where: { $0.sku == item.leaves[i] }) {
            HStack(spacing:2) {
              ForEach(Array(plant.palette.prefix(3).enumerated()),id:\.offset) { _, shade in
                Capsule().fill(Color(uiColor:shade.uiColor)).frame(width:20,height:7)
              }
            }
          }
        }
      }.frame(height:34)
      ForEach([0,2,1],id:\.self) { i in
        let sku = item.leaves.indices.contains(i) ? item.leaves[i] : nil
        let plant = plants.first { $0.sku == sku }
        Rectangle().fill(Tone.ink.opacity(0.24)).frame(height:1)
        HStack(spacing:6) {
          label(slots[i]).font(.system(size:13)).opacity(0.72).frame(width:48,alignment:.leading)
          Text(verbatim:plant?.copy(language).name ?? "—").translating(phase)
            .font(.system(size:15,design:.serif)).lineLimit(2).minimumScaleFactor(0.65)
            .frame(maxWidth:.infinity,alignment:.leading)
          Text(sku == nil ? "" : item.photoCode(i)).font(.system(size:12,weight:.medium,design:.monospaced))
        }.frame(height:44)
      }
    }.frame(width:264)
  }
  var body: some View {
    VStack(spacing:0) {
      HStack {
        StoryMark().frame(width:122,height:32)
        Spacer()
        label(t("搭配对比","Compare designs","Confronto")).font(Tone.title(26))
      }.frame(height:74)
      Rectangle().fill(Tone.ink.opacity(0.5)).frame(height:1)
      HStack(spacing:designs.count == 3 ? 32 : 56) {
        ForEach(Array(designs.enumerated()),id:\.element.id) { n,item in panel(item,number:n+1) }
      }.padding(.top,22)
      HStack {
        VStack(alignment:.leading,spacing:6) {
          Text("BOTANICAL  ATELIER").tracking(3).font(.system(size:13,weight:.medium))
          Text("tatatastudio.com").font(Tone.title(18))
        }
        Spacer()
        if let qr = StudioCode.image(.paper,instagram:false) {
          Image(uiImage:qr).renderingMode(.template).resizable().interpolation(.none).frame(width:64,height:64)
        }
      }.frame(height:86)
    }.padding(.horizontal,designs.count == 3 ? 52 : 68).foregroundStyle(Tone.ink)
      .frame(width:width,height:840)
      .background {
        Tone.paper
        Image(uiImage:Resources.image("paper-light.png",1600)).resizable().scaledToFill()
          .frame(width:width,height:840).clipped().opacity(0.55)
      }
      .overlay(RoundedRectangle(cornerRadius:17).stroke(Tone.ink.opacity(0.46),style:StrokeStyle(lineWidth:1,dash:[5,4])).padding(15))
      .environment(\.dynamicTypeSize,.large)
  }
}

// A provider can be asked for the PNG more than once. Share the in-flight
// render for this immutable language/design selection, never a full bitmap.
private actor PosterFile {
  private var artwork: ComparisonPoster?
  private var cutouts: Resources.PosterLeaves?
  private var pending: Task<Data?, Never>?
  private var preview: Task<UIImage?, Never>?
  private let deferred: Bool
  init(_ artwork: ComparisonPoster, deferred: Bool = false, cutouts: Resources.PosterLeaves? = nil) {
    self.artwork = artwork
    self.deferred = deferred
    self.cutouts = artwork.panels.isEmpty ? cutouts : nil
  }

  func unusedCutouts() -> Resources.PosterLeaves? { cutouts }

  // Only the shared thumbnail task can consume the deferred cutouts.
  // PNG-first requests join that task too. Keep failures retryable.
  private func prepareIcon() async -> UIImage? {
    if let cutouts {
      samplePoster("requestPanels")
      guard let page = await artwork?.prepared(leaves: cutouts) else { return nil }
      artwork = page
      self.cutouts = nil
      samplePoster("panelsReady")
    }
    samplePoster("beforeThumbnail")
    let image = await artwork?.thumbnail()
    samplePoster("thumbnail")
    return image
  }

  // The icon and the full PNG borrow the same finished panels.
  func thumbnail() async throws -> UIImage {
    try Task.checkCancellation()
    if let preview {
      guard let image = await preview.value else { throw CocoaError(.fileWriteUnknown) }
      return image
    }
    let job = Task { await prepareIcon() }
    preview = job
    guard let image = await job.value else {
      preview = nil
      throw CocoaError(.fileWriteUnknown)
    }
    return image
  }

  // Borrow only live, immutable panels. An encoded file never keeps a
  // second set of images just in case another language is requested.
  func availablePanels() -> [String: UIImage]? { artwork?.panels }

  func png() async throws -> Data {
    try Task.checkCancellation()
    if deferred {
      // Finish the small render before allocating the PNG row buffers.
      _ = try await thumbnail()
      try Task.checkCancellation()
    }
    if let pending {
      guard let data = await pending.value else { throw CocoaError(.fileWriteUnknown) }
      return data
    }
    guard let artwork else { throw CocoaError(.fileWriteUnknown) }
    let job = Task { await artwork.png() }
    pending = job
    guard let data = await job.value else {
      pending = nil
      throw CocoaError(.fileWriteUnknown)
    }
    // Subsequent requests only need the mapped PNG. Let the panels go.
    self.artwork = nil
    return data
  }
}

private struct PosterIcon: Transferable {
  let file: PosterFile
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .png) { icon in
      let image = try await icon.file.thumbnail()
      guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
      return data
    }
  }
}

private struct PosterShare: Transferable {
  let file: PosterFile
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .png) { try await $0.file.png() }
      .suggestedFileName("Tatata.png")
  }
}

private let recordingPoster = ProcessInfo.processInfo.environment["TATATA_GALLERY_REPLAY"] == "1"
// Only for the explicit gallery replay. The system monitor samples about
// once per second and can miss the entire encode on a fast phone.
func samplePoster(_ stage: String) {
  guard recordingPoster else { return }
  print("PosterTick", stage, CACurrentMediaTime())
  var info = task_vm_info_data_t()
  var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.stride / MemoryLayout<integer_t>.stride)
  let status = withUnsafeMutablePointer(to: &info) { p in
    p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
      task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
    }
  }
  if status == KERN_SUCCESS {
    print("PosterMemory", stage, info.phys_footprint, info.ledger_phys_footprint_peak)
  }
}

#if !targetEnvironment(macCatalyst)
// The gallery may already be a sheet. Observe the poster's own presentation
// instead of walking presenters starting from the carousel's window.
private struct PosterAppearance: UIViewControllerRepresentable {
  @MainActor final class Signal {
    private(set) var ready = false
    func finish() {
      guard !ready else { return }
      ready = true
      samplePoster("sheetReady")
    }
  }
  let signal: Signal
  final class Observer: UIViewController {
    weak var signal: Signal?
    override func loadView() {
      view = UIView()
      view.isUserInteractionEnabled = false
      view.accessibilityElementsHidden = true
    }
    override func viewWillAppear(_ animated: Bool) {
      super.viewWillAppear(animated)
      transitionCoordinator?.animate(alongsideTransition: nil) { [weak self] context in
        guard !context.isCancelled, let self, self.viewIfLoaded?.window != nil else { return }
        samplePoster("sheetTransition")
        self.signal?.finish()
      }
    }
    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      samplePoster("sheetAppeared")
      signal?.finish()
    }
  }
  func makeUIViewController(context: Context) -> Observer {
    let observer = Observer()
    observer.signal = signal
    return observer
  }
  func updateUIViewController(_ observer: Observer, context: Context) {}
}
#endif

private struct PosterPreview: View {
  let designs: [PlantArrangement]
  let saved: [PlantArrangement]
  let titles: [String:String]
  var closeWindowPreview: (() -> Void)? = nil
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  private struct Prepared {
    let thumbnail: UIImage?
    let share: PosterShare
  }
  @State private var result: Prepared?
  @State private var reuseComparison: Bool?
  #if !targetEnvironment(macCatalyst)
  @State private var presentation = PosterAppearance.Signal()
  #endif
  @State private var ready = ""
  @Environment(\.displayScale) private var displayScale
  private func close() {
    if let closeWindowPreview { closeWindowPreview() } else { dismiss() }
  }
  private func printView(_ phase:Double, preview:Bool = false) -> ComparisonPoster {
    ComparisonPoster(designs:designs,saved:saved,titles:titles,plants:studio.plants,language:studio.lang,phase:phase,preview:preview)
  }
  var body: some View {
    let phase = studio.letterPhase
    VStack(spacing:12) {
      HStack {
        LanguageStrip()
        Spacer()
        Button(action:close) { Image(systemName:"xmark").frame(width:44,height:44) }
          .accessibilityLabel(studio.t("close"))
          #if targetEnvironment(macCatalyst)
          .keyboardShortcut(.cancelAction)
          #endif
      }
      GeometryReader { geo in
        let page = printView(phase,preview:true)
        let ratio = min(geo.size.width/page.width,geo.size.height/840)
        let reuse = reuseComparison ?? page.canReuseComparison
        page.previewSized(scale: ratio * displayScale, reuseComparison: reuse)
          .onAppear { reuseComparison = reuse }
          .background { Rectangle().fill(Tone.paper).shadow(color:.black.opacity(0.13),radius:14,y:8) }
          .scaleEffect(ratio)
          .position(x:geo.size.width/2,y:geo.size.height/2)
      }
      Group {
        if let result, ready == studio.lang {
          let label = HStack {
            Image(systemName:"square.and.arrow.up")
            Text(studio.wording("分享海报","Share poster","Condividi poster")).translating(phase)
          }.frame(maxWidth:.infinity,minHeight:46).background(Tone.gold,in:Capsule())
          Group {
            if let thumbnail = result.thumbnail {
              ShareLink(item: result.share, preview: SharePreview("Tatata", image: Image(uiImage: thumbnail))) { label }
            } else {
              ShareLink(item: result.share, preview: SharePreview("Tatata", image: PosterIcon(file: result.share.file))) { label }
            }
          }.disabled(studio.selectedLanguage != ready)
        } else if ready == studio.lang {
          Text(studio.wording("无法生成图片","Could not render image","Immagine non disponibile")).translating(phase)
        } else { ProgressView() }
      }.frame(height:46)
    }.padding(18).background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      #if !targetEnvironment(macCatalyst)
      .background { PosterAppearance(signal: presentation).allowsHitTesting(false) }
      #endif
      .onDisappear {
        result = nil
        ready = ""
        studio.bridge.flow?.restoreHiddenPreviews()
      }
      .task(id:studio.lang) {
        let lang = studio.lang
        let previous = result?.share.file
        result = nil
        ready = ""
        let opened = CACurrentMediaTime()
        samplePoster("opened")
        let clock = ContinuousClock()
        let start = clock.now
        let columns = designs.map(\.textures)
        let leaves = await previous?.unusedCutouts() ?? Resources.PosterLeaves(columns)
        // The drawer can animate while its exact print cutouts are decoded.
        // Leave the opening frames to UIKit. A language change can borrow
        // the original panels, so there is no speculative reload in that case.
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        let deferredIcon = phone || ProcessInfo.processInfo.isMacCatalystApp
        if previous == nil, (2...3).contains(designs.count) {
          do { try await Task.sleep(for: .milliseconds(110)) } catch { return }
          guard !Task.isCancelled, lang == studio.lang else { return }
          let began = CACurrentMediaTime()
          samplePoster("startLeaves")
          await leaves.prepare(columns)
          samplePoster("endLeaves")
          if recordingPoster { print("PosterLeavesMS", Int((CACurrentMediaTime() - began) * 1000)) }
        }
        // Respect the actual sheet completion, with a bounded fallback
        // for hosts which skip child appearance callbacks.
        if previous == nil {
          do {
            #if targetEnvironment(macCatalyst)
            try await clock.sleep(until: start.advanced(by: .milliseconds(320)))
            #else
            let deadline = start.advanced(by: .milliseconds(500))
            while !presentation.ready && clock.now < deadline {
              guard !Task.isCancelled, lang == studio.lang else { return }
              try await clock.sleep(until: min(deadline, clock.now.advanced(by: .milliseconds(16))))
            }
            #endif
          } catch { return }
        }
        guard !Task.isCancelled, lang == studio.lang, designs.count >= 2 else { return }
        // The grid is behind both the comparison and the poster. Keep its
        // geometry and selection, but shed off-screen, unselected leaves.
        let visible = Set(designs.flatMap(\.textures))
        for path in Set(saved.flatMap(\.textures)).subtracting(visible) {
          for size in [ArrangementArt.thumbnailPixels, 780] {
            Resources.discardPreview(path, ArrangementArt.resolution(path, size))
          }
        }
        #if !targetEnvironment(macCatalyst)
        // The carousel retains its visible photos. Release only speculative
        // opposite-face previews while the poster covers the gallery.
        for plant in studio.plants { Resources.discardPreview(plant.preview(!studio.leaves), 880) }
        if UIDevice.current.userInterfaceIdiom == .phone || UIDevice.current.userInterfaceIdiom == .pad {
          samplePoster("beforeTrim")
          let count = studio.bridge.flow?.parkHiddenPreviews() ?? 0
          if ProcessInfo.processInfo.environment["TATATA_GALLERY_REPLAY"] == "1" {
            print("PosterParked", count)
          }
        }
        #endif
        samplePoster("before")
        let started = CACurrentMediaTime()
        guard let page = await printView(0).prepared(reusing: previous, leaves: leaves, deferPanels: phone) else {
          if !Task.isCancelled && lang == studio.lang { ready = lang }
          return
        }
        guard !Task.isCancelled, lang == studio.lang else { return }
        if !page.panels.isEmpty { samplePoster("panelsReady") }
        let file = PosterFile(page, deferred: deferredIcon, cutouts: phone ? leaves : nil)
        if deferredIcon {
          result = Prepared(thumbnail: nil, share: PosterShare(file: file))
        } else {
          let thumbnail = await page.thumbnail()
          samplePoster("thumbnail")
          guard !Task.isCancelled, lang == studio.lang else { return }
          result = thumbnail.map { Prepared(thumbnail: $0, share: PosterShare(file: file)) }
        }
        ready = lang
        guard let result else { return }
        let requested = CACurrentMediaTime()
        if recordingPoster {
          samplePoster("ready")
          print("PosterWallMS", Int((requested - opened) * 1000))
          print("PosterPreparedMS", Int((requested - started) * 1000))
        }
        // On Mac publish the provider first, then resolve the small icon in
        // the background. On a phone only an actual request needs this work.
        if deferredIcon && (!phone || recordingPoster) {
          let thumb = try? await result.share.file.thumbnail()
          if recordingPoster { print("PosterIcon", thumb?.cgImage?.width ?? 0, thumb?.cgImage?.height ?? 0) }
        }
        // Exercise the same provider as the share sheet without sending data.
        if recordingPoster && !Task.isCancelled {
          let encoding = CACurrentMediaTime()
          samplePoster("encoding")
          print("PosterDeferredMS", Int((encoding - requested) * 1000))
          let data = try? await result.share.file.png()
          print("PosterEncodedMS", Int((CACurrentMediaTime() - encoding) * 1000))
          if let data, let source = CGImageSourceCreateWithData(data as CFData, nil),
             let meta = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            print("PosterPixels", meta[kCGImagePropertyPixelWidth] as? Int ?? 0,
                  meta[kCGImagePropertyPixelHeight] as? Int ?? 0)
          }
          samplePoster("encoded")
          print("PosterPNG", data?.count ?? 0)
          fflush(stdout)
        }
      }
  }
}
