import SwiftUI
import UniformTypeIdentifiers

// Both exports draw this page. Index 0 is the jacket. The full 3:4 photograph
// stays inside the mat, including for a long leaf or a custom rotation.
struct FolioPage: View {
  let design: PlantArrangement
  let index: Int
  let total: Int
  let name: String
  let plants: [Plant]
  let language: String
  let phase: Double
  var words: ArrangementEdition
  var exporting = false
  var previewPixels = 780
  var showLegend = true
  static let size = CGSize(width: 540, height: 675)
  var isCover: Bool { index == 0 }
  private func t(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  private var heading: String {
    let fallback = isCover ? t("我的作品册","My portfolio","Il mio portfolio") :
      t("搭配","Design","Opera") + String(format: " %02d", index)
    return words.heading(name.isEmpty ? fallback : name, language: language)
  }
  private var thread: Color {
    guard let rgb = words.colour else { return Tone.ink }
    return Color(uiColor: ThreadColor(rgb: rgb, name: [:]).uiColor)
  }
  private var rule: some View {
    Rectangle().fill(thread).frame(height: 1.4).overlay(Tone.ink.opacity(0.17))
  }
  private var image: some View {
    let width: CGFloat = isCover ? 276 : showLegend ? 291 : 336
    return ArrangementArt(design: design, exporting: exporting, branded: false, previewPixels: previewPixels)
      .frame(width: width, height: width*4/3)
      .overlay(Rectangle().strokeBorder(Tone.ink.opacity(0.14), lineWidth: 0.7))
      .padding(6).background(Tone.paper)
      .overlay(Rectangle().strokeBorder(thread, lineWidth: 1.3))
      .shadow(color: .black.opacity(0.10), radius: 5, y: 3)
  }
  private var text: some View {
    VStack(spacing: 5) {
      Text(verbatim: heading).font(Tone.title(isCover ? 33 : 26))
        .lineLimit(1).minimumScaleFactor(0.39).translating(phase)
      if !words.note.isEmpty {
        Text(verbatim: words.note).font(.system(size: 17))
          .lineLimit(3).minimumScaleFactor(0.69).foregroundStyle(Tone.ink.opacity(0.88))
      }
      if !words.signature.isEmpty {
        Text(verbatim: "— " + words.signature).font(.system(size: 17, design: .serif).italic())
          .lineLimit(1).minimumScaleFactor(0.66)
      }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private var legend: some View {
    HStack(spacing: 9) {
      ForEach(design.displayOrder, id: \.self) { slot in
        if let plant = plants.first(where: { $0.sku == design.leaves[slot] }) {
          VStack(spacing: 5) {
            HStack(spacing: 3) {
              ForEach(Array(plant.palette.prefix(3).enumerated()), id: \.offset) { _, shade in
                Capsule().fill(Color(uiColor: shade.uiColor)).frame(width: 18, height: 6)
                  .overlay(Capsule().strokeBorder(Tone.ink.opacity(0.18), lineWidth: 0.6))
              }
            }
            Text(verbatim: plant.copy(language).name).font(.system(size: 14, design: .serif))
              .lineLimit(2).minimumScaleFactor(0.65).multilineTextAlignment(.center)
              .translating(phase).frame(height: 33, alignment: .top)
          }.frame(maxWidth: .infinity)
        }
      }
    }
  }
  var body: some View {
    ZStack(alignment: .leading) {
      Tone.paper
      Image(uiImage: Resources.image("paper-light.png",1600)).resizable().scaledToFill()
        .frame(width: 540, height: 675).clipped().opacity(isCover ? 0.72 : 0.48)
      Rectangle().fill(thread).frame(width: isCover ? 28 : 10)
        .overlay {
          if isCover {
            Rectangle().strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1.4, dash: [4,3]))
              .padding(.horizontal, 8).padding(.vertical, -4)
          }
        }
      VStack(spacing: 0) {
        if isCover {
          HStack(spacing: 18) {
            rule
            StoryMark().frame(width: 131, height: 32)
            rule
          }.frame(height: 74)
          image
          text.padding(.vertical, 7)
          rule
          HStack {
            Text("TATATA   /   BOTANICAL ATELIER").tracking(1.7)
            Spacer()
            Text(verbatim: String(format: "%02d", total)).monospacedDigit()
          }.font(.system(size: 13, weight: .medium)).frame(height: 49)
        } else {
          HStack {
            StoryMark().frame(width: 89, height: 24)
            Spacer()
            Text(verbatim: String(format: "%02d    /    %02d", index, total))
              .font(.system(size: 16, weight: .medium, design: .serif)).monospacedDigit()
          }.frame(height: 57)
          image
          text.padding(.vertical, 4)
          if showLegend {
            rule
            legend.frame(height: 78)
          } else {
            Capsule().fill(thread).frame(width: 42, height: 2).padding(.bottom, 16)
          }
        }
      }.padding(.leading, isCover ? 58 : 40).padding(.trailing, 30)
    }
    .frame(width: 540, height: 675).foregroundStyle(Tone.ink).clipped()
    .environment(\.dynamicTypeSize, .medium).environment(\.colorScheme, .light)
  }
  @MainActor func bitmap(scale: CGFloat) async -> UIImage? {
    let files = [(design.pot, 1000), ("paper-light.png",1600)] +
      design.textures.map { ($0, ArrangementArt.resolution($0, 1600)) }
    var page = self
    page.exporting = true
    return await Resources.render(files, scale: scale, size: Self.size, opaque: true) { page }
  }
}

struct FolioLayout {
  let book: ArrangementFolio
  let names: [String:String]
  let plants: [Plant]
  let language: String
  let threads: [ThreadColor]

