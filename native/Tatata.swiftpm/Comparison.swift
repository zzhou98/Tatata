import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension Studio {
  fileprivate var comparisonHeading: String {
    wording("作品对比", "Compare plants", "Confronto")
  }
  fileprivate func dimensions(_ p: Plant) -> String {
    p.hasManualSize ? t("sizeCM") : wording("未标注", "Not listed", "Non indicate")
  }
}

// This shelf belongs to the scrolling grid, leaving the search bar and
// selection tray the same size even on short landscape screens.
struct SavedShelf: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Label(
        studio.wording("已存对比", "Saved comparisons", "Confronti salvati"),
        systemImage: "bookmark.fill"
      )
      .font(.subheadline.weight(.semibold))
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 12) {
          ForEach(studio.comparisonLibrary.entries) { entry in
            if let selection = studio.comparisonLibrary.restore(
              entry.ids, ids: studio.plants.map(\.id))
            {
              SavedGroupTile(entry: entry, selection: selection)
            }
          }
        }.fixedSize(horizontal: false, vertical: true)
      }.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }.padding(.bottom, 12)
  }
}

private struct SavedGroupTile: View {
  let entry: SavedComparisons.Entry
  let selection: Comparison
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var editing = false
  @State private var removing = false
  @State private var draft = ""

  private var group: [Plant] { selection.order.map { studio.plants[$0] } }
  private var codes: String { group.map(\.sku).joined(separator: " · ") }
  private var motion: Animation? { reduce ? nil : .smooth(duration: 0.32) }
  private var rename: String { studio.wording("重命名", "Rename", "Rinomina") }
  private var remove: String { studio.wording("移除对比", "Remove comparison", "Rimuovi confronto") }
  private var cancel: String { studio.wording("取消", "Cancel", "Annulla") }
  private var pin: String {
    entry.pinned
      ? studio.wording("取消置顶", "Unpin", "Rimuovi dall’alto")
      : studio.wording("置顶", "Pin", "Fissa in alto")
  }
  private var options: some View {
    Menu {
      Button {
        studio.previewGroup(entry.ids)
      } label: {
        Label(studio.wording("播放一次", "Play once", "Riproduci una volta"), systemImage: "play.fill")
      }
      Divider()
      Button {
        draft = entry.name
        editing = true
      } label: {
        Label(rename, systemImage: "pencil")
      }
      Button {
        withAnimation(motion) { studio.comparisonLibrary.togglePin(entry.ids) }
      } label: {
        Label(pin, systemImage: entry.pinned ? "pin.slash" : "pin")
      }
      Button(role: .destructive) {
        removing = true
      } label: {
        Label(remove, systemImage: "bookmark.slash")
      }
    } label: {
      Image(systemName: "ellipsis").frame(width: 44, height: 48).contentShape(Rectangle())
    }
    .accessibilityLabel(
      studio.wording("管理对比", "Manage comparison", "Gestisci confronto") + " " + codes
    )
    .alert(rename, isPresented: $editing) {
      TextField(codes, text: $draft)
      Button(cancel, role: .cancel) {}
      Button(studio.wording("保存", "Save", "Salva")) {
        withAnimation(motion) { studio.comparisonLibrary.rename(entry.ids, to: draft) }
      }
    } message: {
      Text(
        studio.wording(
          "清空名称可恢复款号。", "Clear the name to show product codes.",
          "Cancella il nome per mostrare i codici."))
    }
    .alert(remove, isPresented: $removing) {
      Button(cancel, role: .cancel) {}
      Button(remove, role: .destructive) {
        guard studio.comparisonLibrary.groups.contains(entry.ids) else { return }
        withAnimation(motion) { studio.comparisonLibrary.toggle(entry.ids) }
      }
    } message: {
      Text(entry.name.isEmpty ? codes : entry.name + "\n" + codes)
    }
  }

