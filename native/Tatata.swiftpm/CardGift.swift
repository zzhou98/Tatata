import SwiftUI
import UniformTypeIdentifiers
#if !targetEnvironment(macCatalyst)
import Photos
#endif

// Only a combined picture includes the desk. Both printable faces keep their
// original corners, artwork, paper trim and QR selection.
private struct GiftSpread: View {
  let request: GiftRequest
  let draft: FlowerDraft

  private func side(_ back: Bool) -> some View {
    let face = request.face(draft, back: back)
    return FlowerPrint(draft: face, back: back, format: face.tall ? 1 : 0, exporting: true)
      .frame(width: 360, height: face.height)
      .background {
        // Cast one shadow from the stock, keeping the lettering and QR clean.
        RoundedRectangle(cornerRadius: face.collection == .flat ? 0 : 15, style: .continuous)
          .inset(by: 0.5).fill(Tone.paper)
          .shadow(color: .black.opacity(0.13), radius: 2, x: 0.6, y: 1.8)
          .shadow(color: Tone.ink.opacity(0.16), radius: 9, x: 3, y: 7)
      }
  }
  var body: some View {
    let layout = request.layout == .horizontal
      ? AnyLayout(HStackLayout(spacing: GiftRequest.gap))
      : AnyLayout(VStackLayout(spacing: GiftRequest.gap))
    let size = request.size(draft)
    layout {
      side(false)
      side(true)
    }
    .frame(width: size.width, height: size.height)
    .background {
      DeskBlend(animatableData: .init(draft.desk == .loom ? 1 : 0, draft.desk == .cotton ? 1 : 0),
                reduced: true, paper: Resources.image("paper-light.png", 1600))
    }
    .environment(\.colorScheme, .light)
  }
}

// Write and release each face before requesting the next. The two preview
// images come from the finished PDF, including its page sizes and order.
private actor GiftWriter {
  private let context: CGContext
  private let box: CGRect
  init?(_ url: URL, size: CGSize) {
    var page = CGRect(origin: .zero, size: size)
    guard let ctx = CGContext(url as CFURL, mediaBox: &page, nil) else { return nil }
    context = ctx
    box = page
  }
  func append(_ image: UIImage) throws {
    try Task.checkCancellation()
    guard let bitmap = image.cgImage, image.imageOrientation == .up else { throw CocoaError(.fileWriteUnknown) }
    context.beginPDFPage(nil)
    context.draw(bitmap, in: box)
    context.endPDFPage()
  }
  func finish(_ url: URL, request: GiftRequest) throws -> GiftPrint {
    context.closePDF()
    try Task.checkCancellation()
    let data = try Data(contentsOf: url, options: .mappedIfSafe)
    guard let source = CGDataProvider(data: data as CFData), let doc = CGPDFDocument(source),
          doc.numberOfPages == 2, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    func preview(_ index: Int) throws -> UIImage {
      try Task.checkCancellation()
      guard let page = doc.page(at: index), page.getBoxRect(.mediaBox) == box,
            let bitmap = CGContext(data: nil, width: Int(box.width) * 3, height: Int(box.height) * 3,
                                   bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        throw CocoaError(.fileReadCorruptFile)
      }
      bitmap.scaleBy(x: 3, y: 3)
      bitmap.drawPDFPage(page)
      guard let photo = bitmap.makeImage() else { throw CocoaError(.fileReadCorruptFile) }
      return UIImage(cgImage: photo)
    }
    return try GiftPrint(request: request, first: preview(1), second: preview(2), pdf: data)
  }
}

struct GiftPrint: Identifiable {
  let id = UUID()
  let request: GiftRequest
  let first: UIImage
  var second: UIImage?
  var pdf: Data?
  var movie: GiftMovie?