  init(book: ArrangementFolio, names: [String:String], plants: [Plant], language: String) {
    self.book = book
    self.names = names
    self.plants = plants
    self.language = language
    self.threads = book.threads(plants)
  }

  func page(_ index: Int, phase: Double = 0) -> FolioPage? {
    guard (0...book.items.count).contains(index), let cover = book.cover else { return nil }
    let item = index == 0 ? cover : book.items[index-1]
    let caption = index == 0 ? book.jacket : book.captions[item.id] ?? ArrangementEdition(colour: book.jacket.colour)
    return FolioPage(design: item, index: index, total: book.items.count,
                     name: index == 0 ? "" : names[item.id] ?? "", plants: plants,
                     language: language, phase: phase, words: caption.cleaned(threads: threads),
                     showLegend: !book.withoutLegend.contains(item.id))
  }

  // One bounded raster at a time. Use an immutable snapshot, discard an
  // interrupted book, and unlink the scratch PDF once its data is mapped.
  @MainActor func pdf(progress: (Int) -> Void) async throws -> Data {
    try Task.checkCancellation()
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
    defer { try? FileManager.default.removeItem(at: temp) }
    guard let writer = FolioWriter(temp) else { throw CocoaError(.fileWriteUnknown) }
    for i in 0...book.items.count {
      try Task.checkCancellation()
      progress(i)
      guard let sheet = page(i), let image = await sheet.bitmap(scale: 3) else { throw CocoaError(.fileWriteUnknown) }
      try Task.checkCancellation()
      try await writer.append(image)
    }
    try Task.checkCancellation()
    return try await writer.finish(temp, pages: book.items.count + 1)
  }
}

private actor FolioWriter {
  private let context: CGContext
  init?(_ url: URL) {
    var bounds = CGRect(origin: .zero, size: CGSize(width: 540, height: 675))
    guard let ctx = CGContext(url as CFURL, mediaBox: &bounds, nil) else { return nil }
    context = ctx
  }
  func append(_ image: UIImage) throws {
    try Task.checkCancellation()
    try autoreleasepool {
      guard let data = image.jpegData(compressionQuality: 0.95),
            let source = CGDataProvider(data: data as CFData),
            let photo = CGImage(jpegDataProviderSource: source, decode: nil, shouldInterpolate: true,
                                intent: .defaultIntent) else { throw CocoaError(.fileWriteUnknown) }
      context.beginPDFPage(nil)
      context.draw(photo, in: CGRect(x: 0, y: 0, width: 540, height: 675))
      context.endPDFPage()
    }
  }
  func finish(_ url: URL, pages: Int) throws -> Data {
    context.closePDF()
    let data = try Data(contentsOf: url, options: .mappedIfSafe)
    guard let source = CGDataProvider(data: data as CFData), let doc = CGPDFDocument(source),
          doc.numberOfPages == pages else { throw CocoaError(.fileWriteUnknown) }
    return data
  }
}

struct PrintFile: FileDocument {
  static let readableContentTypes = [UTType.pdf, .png, .mpeg4Movie]
  let data: Data
  init(_ data: Data) { self.data = data }
  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
    self.data = data
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
private struct FolioPDF: Transferable {
  let data: Data
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .pdf) { $0.data }.suggestedFileName("Tatata-Portfolio.pdf")
  }
}
private struct FolioPNG: Transferable {
  let data: Data
  let name: String
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .png) { $0.data }.suggestedFileName { $0.name + ".png" }
  }
}