  var body: some View {
    HStack(spacing: 0) {
      Button {
        withAnimation(reduce ? .easeOut(duration: 0.12) : .smooth(duration: 0.35)) {
          studio.comparison = selection
        }
      } label: {
        HStack(spacing: 10) {
          HStack(spacing: 3) {
            ForEach(group) { plant in
              Shot(plant.preview(studio.leaves), size: 880)
                .frame(width: 33, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
          }
          VStack(alignment: .leading, spacing: 4) {
            if !entry.name.isEmpty {
              Text(entry.name).font(.subheadline.weight(.semibold))
                .lineLimit(1).frame(maxWidth: 140, alignment: .leading)
            }
            HStack(spacing: 4) {
              if entry.pinned { Image(systemName: "pin.fill").font(.caption2) }
              if entry.name.isEmpty {
                VStack(alignment: .leading, spacing: 1) {
                  ForEach(group) { plant in Text(plant.sku) }
                }
              } else {
                Text(codes).lineLimit(1).fixedSize()
              }
            }.font(.caption2.weight(.medium).monospacedDigit())
          }
        }.padding(.leading, 9).padding(.vertical, 9)
      }
      .accessibilityLabel(
        ([entry.name] + group.map { $0.copy(studio.lang).name })
          .filter { !$0.isEmpty }.joined(separator: ", "))
      options
    }.background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
  }
}

struct ComparisonTray: View {
  let pieces: Namespace.ID
  let narrow: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let order = studio.comparison.order
    HStack(spacing: narrow ? 6 : 16) {
      Button {
        withAnimation(reduce ? nil : Tone.resize) { studio.comparison = Comparison() }
      } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.wording("取消对比", "Cancel comparison", "Annulla confronto"))
      if order.isEmpty || !narrow {
        Text(studio.wording("选择 2–3 款", "Select 2–3", "Scegli 2–3"))
          .font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
      }
      ForEach(order, id: \.self) { i in
        let p = studio.plants[i]
        Button {
          withAnimation(reduce ? nil : Tone.resize) { studio.comparison.toggle(i) }
        } label: {
          Shot(p.preview(studio.leaves), size: 880)
            .frame(width: narrow ? 33 : 39, height: narrow ? 44 : 52)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .matchedGeometryEffect(id: i, in: pieces, properties: reduce ? [] : .frame)
            .overlay(alignment: .topTrailing) {
              Image(systemName: "minus.circle.fill").font(.caption)
                .foregroundStyle(Tone.paper, Tone.ink).offset(x: 4, y: -4)
            }.frame(width: 44)
        }.accessibilityLabel(
          studio.wording("移除", "Remove", "Rimuovi") + " " + p.copy(studio.lang).name)
      }
      Spacer(minLength: 0)
      Button {
        guard studio.comparison.ready else { return }
        withAnimation(reduce ? .easeOut(duration: 0.16) : .spring(duration: 0.48, bounce: 0.09)) {
          studio.comparison.viewing = true
        }
      } label: {
        HStack(spacing: 7) {
          Text(studio.compareTitle).lineLimit(1).minimumScaleFactor(0.7)
          Image(systemName: "arrow.right")
        }
        .padding(.horizontal, narrow ? 12 : 22).frame(minHeight: 44)
        .background(studio.comparison.ready ? Tone.gold : Tone.ink.opacity(0.09), in: Capsule())
      }.disabled(!studio.comparison.ready)
    }
    .font(.subheadline.weight(.semibold))
    .padding(.horizontal, narrow ? 10 : 24).padding(.vertical, 10)
    .background(Tone.paper).overlay(alignment: .top) { Divider() }
  }
}

private struct ComparePhoto: View {
  let plant: Plant
  let zoom: CGFloat
  let focus: CGPoint
  @Environment(\.tileLeaves) private var leaves
  var body: some View {
    GeometryReader { geo in
      ZStack {
        Shot(plant.photo(false), size: 1440).opacity(leaves ? 0 : 1)
        Shot(plant.photo(true), size: 1440).opacity(leaves ? 1 : 0)
        if zoom > 1 {
          MagnifiedDetail(path: plant.photo(leaves), size: geo.size, zoom: zoom,
            shift: CGSize(width: focus.x * geo.size.width * (zoom - 1),
                          height: focus.y * geo.size.height * (zoom - 1))).allowsHitTesting(false)
        }
      }
      .scaleEffect(zoom)
      .offset(x: focus.x * geo.size.width * (zoom - 1), y: focus.y * geo.size.height * (zoom - 1))
      .animation(nil, value: leaves)
    }
    .aspectRatio(0.75, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 14))
  }
}