  @MainActor static func make(_ request: GiftRequest, from draft: FlowerDraft,
                              progress: @escaping @MainActor (Double) -> Void = { _ in }) async throws -> GiftPrint {
    try Task.checkCancellation()
    guard request.accepts(draft) else { throw CocoaError(.fileWriteUnknown) }
    let front = request.face(draft, back: false)
    let size = request.size(draft)
    switch request.layout {
    case .portraitVideo, .squareVideo:
      return try await GiftMovie.make(request, card: draft, progress: progress)
    case .front, .note:
      let face = request.face(draft, back: request.layout == .note)
      guard let image = await FlowerPrint.render(face) else { throw CocoaError(.fileWriteUnknown) }
      return GiftPrint(request: request, first: image)
    case .horizontal, .vertical:
      guard !front.code || StudioCode.image(front.collection, instagram: front.instagram) != nil else {
        throw CocoaError(.fileWriteUnknown)
      }
      var files = FlowerPrint.assets(front)
      if !files.contains(where: { $0.0 == "paper-light.png" }) { files.append(("paper-light.png", 1600)) }
      let image = await Resources.render(files, scale: GiftRequest.printScale, size: size,
                                         opaque: true, sections: 4) {
        GiftSpread(request: request, draft: draft)
      }
      guard let image else { throw CocoaError(.fileWriteUnknown) }
      return GiftPrint(request: request, first: image)
    case .pdf:
      let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
      defer { try? FileManager.default.removeItem(at: url) }
      guard let writer = GiftWriter(url, size: size) else { throw CocoaError(.fileWriteUnknown) }
      for back in [false, true] {
        try Task.checkCancellation()
        let face = request.face(draft, back: back)
        guard let image = await FlowerPrint.render(face, scale: GiftRequest.printScale) else {
          throw CocoaError(.fileWriteUnknown)
        }
        try await writer.append(image)
      }
      return try await writer.finish(url, request: request)
    }
  }
}

private struct GiftPDF: Transferable {
  let data: Data
  let filename: String
  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .pdf) { $0.data }.suggestedFileName { $0.filename }
  }
}

struct FlowerReview: View {
  let output: FlowerOutput
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var language: String
  @State private var phase = CardLanguage()
  @State private var format = 0
  @State private var back: Bool
  @State private var stacked: Bool
  @State private var page = 0
  @State private var square: Bool
  @State private var reveal = false
  @State private var progress = 0.0
  @State private var rendered: GiftPrint
  @State private var failure: GiftRequest?
  @State private var retry = 0
  @State private var writing = false
  @State private var document: PrintFile?
  @State private var saving = false
  @State private var saved: UUID?
  @State private var error = false