struct FolioReader: View {
  let library: FolioLibrary
  private var names: [String:String] { library.names }
  private var book: ArrangementFolio {
    get { library.book }
    nonmutating set { library.change(newValue) }
  }
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @AppStorage(ArrangementEditions.storageKey) private var stored = Data()
  private var number: Int { library.page }
  @State private var naming = false
  @State private var editing = false
  @State private var enlarged = false
  @State private var single = false
  @State private var job: UUID?
  @State private var completed: Output?
  @State private var progress = 0
  @State private var saving = false
  @State private var failed = false
  @State private var forward = true

  private struct Request: Equatable {
    let book: ArrangementFolio
    let language: String
    let page: Int?
    var name: String { page.map { String(format: "Tatata-%02d", $0) } ?? "Tatata-Portfolio" }
  }
  private struct Output {
    let request: Request
    let bytes: Data
  }
  private var request: Request { Request(book: book, language: studio.lang, page: single ? number : nil) }
  private var layout: FolioLayout {
    FolioLayout(book: book, names: names, plants: studio.plants, language: studio.lang)
  }
  private var motion: Animation { reduce ? .easeOut(duration: 0.15) : .smooth(duration: 0.38) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func turn(_ to: Int) {
    guard number != to, (0...book.items.count).contains(to) else { return }
    forward = to > number
    withAnimation(motion) { library.visit(to) }
  }
  private func move(_ step: Int) {
    guard number > 0, (1...book.items.count).contains(number + step) else { return }
    withAnimation(motion) {
      book.move(book.items[number-1], by: step)
    }
  }
  private func feature(_ item: PlantArrangement) {
    withAnimation(motion) { book.feature(item) }
    turn(0)
  }
  private func accept(_ words: ArrangementEdition, _ page: FolioPage, showLegend: Bool) {
    var next = book
    next.write(words, for: page.isCover ? nil : page.design)
    if !page.isCover { next.setLegend(showLegend, for: page.design) }
    library.change(next)
    withAnimation(motion) { editing = false }
  }
  private func icon(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol).frame(width: 44, height: 44).contentShape(Rectangle())
    }.accessibilityLabel(title)
  }
  private var storedBook: Bool { library.current != nil && !library.dirty }
  private var saveAction: some View {
    let title = storedBook ? t("已保存","Saved","Salvato") : t("保存","Save","Salva")
    return Button { naming = true } label: {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 4) {
          Image(systemName: storedBook ? "checkmark" : "bookmark")
          line(title)
        }.fixedSize().padding(.horizontal, 10)
        Image(systemName: storedBook ? "bookmark.fill" : "bookmark").frame(width: 40)
      }.font(.caption.weight(.medium)).frame(height: 33)
        .background(storedBook ? Tone.ink.opacity(0.08) : Tone.gold, in: Capsule())
        .frame(height: 44)
    }.accessibilityLabel(storedBook ? t("已保存，另存副本","Saved, create a copy","Salvato, crea una copia") : title)
  }
  private var top: some View {
    HStack(spacing: 0) {
      LanguageStrip()
      Spacer(minLength: 3)
      saveAction
      icon("plus.magnifyingglass", t("放大本页","Zoom in","Ingrandisci")) {
        withAnimation(motion) { enlarged = true }
      }
      icon("xmark", studio.t("close")) { dismiss() }.keyboardShortcut(.cancelAction)
    }
  }
  private var pageTransition: AnyTransition {
    if reduce { return .opacity }
    let distance: CGFloat = forward ? 25 : -25
    return .asymmetric(insertion: .opacity.combined(with: .offset(x: distance)),
                       removal: .opacity.combined(with: .offset(x: -distance)))
  }
  private func preview(_ page: FolioPage) -> some View {
    GeometryReader { geo in
      ZStack {
        page.id(page.isCover ? "jacket" : page.design.id)
          .shadow(color: .black.opacity(0.15), radius: 11, y: 6)
          .scaleEffect(min((geo.size.width-10)/540, max(0,geo.size.height-14)/675))
          .transition(pageTransition)
      }.frame(width: geo.size.width, height: geo.size.height)
    }.clipped().contentShape(Rectangle())
      .onTapGesture { withAnimation(motion) { enlarged = true } }
      .gesture(DragGesture(minimumDistance: 16).onEnded { value in
        let dx = value.translation.width
        guard abs(dx) > abs(value.translation.height),
              abs(dx) > 46 || abs(value.predictedEndTranslation.width) > 92 else { return }
        turn(number + (dx < 0 ? 1 : -1))
      })
      .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
      .accessibilityLabel(t("放大本页","Zoom in","Ingrandisci"))
      .accessibilityAction { enlarged = true }
  }
  private func pageLabel(_ i: Int) -> String {
    i == 0 ? t("封面","Cover","Copertina") : String(format: "%02d", i)
  }
  private var navigation: some View {
    HStack(spacing: 2) {
      icon("chevron.left", t("上一页","Previous page","Pagina precedente")) { turn(number-1) }
        .disabled(number == 0).opacity(number == 0 ? 0.3 : 1)
      GeometryReader { geo in
        let compact = geo.size.width < 230
        ScrollViewReader { reader in
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
              ForEach(0...book.items.count, id: \.self) { i in
                Button { turn(i) } label: {
                  line(pageLabel(i)).font(.subheadline.weight(.medium).monospacedDigit())
                    .padding(.horizontal, compact ? 4 : 10)
                    .frame(minWidth: compact ? 36 : 42, minHeight: 34)
                    .background(number == i ? Tone.gold : Tone.ink.opacity(0.045), in: Capsule())
                    .frame(minHeight: 44).contentShape(Rectangle())
                }.id(i).accessibilityAddTraits(number == i ? .isSelected : [])
              }
            }
            .frame(minWidth: geo.size.width)
          }.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onAppear { reader.scrollTo(number, anchor: .center) }
            .onChange(of: number) { _, i in withAnimation(motion) { reader.scrollTo(i, anchor: .center) } }
        }
      }
      icon("chevron.right", t("下一页","Next page","Pagina seguente")) { turn(number+1) }
        .disabled(number == book.items.count).opacity(number == book.items.count ? 0.3 : 1)
    }.frame(height: 44)
  }
  private func tools(_ page: FolioPage) -> some View {
    HStack(spacing: 4) {
      if !page.isCover {
        icon("arrow.left", t("前移一页","Move earlier","Sposta prima")) { move(-1) }
          .disabled(number == 1).opacity(number == 1 ? 0.3 : 1)
        icon("arrow.right", t("后移一页","Move later","Sposta dopo")) { move(1) }
          .disabled(number == book.items.count).opacity(number == book.items.count ? 0.3 : 1)
        let chosen = page.design.id == book.coverID
        Button { feature(page.design) } label: {
          HStack(spacing: 4) {
            Image(systemName: chosen ? "checkmark" : "book.closed")
            line(chosen ? pageLabel(0) : t("设为封面","Set cover","In copertina"))
          }.frame(maxWidth: .infinity, minHeight: 44)
        }.accessibilityAddTraits(chosen ? .isSelected : [])
      }
      Button { withAnimation(motion) { editing = true } } label: {
        HStack(spacing: 5) {
          Image(systemName: "pencil")
          line(page.isCover ? t("定制封面","Edit cover","Modifica copertina") : t("题字","Text","Dedica"))
        }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 44)
          .background(Tone.ink.opacity(0.075), in: Capsule())
      }
    }.font(.subheadline.weight(.medium)).frame(height: 44)
  }
  private var shareLabel: some View {
    HStack(spacing: 7) {
      Image(systemName: "square.and.arrow.up")
      line(t("分享","Share","Condividi") + (single ? " PNG" : " PDF"))
    }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
  }
  private var export: some View {
    VStack(spacing: 8) {
      ChoiceRail(labels: [t("整册 PDF","Book PDF","Libro PDF"),t("本页 PNG","Page PNG","Pagina PNG")],
                 selected: single ? 1 : 0, phase: studio.letterPhase) { i in
        withAnimation(motion) { single = i == 1 }
      }
      ZStack {
        if job != nil {
          HStack {
            ProgressView(value: Double(progress), total: Double(single ? 1 : book.items.count + 1)).tint(Tone.ink)
            if !single {
              Text("\(progress+1) / \(book.items.count+1)").monospacedDigit().font(.footnote)
            }
            Button { job = nil } label: {
              line(t("取消","Cancel","Annulla")).padding(.horizontal, 9).frame(minHeight: 44)
            }
          }
        } else if let output = completed, output.request == request {
          HStack(spacing: 9) {
            icon("folder", t("保存到文件","Save to Files","Salva su File")) { saving = true }
              .background(Tone.ink.opacity(0.075), in: Circle())
            if single {
              ShareLink(item: FolioPNG(data: output.bytes, name: request.name),
                        preview: SharePreview("Tatata")) { shareLabel }
            } else {
              ShareLink(item: FolioPDF(data: output.bytes), preview: SharePreview("Tatata")) { shareLabel }
            }
          }
        } else {
          Button { start() } label: {
            HStack(spacing: 7) {
              Image(systemName: single ? "photo" : "book")
              line(single ? t("生成本页 PNG","Create PNG","Crea PNG") :
                    t("生成作品册 PDF","Create PDF","Crea PDF"))
            }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
          }
        }
      }.frame(height: 46)
    }.disabled(studio.selectedLanguage != studio.lang)
  }
  private func start() {
    completed = nil
    progress = 0
    job = UUID()
  }
  private func generate(_ id: UUID) async {
    let key = request
    let snapshot = layout
    defer { if job == id { job = nil } }
    do {
      let data: Data
      if let index = key.page {
        guard let image = await snapshot.page(index)?.bitmap(scale: 4),
              let png = await image.cardPNG() else { throw CocoaError(.fileWriteUnknown) }
        data = png
      } else {
        data = try await snapshot.pdf { page in if id == job { progress = page } }
      }
      guard !Task.isCancelled, id == job, key == request else { return }
      completed = Output(request: key, bytes: data)
    } catch {
      if !Task.isCancelled && id == job && key == request { failed = true }
    }
  }
  private func controls(_ page: FolioPage) -> some View {
    VStack(spacing: 8) {
      navigation
      tools(page)
      export
    }.frame(maxWidth: 490)
  }
  private func reader(_ page: FolioPage) -> some View {
    GeometryReader { geo in
      let wide = geo.size.width > 606 && geo.size.width > geo.size.height * 1.06
      VStack(spacing: 6) {
        top
        if wide {
          HStack(spacing: 14) {
            preview(page)
            ScrollView(showsIndicators: false) { controls(page) }.scrollBounceBehavior(.basedOnSize)
              .frame(width: min(440, geo.size.width*0.52), height: min(218, max(1,geo.size.height-50)))
          }
        } else {
          preview(page)
          controls(page)
        }
      }.frame(maxWidth: 850).frame(maxWidth: .infinity)
    }.padding(.horizontal, 18).padding(.vertical, 8)
  }
  // Explicit local replay with temporary designs. Never present the share
  // sheet or save a book to the user's files.
  private func replay() async throws {
    guard studio.replayingFolio else { return }
    func wait(_ ms: Int) async throws { try await Task.sleep(for: .milliseconds(ms)) }
    try await wait(700)
    turn(2)
    try await wait(500)
    let selected = book.items[1]
    move(-1)
    try await wait(480)
    guard number == 1, book.items.first == selected else { return }
    book.write(ArrangementEdition(title: "Luna"), for: selected)
    feature(selected)
    try await wait(540)
    guard number == 0, book.cover == selected else { return }
    print("FolioReplay moved and featured"); fflush(stdout)
    editing = true
    while editing { try await wait(140) }
    try await wait(420)
    guard studio.lang == "it", book.jacket.note == "灯影落在叶间。",
          library.archive.directory.lastPathComponent.hasPrefix("TatataFolioReplay-") else { return }
    try library.saveAs("Finestra")
    book.setLegend(false, for: selected)
    turn(1)
    try await wait(480)
    let other = FolioLibrary()
    other.configure(plants: studio.plants, titles: [:], archive: library.archive)
    guard let saved = other.records.first, saved.book == book, saved.page == 1,
          layout.page(1)?.showLegend == false else { return }
    other.open(saved)
    try other.rename(saved, to: "Erbario")
    guard let renamed = other.current else { return }
    try other.duplicate(renamed, as: "Copia")
    var copy = other.book
    copy.move(selected, by: 1)
    copy.setLegend(true, for: selected)
    other.change(copy)
    guard other.page == 2, !other.dirty, let separate = other.current, separate.book != book else { return }
    try other.remove(separate)
    library.refresh()
    guard library.records == [renamed], renamed.book == book else { return }
    library.open(renamed)
    turn(0)
    try await wait(540)
    print("BooksReplay save reopen rename copy delete"); fflush(stdout)
    start()
    while job != nil && progress == 0 { try await wait(15) }
    job = nil
    try await wait(230)
    guard completed == nil else { return }
    print("FolioReplay cancelled"); fflush(stdout)
    start()
    while job != nil { try await wait(80) }
    guard let output = completed, output.request == request, let source = CGDataProvider(data: output.bytes as CFData),
          let pdf = CGPDFDocument(source), pdf.numberOfPages == 4 else { return }
    for i in 1...4 {
      guard let sheet = pdf.page(at: i), sheet.getBoxRect(.mediaBox).size == FolioPage.size else { return }
    }
    print("FolioReplay PDF",pdf.numberOfPages,output.bytes.count); fflush(stdout)
    turn(1)
    try await wait(500)
    guard completed?.request == request else { return }
    studio.translate(to: "zh", reduce: reduce)
    try await wait(1080)
    guard studio.lang == "zh", completed == nil else { return }
    single = true
    try await wait(370)
    start()
    while job != nil { try await wait(80) }
    guard let image = completed, image.request == request, let decoded = UIImage(data: image.bytes)?.cgImage,
          decoded.width == 2160 && decoded.height == 2700 else { return }
    print("FolioReplay PNG",decoded.width,decoded.height,image.bytes.count); fflush(stdout)
    turn(3)
    try await wait(580)
    guard completed == nil else { return }
    enlarged = true
    try await wait(1550)
    enlarged = false
    try await wait(490)
    print("FolioReplay language and page invalidation"); fflush(stdout)
    dismiss()
  }
  var body: some View {
    ZStack {
      if let page = layout.page(number, phase: studio.letterPhase) {
        if editing {
          EditionEditor(design: page.design, savedName: page.name, threads: book.threads(studio.plants),
                        saved: false, folio: page,
                        existingPrint: page.isCover || studio.replayingFolio ? nil : ArrangementEditions(stored).entries[page.design.id],
                        draft: page.words, remember: false, showLegend: page.showLegend,
                        apply: { value, _, legend in accept(value, page, showLegend: legend) },
                        cancel: { withAnimation(motion) { editing = false } }).transition(.opacity)
        } else if enlarged, let still = layout.page(number) {
          FolioZoom(page: still) { withAnimation(motion) { enlarged = false } }.transition(.opacity)
        } else {
          reader(page).transition(.opacity)
        }
      }
    }.background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .interactiveDismissDisabled(editing)
      .sheet(isPresented: $naming) {
        FolioNameForm(book: book, names: names, mode: library.current == nil ? .create : .copy,
                      name: library.current == nil ? book.jacket.title : "") { name in
          try library.saveAs(name)
          naming = false
        } cancel: { naming = false }
        .environmentObject(studio)
      }
      .alert(t("改动还没保存","Changes not saved","Modifiche non salvate"),
             isPresented: Binding(get: { library.failed }, set: { library.failed = $0 })) {
        Button { naming = true } label: { line(t("另存为副本","Save a copy","Salva una copia")) }
        Button(role: .cancel) {} label: { line(studio.t("close")) }
      } message: {
        Text(t("原文件可能已更改。可将当前内容另存为副本。",
               "The original may have changed. Save a copy to keep your edits.",
               "L’originale potrebbe essere cambiato. Salva una copia per conservare le modifiche."))
      }
      .task { try? await replay() }
      .onChange(of: request) { _, _ in job = nil; completed = nil }
      .task(id: job) { if let job { await generate(job) } }
      .fileExporter(isPresented: $saving, document: completed.map { PrintFile($0.bytes) },
                    contentType: single ? .png : .pdf, defaultFilename: request.name) {
        if case .failure(let issue) = $0, (issue as? CocoaError)?.code != .userCancelled { failed = true }
      }
      .alert(t("无法生成或保存文件","Could not create or save the file","Impossibile creare o salvare il file"),
             isPresented: $failed) { Button("OK") {} }
  }
}

private struct FolioZoom: View {
  let page: FolioPage
  let close: () -> Void
  @EnvironmentObject private var studio: Studio
  @State private var image: UIImage?
  @State private var failed = false
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("2160 × 2700").font(.subheadline.monospacedDigit())
        Spacer()
        Button(action: close) { Image(systemName: "xmark").frame(width: 44, height: 44) }
          .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      }.padding(.horizontal, 18)
      ZStack {
        if let image { CardMagnifier(image: image).transition(.opacity) }
        else if failed {
          Text(studio.wording("无法生成图片","Could not render image","Immagine non disponibile"))
            .translating(studio.letterPhase)
        } else { ProgressView() }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }.task {
      let loaded = await page.bitmap(scale: 4)
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.16)) { image = loaded; failed = loaded == nil }
    }
  }
}