struct ComparisonBoard: View {
  let pieces: Namespace.ID
  let top: CGFloat
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var zoom: CGFloat = 1
  @State private var focus = CGPoint(x: 0, y: 0.14)
  @State private var origin: CGPoint?
  @State private var sharing = false
  private var order: [Int] { studio.comparison.order }
  private var motion: Animation? { reduce ? nil : .smooth(duration: 0.32) }
  private func back() {
    withAnimation(motion) { studio.comparison.viewing = false }
  }
  private func magnify() {
    withAnimation(motion) {
      zoom = zoom == 1 ? 2.4 : 1
      focus = CGPoint(x: 0, y: 0.14)
      origin = nil
    }
  }
  private var exportTitle: String {
    studio.wording("生成对比图", "Export image", "Esporta immagine")
  }
  private var bookmark: some View {
    let ids = order.map { studio.plants[$0].id }
    let stored = studio.comparisonLibrary.groups.contains(ids)
    let title =
      stored
      ? studio.wording("取消保存对比", "Unsave comparison", "Rimuovi dai confronti salvati")
      : studio.wording("保存对比", "Save comparison", "Salva confronto")
    return Button {
      withAnimation(motion) { studio.comparisonLibrary.toggle(ids) }
    } label: {
      Image(systemName: stored ? "bookmark.fill" : "bookmark")
        .contentTransition(.symbolEffect(.replace))
        .frame(width: 44, height: 44)
    }
    .accessibilityLabel(title).accessibilityAddTraits(stored ? .isSelected : [])
    .help(title)
  }
  private func header(_ width: CGFloat) -> some View {
    let narrow = width < 600
    return HStack(spacing: 0) {
      Button(action: back) {
        Image(systemName: "arrow.left").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("back")).keyboardShortcut(.cancelAction)
      if !narrow { ModeSwitch(compact: width < 900) }
      Spacer(minLength: 0)
      LanguageStrip()
      bookmark
      Button {
        sharing = true
      } label: {
        Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
      }.accessibilityLabel(exportTitle)
    }
    .overlay {
      if !narrow {
        Text(studio.comparisonHeading).font(Tone.title(25)).lineLimit(1)
          .frame(maxWidth: width - 456).minimumScaleFactor(0.7).allowsHitTesting(false)
      }
    }
    .font(.headline)
  }
  private func controls(_ width: CGFloat) -> some View {
    HStack(spacing: 6) {
      if width < 600 {
        ModeSwitch(compact: width < 440)
      } else {
        Text(studio.wording("并排查看", "Side by side", "Fianco a fianco").uppercased())
          .tracking(1.6).font(.caption.bold()).opacity(0.65)
      }
      Spacer(minLength: 4)
      Button(action: magnify) {
        Label(
          zoom == 1 ? studio.t("thread") : studio.wording("还原", "Reset", "Ripristina"),
          systemImage: zoom == 1 ? "plus.magnifyingglass" : "minus.magnifyingglass"
        )
        .lineLimit(1).minimumScaleFactor(0.72)
        .font(.subheadline.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 44)
        .background(zoom == 1 ? Tone.ink.opacity(0.065) : Tone.gold, in: Capsule())
      }
    }
  }
  private func photo(_ i: Int, width: CGFloat) -> some View {
    let p = studio.plants[i]
    return ComparePhoto(plant: p, zoom: zoom, focus: focus)
      .frame(width: width, height: width / 0.75)
      .modifier(TileTurn(side: 1, progress: studio.leaves ? 1 : 0))
      .animation(reduce ? nil : .linear(duration: CardTurn.duration), value: studio.leaves)
      .matchedGeometryEffect(id: i, in: pieces, properties: reduce ? [] : .frame)
      .contentShape(Rectangle())
      .onTapGesture(count: 2, perform: magnify)
      .highPriorityGesture(
        DragGesture(minimumDistance: 3).onChanged { value in
          if origin == nil { origin = focus }
          guard let origin else { return }
          let k = max(1, width * (zoom - 1))
          focus.x = min(0.5, max(-0.5, origin.x + value.translation.width / k))
          focus.y = min(0.5, max(-0.5, origin.y + value.translation.height * 0.75 / k))
        }.onEnded { _ in origin = nil }, including: zoom > 1 ? .all : .subviews
      )
      .overlay(alignment: .topTrailing) { SavePiece(plant: p).padding(2) }
      .accessibilityLabel(p.copy(studio.lang).name)
  }
  private func swap(_ i: Int) -> some View {
    let p = studio.plants[i]
    let title = studio.wording("换款", "Replace", "Sostituisci")
    return Menu {
      ForEach(studio.plants.indices.filter { !order.contains($0) }, id: \.self) { j in
        let next = studio.plants[j]
        Button(next.sku + "  " + next.copy(studio.lang).name) {
          withAnimation(motion) { studio.comparison.replace(i, with: j) }
        }
      }
    } label: {
      HStack(spacing: 4) {
        Text(p.sku).font(.caption.weight(.semibold)).tracking(1)
        Image(systemName: "arrow.triangle.2.circlepath").font(.caption)
      }.frame(minHeight: 44).opacity(0.78)
    }.accessibilityLabel(title + " " + p.copy(studio.lang).name)
  }
  private func row<Content: View>(
    _ width: CGFloat, _ gap: CGFloat,
    @ViewBuilder _ item: @escaping (Int) -> Content
  ) -> some View {
    HStack(alignment: .top, spacing: gap) {
      ForEach(order, id: \.self) { i in
        item(i).frame(width: width, alignment: .leading).fixedSize(
          horizontal: false, vertical: true)
      }
    }
  }
  private func facts(width: CGFloat, gap: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      row(width, gap) { i in
        let p = studio.plants[i]
        VStack(alignment: .leading, spacing: 0) {
          swap(i)
          Text(p.copy(studio.lang).name).font(
            Tone.title(min(27, max(width < 100 ? 12 : 14, width * 0.10)))
          )
          .lineLimit(3).minimumScaleFactor(0.80)
          .translating(studio.letterPhase)
        }
      }
      Divider()
      row(width, gap) { i in
        let p = studio.plants[i]
        VStack(alignment: .leading, spacing: 7) {
          HStack(spacing: 5) {
            ForEach(p.palette, id: \.rgb) { swatch in
              Circle().fill(Color(uiColor: swatch.uiColor)).frame(width: min(22, width / 5))
                .overlay(Circle().stroke(Tone.ink.opacity(0.12)))
            }
          }
          Text(p.palette.map { studio.text($0.name) }.joined(separator: " · "))
        }
      }
      row(width, gap) { i in
        let p = studio.plants[i]
        Text(studio.t(p.leafCount == 2 ? "pair" : "triple") + " · " + studio.text(p.motif))
      }
      row(width, gap) { i in Text(studio.dimensions(studio.plants[i])).opacity(0.76) }
      Divider()
      Text(studio.t("meaning")).font(.caption.weight(.semibold)).opacity(0.66)
      row(width, gap) { i in
        let copy = studio.plants[i].copy(studio.lang)
        VStack(alignment: .leading, spacing: 7) {
          Text(copy.symbolism).font(Tone.title(width < 140 ? 16 : 24)).lineLimit(2)
            .minimumScaleFactor(0.78)
          Text(copy.flowerMessage).lineSpacing(3)
        }
      }
    }.font(width < 145 ? .caption : .subheadline)
  }
  var body: some View {
    GeometryReader { geo in
      let margin: CGFloat = geo.size.width < 600 ? 15 : 34
      let gap: CGFloat = geo.size.width < 600 ? 10 : 24
      let n = CGFloat(max(1, order.count))
      let width = min(
        (geo.size.width - 2 * margin - (n - 1) * gap) / n,
        max(205, min(PageHeader(geo.size).spread(343, upTo: 440), geo.size.height * 0.39)))
      let content = max(1, width) * n + (n - 1) * gap
      let headerWidth = min(max(content, 830), geo.size.width - 2 * margin)
      VStack(spacing: 6) {
        header(headerWidth).padding(.top, top).frame(maxWidth: headerWidth)
        PageScroll(margin: margin) {
          VStack(spacing: 10) {
            controls(headerWidth)
            HStack(spacing: gap) {
              ForEach(order, id: \.self) { i in photo(i, width: max(1, width)) }
            }
            facts(width: max(1, width), gap: gap)
          }.frame(width: content).padding(.bottom, 40)
        }.scrollIndicators(.hidden).frame(maxWidth: .infinity)
      }.padding(.horizontal, margin)
    }
    .background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).tint(Tone.ink)
    .accessibilityAction(.escape, back)
    .sheet(isPresented: $sharing) { ComparisonExport(order: order).environmentObject(studio) }
  }
}