  init(output: FlowerOutput) {
    self.output = output
    _language = State(initialValue: output.draft.language)
    _back = State(initialValue: output.draft.back)
    _square = State(initialValue: output.draft.collection == .textile)
    _stacked = State(initialValue: output.draft.collection == .textile)
    _rendered = State(initialValue: GiftPrint(request: GiftRequest(output.draft), first: output.image))
  }
  private var request: GiftRequest {
    let layout: GiftRequest.Layout
    switch format {
    case 1: layout = stacked ? .vertical : .horizontal
    case 2: layout = .pdf
    case 3: layout = square ? .squareVideo : .portraitVideo
    default: layout = back ? .note : .front
    }
    return GiftRequest(layout, language, reveal: reveal)
  }
  private struct Job: Equatable {
    let request: GiftRequest
    let retry: Int
  }
  private var job: Job { Job(request: request, retry: retry) }
  private var fileName: String { request.filename(output.draft) }
  private var valid: Bool { request.accepts(output.draft) }
  private var ready: Bool { rendered.request == request && valid && phase.pending == nil }
  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.35) }
  private var secondary: Int {
    switch format {
    case 1: return stacked ? 1 : 0
    case 2: return page
    case 3: return square ? 1 : 0
    default: return back ? 1 : 0
    }
  }
  private var fileType: UTType {
    if request.layout.video { return .mpeg4Movie }
    return format == 2 ? .pdf : .png
  }

  private func t(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(phase.progress).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func changeLanguage(_ target: String) {
    phase.change(to: target, from: language, reduce: reduce) { language = $0 }
  }
  private func choose(_ index: Int) {
    if format == 0 { back = index == 1 }
    else if format == 1 { stacked = index == 1 }
    else if format == 3 { square = index == 1 }
    else { page = index }
  }
  private var options: [String] {
    switch format {
    case 1: return [t("并排", "Side by side", "Affiancati"), t("上下", "Stacked", "In verticale")]
    case 2: return [t("1 · 正面", "1 · Front", "1 · Fronte"), t("2 · 赠言", "2 · Note", "2 · Retro")]
    case 3: return [t("竖屏", "Portrait", "Verticale") + " 9∶16", t("方形", "Square", "Quadrato") + " 1∶1"]
    default: return [t("正面", "Front", "Fronte"), t("赠言", "Note", "Retro")]
    }
  }
  private var choices: some View {
    VStack(spacing: 9) {
      ChoiceRail(labels: [t("单面", "One side", "Un lato"), t("双面合图", "Both sides", "Due lati"), "PDF",
                          t("视频", "Video", "Video")],
                 selected: format, phase: phase.progress, labelInset: 4) { format = $0 }
      ChoiceRail(labels: options, selected: secondary, phase: phase.progress, labelInset: 4, select: choose)
        .id(format).transition(.opacity)
      if format == 3 {
        ChoiceRail(labels: [t("直接翻面", "Turn only", "Solo giro"),
                            t("纸封揭幕", "Paper sleeve", "Custodia di carta")],
                   selected: reveal ? 1 : 0, phase: phase.progress, labelInset: 4) { reveal = $0 == 1 }
          .transition(.opacity)
      }
    }.animation(motion, value: format)
  }
  private var displayed: UIImage { page == 1 ? (rendered.second ?? rendered.first) : rendered.first }
  private var art: some View {
    ZStack {
      if valid && failure != request && request.layout.video {
        if let movie = rendered.movie, rendered.request == request {
          let size = request.size(output.draft)
          GiftMoviePlayer(movie: movie, autoplay: !reduce)
            .id(rendered.id).aspectRatio(size.width / size.height, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .transition(.opacity)
        } else {
          VStack(spacing: 14) {
            Image(systemName: "film").font(.title2)
            line(t("正在生成礼卡视频", "Creating card video", "Creazione del video"))
            ProgressView(value: progress).tint(Tone.ink).frame(maxWidth: 188)
          }.padding(16).transition(.opacity)
        }
      } else if valid && failure != request {
        CardMagnifier(image: displayed)
          .id(displayed).transition(.opacity)
          .accessibilityLabel(output.draft.plant.copy(rendered.request.language).name)
          .opacity(rendered.request == request ? 1 : 0.24)
          .allowsHitTesting(ready).accessibilityHidden(!ready)
        if rendered.request != request {
          ProgressView().padding(14).background(Tone.paper, in: Circle())
        }
      } else {
        VStack(spacing: 12) {
          Image(systemName: valid ? "exclamationmark.circle" : "pencil")
          Text(valid ? t("礼卡暂未生成", "Couldn’t create the card", "Creazione non riuscita")
               : t("请返回检查收件人和赠言的长度，再生成带赠言的礼卡。",
                   "Go back and check the recipient and note lengths before including the note.",
                   "Torna indietro e controlla la lunghezza del nome e del messaggio."))
            .translating(phase.progress).multilineTextAlignment(.center)
          Button {
            if valid { retry += 1 } else { dismiss() }
          } label: {
            line(valid ? t("重试", "Retry", "Riprova") : t("返回编辑", "Edit card", "Modifica"))
              .font(.headline).padding(.horizontal, 18).frame(height: 44).background(Tone.gold, in: Capsule())
          }
        }.padding(16)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
      .animation(motion, value: rendered.id)
      .animation(motion, value: page)
      .animation(motion, value: request)
  }

  private var details: String {
    if !valid || failure == request { return "" }
    if !ready { return t("准备中…", "Preparing…", "Preparazione…") }
    if saved == rendered.id { return t("已保存到相册", "Saved to Photos", "Salvato in Foto") }
    if request.layout.video {
      let size = request.size(output.draft)
      return "\(Int(size.width)) × \(Int(size.height)) · \(GiftTurn.fps) fps · \(request.movieSeconds) " + t("秒 · 含赠言", "s · Includes note", "s · Con dedica")
    }
    if format == 2 {
      return t("两页 PDF · 正面在前，赠言在后", "2 pages · Front, then note", "2 pagine · Fronte e messaggio")
    }
    let dimensions = "\(rendered.first.cgImage?.width ?? 0) × \(rendered.first.cgImage?.height ?? 0)"
    return format == 1 ? dimensions + t(" · 含赠言", " · Includes note", " · Con messaggio") : dimensions + " px"
  }

  private func writeFile() async {
    guard ready, !writing, !saving else { return }
    writing = true
    defer { writing = false }
    let result = rendered
    let bytes: Data?
    if let movie = result.movie {
      bytes = try? Data(contentsOf: movie.url, options: .mappedIfSafe)
    } else if let pdf = result.pdf { bytes = pdf } else { bytes = await result.first.cardPNG() }
    guard !Task.isCancelled, ready, result.id == rendered.id else { return }
    guard let bytes else { error = true; return }
    document = PrintFile(bytes)
    saving = true
  }
  #if !targetEnvironment(macCatalyst)
  private func savePhoto() async {
    let result = rendered
    guard ready, !writing, !saving, result.pdf == nil, saved != result.id else { return }
    writing = true
    defer { writing = false }
    let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    guard status == .authorized || status == .limited else { error = true; return }
    let bytes: Data?
    if let movie = result.movie {
      bytes = try? Data(contentsOf: movie.url, options: .mappedIfSafe)
    } else { bytes = await result.first.cardPNG() }
    guard let data = bytes else { error = true; return }
    guard ready, result.id == rendered.id else { return }
    let kind: PHAssetResourceType = result.movie == nil ? .photo : .video
    do {
      try await PHPhotoLibrary.shared().performChanges {
        PHAssetCreationRequest.forAsset().addResource(with: kind, data: data, options: nil)
      }
      saved = result.id
    } catch { self.error = true }
  }
  #endif
  private var shareLabel: some View {
    HStack(spacing: 7) {
      Image(systemName: "square.and.arrow.up")
      line(t("分享", "Share", "Condividi") + (request.layout.video ? " MP4" : format == 2 ? " PDF" : " PNG"))
    }.font(.headline).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46)
      .background(Tone.gold, in: Capsule())
  }
  private var actions: some View {
    HStack(spacing: 10) {
      Button { Task { await writeFile() } } label: {
        HStack(spacing: 6) {
          Image(systemName: "folder")
          #if targetEnvironment(macCatalyst)
          line(t("存储", "Save", "Salva"))
          #endif
        }.frame(minWidth: 44, minHeight: 44)
      }.accessibilityLabel(t("保存到文件", "Save to Files", "Salva su File"))
      #if !targetEnvironment(macCatalyst)
      if format != 2 {
        Button { Task { await savePhoto() } } label: {
          Image(systemName: saved == rendered.id ? "checkmark" : "photo.badge.plus")
            .frame(width: 44, height: 44)
        }.disabled(saved == rendered.id)
          .accessibilityLabel(t("保存到相册", "Save to Photos", "Salva in Foto"))
      }
      #endif
      Group {
        if ready, let movie = rendered.movie {
          ShareLink(item: GiftMovieShare(movie: movie, filename: fileName + ".mp4"),
                    preview: SharePreview("Tatata", image: Image(uiImage: rendered.first))) {
            shareLabel
          }
        } else if ready, let pdf = rendered.pdf {
          ShareLink(item: GiftPDF(data: pdf, filename: fileName + ".pdf"), preview: SharePreview("Tatata")) {
            shareLabel
          }
        } else if ready {
          ShareLink(item: CardShare(image: rendered.first, name: fileName + ".png"),
                    preview: SharePreview("Tatata", image: Image(uiImage: rendered.first))) {
            shareLabel
          }
        } else {
          shareLabel.opacity(0.42).accessibilityHidden(true)
        }
      }.id(rendered.id)
    }.disabled(!ready).opacity(writing ? 0.25 : 1)
      .overlay { if writing { ProgressView() } }
  }

  private var controls: some View {
    VStack(spacing: 7) {
      choices
      line(details).font(.footnote.monospacedDigit()).frame(height: 22).foregroundStyle(Tone.ink.opacity(0.78))
      actions
    }.frame(maxWidth: 440).animation(motion, value: format)
  }
  private var header: some View {
    HStack(spacing: 4) {
      line(t("花语礼卡", "Gift card", "Biglietto")).font(Tone.title(24))
      Spacer(minLength: 0)
      CardLanguageStrip(phase: phase, language: language, select: changeLanguage)
      Button { dismiss() } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.keyboardShortcut(.cancelAction).accessibilityLabel(t("关闭", "Close", "Chiudi"))
    }
  }

  private func prepare(_ target: Job) async {
    guard job == target else { return }
    failure = nil
    progress = 0
    guard valid, rendered.request != target.request else { return }
    do {
      try await Task.sleep(for: .milliseconds(130))
      let result: GiftPrint
      if target.request == GiftRequest(output.draft) {
        result = GiftPrint(request: target.request, first: output.image)
      } else {
        result = try await GiftPrint.make(target.request, from: output.draft) { fraction in
          guard job == target, !Task.isCancelled else { return }
          progress = fraction
        }
      }
      try Task.checkCancellation()
      guard job == target else { return }
      rendered = result
    } catch {
      if !Task.isCancelled && job == target { failure = target.request }
    }
  }

  var body: some View {
    let target = job
    GeometryReader { geo in
      let wide = geo.size.width > geo.size.height && geo.size.width >= 520
      let previewWidth = max(260, min(950, (geo.size.height - 92) * 1.05))
      let layout = wide ? AnyLayout(HStackLayout(spacing: 20)) : AnyLayout(VStackLayout(spacing: 16))
      VStack(spacing: 12) {
        header
        layout {
          art.shadow(color: .black.opacity(request.layout.paired ? 0.09 : output.draft.collection == .flat ? 0 : 0.15),
                     radius: 11, y: 6)
          if wide {
            PageScroll(indicators: true) {
              controls.frame(minHeight: max(0, geo.size.height - 96))
            }.scrollBounceBehavior(.basedOnSize).frame(width: min(340, geo.size.width * 0.44))
          } else {
            controls.fixedSize(horizontal: false, vertical: true)
          }
        }
      }.frame(maxWidth: wide ? previewWidth + 360 : .infinity)
        .padding(geo.size.width < 370 ? 12 : 18).frame(maxWidth: .infinity)
    }
    .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(.plain)
    .background { CardDesk(surface: request.layout.paired ? .plain : output.draft.desk) }
    .preferredColorScheme(.light)
    .disabled(writing || saving).interactiveDismissDisabled(writing || saving)
    .task { try? await replayGift() }
    .task(id: target) { await prepare(target) }
    .onDisappear { phase.generation += 1 }
    .fileExporter(isPresented: $saving, document: document, contentType: fileType,
                  defaultFilename: fileName) {
      if case .failure(let issue) = $0, (issue as? CocoaError)?.code != .userCancelled { error = true }
      document = nil
    }
    .alert(t("无法保存，请检查权限或尝试保存到文件。", "Couldn’t save. Check permissions or try Files.",
             "Salvataggio non riuscito. Controlla i permessi o prova File."), isPresented: $error) {
      Button("OK") {}
    }
  }
}

// Local QA only. No photo library, file picker or share service is invoked.
private extension FlowerReview {
  func replayGift() async throws {
    let env = ProcessInfo.processInfo.environment
    guard env["TATATA_RETURN_REPLAY"] == "1", env["TATATA_GIFT_REPLAY"] == "1" else { return }
    func loaded(_ layout: GiftRequest.Layout, _ locale: String, reveal: Bool = false) async throws -> Bool {
      for _ in 0..<350 {
        try await Task.sleep(for: .milliseconds(100))
        if ready && rendered.request == GiftRequest(layout, locale, reveal: reveal) { return true }
      }
      return false
    }
    guard try await loaded(.front, "zh"), rendered.first === output.image else { return }
    format = 1
    try await Task.sleep(for: .milliseconds(200))
    choose(1)
    guard try await loaded(.vertical, "zh"), rendered.first.cgImage?.width == 1728,
          rendered.first.cgImage?.height == 4992 else { return }
    print("GiftReplay interrupted stack 1728 4992"); fflush(stdout)
    choose(0)
    guard try await loaded(.horizontal, "zh"), let data = await rendered.first.cardPNG(),
          let encoded = UIImage(data: data), encoded.cgImage?.width == 3264,
          encoded.cgImage?.height == 2592 else { return }
    print("GiftReplay pair PNG 3264 2592"); fflush(stdout)
    changeLanguage("en")
    changeLanguage("it")
    guard try await loaded(.horizontal, "it") else { return }
    let note = request.face(output.draft, back: true)
    guard note.cleanName == "Ada", note.cleanNote == "Buon viaggio,\ncon affetto.",
          output.draft.language == "zh", !fileName.contains("Ada") else { return }
    print("GiftReplay rapid zh en it personal text intact"); fflush(stdout)
    format = 2
    guard try await loaded(.pdf, "it"), let bytes = rendered.pdf,
          let provider = CGDataProvider(data: bytes as CFData),
          let doc = CGPDFDocument(provider), doc.numberOfPages == 2 else { return }
    let id = rendered.id
    choose(1)
    try await Task.sleep(for: .milliseconds(450))
    guard displayed === rendered.second, rendered.id == id else { return }
    print("GiftReplay PDF 2 same file"); fflush(stdout)
    format = 0
    choose(1)
    guard try await loaded(.note, "it"), rendered.pdf == nil else { return }
    changeLanguage("zh")
    choose(0)
    guard try await loaded(.front, "zh"), rendered.first === output.image else { return }
    print("GiftReplay single note and front restored"); fflush(stdout)
    format = 3
    choose(0)
    try await Task.sleep(for: .milliseconds(350))
    choose(1)
    changeLanguage("it")
    changeLanguage("en")
    guard try await loaded(.squareVideo, "en"), let squareURL = rendered.movie?.url,
          !fileName.contains("Ada"), fileType == .mpeg4Movie, rendered.pdf == nil,
          FileManager.default.fileExists(atPath: squareURL.path) else { return }
    print("MovieReplay interrupted 1080 1080 en"); fflush(stdout)
    choose(0)
    try await Task.sleep(for: .milliseconds(210))
    reveal = true
    guard try await loaded(.portraitVideo, "en", reveal: true), let portraitURL = rendered.movie?.url,
          request.movieSeconds == 10, fileName.hasSuffix("-Reveal"), !fileName.contains(note.sender),
          note.sender == "Lia", note.keepsake?.day == 29,
          portraitURL != squareURL, request.face(output.draft, back: true).note == note.note else { return }
    print("SignReplay paper sleeve and signed note"); fflush(stdout)
    print("MovieReplay 1080 1920 personal text intact"); fflush(stdout)
    try await Task.sleep(for: .milliseconds(800))
    format = 0
    guard try await loaded(.front, "en"), rendered.movie == nil, fileType == .png else { return }
    try await Task.sleep(for: .milliseconds(850))
    guard !FileManager.default.fileExists(atPath: squareURL.path),
          !FileManager.default.fileExists(atPath: portraitURL.path) else { return }
    print("MovieReplay complete"); fflush(stdout)
    dismiss()
  }
}