struct CardPNG: FileDocument {
  static let readableContentTypes = [UTType.png]
  let data: Data
  init(data: Data) { self.data = data }
  init(configuration: ReadConfiguration) throws {
    guard let bytes = configuration.file.regularFileContents else {
      throw CocoaError(.fileReadCorruptFile)
    }
    self.data = bytes
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

struct ComparisonExport: View {
  let order: [Int]
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @State private var image: UIImage?
  @State private var encoding = false
  @State private var document: CardPNG?
  @State private var saving = false
  @State private var error = false

  @MainActor static func render(_ studio: Studio, order: [Int]) async -> UIImage? {
    let leaves = studio.leaves
    var photos: [UIImage] = []
    for i in order {
      guard let photo = await Resources.load(studio.plants[i].photo(leaves), 1440, retainPreview: false),
        !Task.isCancelled
      else { return nil }
      photos.append(photo)
    }
    let poster = VStack(alignment: .leading, spacing: 22) {
      HStack {
        Image(uiImage: Resources.image("tatata.png", 760)).renderingMode(.template)
          .resizable().scaledToFit().frame(width: 128)
        Spacer()
        Text(studio.comparisonHeading + "  ·  " + (leaves ? studio.leafTitle : studio.potTitle))
          .font(Tone.title(22))
      }
      HStack(alignment: .top, spacing: 22) {
        ForEach(order.indices, id: \.self) { slot in
          let p = studio.plants[order[slot]]
          let copy = p.copy(studio.lang)
          VStack(alignment: .leading, spacing: 12) {
            Image(uiImage: photos[slot]).resizable().scaledToFill()
              .frame(width: 300, height: 400).clipShape(RoundedRectangle(cornerRadius: 16))
            HStack {
              Text(p.sku).tracking(2).font(.system(size: 14, weight: .semibold))
              Spacer()
              ForEach(p.palette, id: \.rgb) { swatch in
                Circle().fill(Color(uiColor: swatch.uiColor)).frame(width: 20, height: 20)
              }
            }
            Text(copy.name).font(Tone.title(24)).lineLimit(2, reservesSpace: true)
              .minimumScaleFactor(0.8)
            Text(studio.t(p.leafCount == 2 ? "pair" : "triple") + " · " + studio.text(p.motif))
            Text(studio.dimensions(p)).opacity(0.74)
            Divider()
            Text(copy.symbolism).font(Tone.title(21))
          }.frame(width: 300, alignment: .leading)
        }
      }
    }.font(.system(size: 16)).foregroundStyle(Tone.ink).padding(36).background(Tone.paper)
      .fixedSize().environment(\.colorScheme, .light)
    return await Resources.render([], scale: 2) { poster }
  }

  var body: some View {
    VStack(spacing: 18) {
      HStack {
        Text(studio.wording("对比图", "Comparison", "Confronto")).font(Tone.title(24))
        Spacer()
        Button {
          dismiss()
        } label: {
          Image(systemName: "xmark").frame(width: 44, height: 44)
        }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      }
      if let image {
        let preview = Image(uiImage: image)
        preview.resizable().scaledToFit().shadow(color: Tone.ink.opacity(0.12), radius: 8, y: 3)
        HStack(spacing: 18) {
          Button {
            encoding = true
          } label: {
            Label(studio.wording("存储", "Save", "Salva"), systemImage: "square.and.arrow.down")
              .frame(minHeight: 44)
          }.opacity(encoding ? 0 : 1)
            .overlay { if encoding { ProgressView() } }
          ShareLink(item: CardShare(image: image), preview: SharePreview("Tatata", image: preview)) {
            Label(studio.wording("分享", "Share", "Condividi"), systemImage: "square.and.arrow.up")
              .padding(.horizontal, 18).frame(minHeight: 44).background(Tone.gold, in: Capsule())
          }
        }.font(.headline).disabled(encoding)
      } else if !error {
        ProgressView().frame(maxHeight: .infinity)
      }
      if error {
        Text(
          studio.wording(
            "图片导出失败，请重试。", "Couldn’t export the image. Please try again.",
            "Esportazione non riuscita. Riprova."))
      }
    }
    .padding(22).frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundStyle(Tone.ink).tint(Tone.ink).background(Tone.paper.ignoresSafeArea())
    .task {
      guard image == nil else { return }
      image = await Self.render(studio, order: order)
      error = image == nil && !Task.isCancelled
    }
    .task(id: encoding) {
      guard encoding, let image else { return }
      defer { encoding = false }
      let data = await image.cardPNG()
      guard !Task.isCancelled else { return }
      guard let data else { error = true; return }
      document = CardPNG(data: data)
      saving = true
    }
    .fileExporter(
      isPresented: $saving, document: document, contentType: .png,
      defaultFilename: "Tatata-" + order.map { studio.plants[$0].sku }.joined(separator: "-")
    ) { result in
      if case .failure(let issue) = result {
        error = (issue as? CocoaError)?.code != .userCancelled
      } else { error = false }
      document = nil
    }
  }
}
