import SwiftUI

// The gallery and its reader own one session. Only an explicit first save
// starts persistence. A copy always receives its own file and identity.
@Observable @MainActor final class FolioLibrary {
  private(set) var archive = FolioArchive()
  private(set) var records = [FolioVolume]()
  private(set) var current: FolioVolume?
  private(set) var book = ArrangementFolio()
  private(set) var names = [String:String]()
  private(set) var originalItems = [PlantArrangement]()
  private(set) var page = 0
  private(set) var dirty = false
  var failed = false
  @ObservationIgnored private var plants = [Plant]()
  @ObservationIgnored private var titles = [String:String]()
  @ObservationIgnored private var configured = false

  func configure(plants: [Plant], titles: [String:String], archive: FolioArchive) {
    guard !configured else { return }
    configured = true
    self.plants = plants
    self.titles = titles
    self.archive = archive
    refresh()
  }
  func refresh() {
    do { records = try archive.read(plants: plants) }
    catch { failed = true }
  }
  func change(_ value: ArrangementFolio) {
    guard book != value, current == nil || !value.items.isEmpty else { return }
    let item = page == 0 ? nil : book.items[page - 1]
    for design in value.items where names[design.id] == nil {
      names[design.id] = titles[design.id] ?? ""
    }
    book = value
    page = item.flatMap { value.items.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
    if current != nil { checkpoint() }
  }
  func visit(_ next: Int) {
    guard (0...book.items.count).contains(next), page != next else { return }
    page = next
    if current != nil && !dirty { checkpoint(keepDate: true) }
  }
  func fresh() {
    book = ArrangementFolio()
    names = [:]
    originalItems = []
    page = 0
    current = nil
    dirty = false
  }
  func open(_ item: FolioVolume) {
    current = item
    book = item.book
    names = item.names
    originalItems = item.book.items
    page = item.page
    dirty = false
  }
  private func write(_ item: FolioVolume, over old: FolioVolume?) throws -> FolioVolume {
    let saved = try archive.save(item, replacing: old, plants: plants)
    records.removeAll { $0.id == saved.id }
    records.insert(saved, at: 0)
    return saved
  }
  func checkpoint(keepDate: Bool = false) {
    guard let old = current else { return }
    var next = FolioVolume(name: old.name, book: book, names: names, page: page, replacing: old)
    if keepDate { next.updated = old.updated }
    do {
      current = try write(next, over: old)
      dirty = false
    } catch {
      dirty = true
      failed = true
    }
  }
  // With a stale revision the working copy remains recoverable as a new book.
  func saveAs(_ name: String) throws {
    let next = FolioVolume(name: name, book: book, names: names, page: page)
    open(try write(next, over: nil))
  }
  func rename(_ item: FolioVolume, to name: String) throws {
    var next = item
    next.name = PlantArrangement.cleanTitle(name)
    next.updated = Date()
    let saved = try write(next, over: item)
    if current == item && !dirty { current = saved }
  }
  func duplicate(_ item: FolioVolume, as name: String) throws {
    let next = FolioVolume(name: name, book: item.book, names: item.names, page: item.page)
    open(try write(next, over: nil))
  }
  func remove(_ item: FolioVolume) throws {
    try archive.remove(item)
    records.removeAll { $0.id == item.id }
    if current?.id == item.id { fresh() }
  }
}

struct FolioNameForm: View {
  let book: ArrangementFolio
  let names: [String:String]
  let mode: Mode
  @State var name: String
  let commit: (String) throws -> Void
  let cancel: () -> Void
  enum Mode { case create, rename, copy }
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @FocusState private var writing: Bool
  @State private var failed = false
  private var valid: Bool { name.count <= 24 && !PlantArrangement.cleanTitle(name).isEmpty }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private var heading: String {
    switch mode {
    case .create: t("保存到本机","Save on this device","Salva sul dispositivo")
    case .rename: t("作品册改名","Rename portfolio","Rinomina il portfolio")
    case .copy: t("另存为副本","Save a copy","Salva una copia")
    }
  }
  private func finish() {
    guard valid else { return }
    do {
      writing = false
      try commit(PlantArrangement.cleanTitle(name))
    } catch { failed = true }
  }
  var body: some View {
    let hint = t("作品册名称","Portfolio name","Nome del portfolio")
    VStack(spacing: 5) {
      HStack {
        LanguageStrip()
        Spacer()
        Button { writing = false; cancel() } label: {
          Image(systemName: "xmark").frame(width: 44, height: 44)
        }.keyboardShortcut(.cancelAction).accessibilityLabel(studio.t("close"))
      }
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 15) {
          HStack(spacing: 18) {
            FolioCover(book: book, names: names, width: 76)
            VStack(alignment: .leading, spacing: 6) {
              line(heading).font(Tone.title(22))
              line(t("名称不会印在作品册上。","This name won’t be printed.","Il nome non verrà stampato."))
                .font(.footnote).opacity(0.72)
            }.frame(maxWidth: .infinity, alignment: .leading)
          }
          HStack(spacing: 5) {
            TextField("", text: $name)
              .focused($writing).accessibilityLabel(hint).submitLabel(.done).onSubmit(finish)
              .overlay(alignment: .leading) {
                if name.isEmpty { line(hint).opacity(0.65).allowsHitTesting(false) }
              }
            Text("\(name.count)/24").monospacedDigit().font(.caption)
              .foregroundStyle(name.count > 24 ? Color.red : Tone.ink)
          }.padding(14).background(Tone.ink.opacity(0.065), in: RoundedRectangle(cornerRadius: 13))
          Button(action: finish) {
            line(mode == .copy ? t("建立并继续","Create and edit","Crea e modifica") : t("保存","Save","Salva"))
              .font(.body.weight(.medium)).frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
          }.disabled(!valid).opacity(valid ? 1 : 0.45)
          Text(t("之后的改动会自动保存在这台设备上。","Future edits are saved automatically on this device.",
                 "Le modifiche successive verranno salvate automaticamente su questo dispositivo."))
            .font(.footnote).translating(studio.letterPhase).opacity(0.76)
            .multilineTextAlignment(.center).lineLimit(3, reservesSpace: true).minimumScaleFactor(0.78)
        }.padding(.vertical, 12).frame(maxWidth: 450)
      }.scrollDismissesKeyboard(.interactively)
    }.padding(.horizontal, 18).padding(.top, 8)
      .background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .presentationDetents([.medium, .large])
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .alert(t("作品册未保存","Portfolio not saved","Portfolio non salvato"), isPresented: $failed) {
        Button("OK") {}
      } message: {
        Text(t("请检查存储空间，或重新打开书架再试。","Check free space or reopen the shelf and try again.",
               "Controlla lo spazio disponibile o riapri la libreria e riprova."))
      }
  }
}

private struct FolioCover: View {
  let book: ArrangementFolio
  let names: [String:String]
  let width: CGFloat
  @EnvironmentObject private var studio: Studio
  var body: some View {
    if var cover = FolioLayout(book: book, names: names, plants: studio.plants,
                               language: studio.lang).page(0, phase: studio.letterPhase) {
      let _ = cover.previewPixels = ArrangementArt.thumbnailPixels
      cover.scaleEffect(width / 540)
        .frame(width: width, height: width * 1.25)
        .shadow(color: .black.opacity(0.15), radius: 5, y: 3)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}

struct FolioShelf: View {
  let library: FolioLibrary
  let canCreate: Bool
  let create: () -> Void
  let read: () -> Void
  let close: () -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var naming: FolioVolume?
  @State private var copying = false
  @State private var openCopy = false
  @State private var removal: FolioVolume?
  @State private var pending: Action?
  private enum Action { case new, open(FolioVolume), copy(FolioVolume) }
  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.36) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.64)
  }
  private func choose(_ action: Action) {
    if (library.current == nil && !library.book.items.isEmpty) || library.dirty { pending = action }
    else { perform(action) }
  }
  private func perform(_ action: Action) {
    switch action {
    case .new: library.fresh(); create()
    case let .open(item): library.open(item); read()
    case let .copy(item): copying = true; naming = item
    }
  }
  private func row(_ item: FolioVolume) -> some View {
    let current = library.current?.id == item.id
    return VStack(spacing: 7) {
      Button { choose(.open(item)) } label: {
        HStack(spacing: 15) {
          FolioCover(book: item.book, names: item.names, width: 91)
          VStack(alignment: .leading, spacing: 7) {
            line(item.name).font(Tone.title(20))
            line(item.book.items.count == 1 ? t("1 款作品","1 design","1 opera") :
                 String(item.book.items.count) + t(" 款作品"," designs"," opere"))
              .font(.subheadline).opacity(0.8)
            HStack(spacing: 5) {
              Image(systemName: "bookmark")
              line(item.page == 0 ? t("封面","Cover","Copertina") : t("上次读到第 \(item.page) 页","Page \(item.page)","Pagina \(item.page)"))
            }.font(.caption.monospacedDigit()).opacity(0.75)
            if current {
              line(t("当前","Current","Attuale")).font(.caption.weight(.medium))
                .padding(.horizontal, 8).frame(height: 22).background(Tone.gold, in: Capsule())
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
          Image(systemName: "chevron.right").font(.caption).opacity(0.6)
        }.contentShape(Rectangle())
      }.accessibilityHint(t("继续编辑","Continue editing","Continua la modifica"))
      HStack(spacing: 2) {
        Button { copying = false; naming = item } label: {
          HStack(spacing: 4) {
            Image(systemName: "pencil")
            line(t("改名","Rename","Rinomina"))
          }.frame(maxWidth: .infinity, minHeight: 44)
        }
        Button { choose(.copy(item)) } label: {
          HStack(spacing: 4) {
            Image(systemName: "doc.on.doc")
            line(t("编辑副本","Edit a copy","Modifica copia"))
          }.frame(maxWidth: .infinity, minHeight: 44)
        }
        Button { removal = item } label: {
          Image(systemName: "trash").frame(width: 44, height: 44)
        }.disabled(current && library.dirty).accessibilityLabel(t("删除作品册","Delete portfolio","Elimina portfolio") + " " + item.name)
      }.font(.subheadline.weight(.medium))
    }.padding(.horizontal, 13).padding(.top, 14).padding(.bottom, 3)
      .background(Tone.ink.opacity(current ? 0.08 : 0.04), in: RoundedRectangle(cornerRadius: 18))
  }
  var body: some View {
    VStack(spacing: 7) {
      HStack {
        LanguageStrip()
        Spacer()
        Button(action: close) { Image(systemName: "xmark").frame(width: 44, height: 44) }
          .keyboardShortcut(.cancelAction).accessibilityLabel(studio.t("close"))
      }
      HStack {
        line(t("本机作品册","My portfolios","I miei portfolio")).font(Tone.title(26))
        Spacer(minLength: 4)
        if canCreate {
          Button { choose(.new) } label: {
            HStack(spacing: 5) {
              Image(systemName: "plus")
              line(t("新建","New","Nuovo"))
            }.font(.subheadline.weight(.medium)).padding(.horizontal, 14)
              .frame(height: 36).background(Tone.gold, in: Capsule()).frame(height: 44)
          }
        }
      }.frame(height: 44)
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 14) {
          if !library.book.items.isEmpty && (library.current == nil || library.dirty) {
            Button(action: read) {
              HStack {
                Image(systemName: "pencil")
                line(t("继续未保存的作品册","Continue unsaved work","Continua senza salvare"))
              }.frame(maxWidth: .infinity, minHeight: 46).background(Tone.ink.opacity(0.08), in: Capsule())
            }
          }
          if library.records.isEmpty {
            Text(t("选好作品，在预览里点「保存」，下次就能从这里继续。","Select designs and tap Save in the preview to continue here next time.",
                   "Scegli le opere e tocca Salva nell’anteprima per riprendere da qui."))
              .translating(studio.letterPhase).multilineTextAlignment(.center).padding(25)
          }
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 267, maximum: 440), spacing: 14)], spacing: 14) {
            ForEach(library.records) { row($0) }
          }
        }.padding(.vertical, 8)
      }
    }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: 1050)
      .frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
      .background(Tone.paper.ignoresSafeArea())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .sheet(item: $naming, onDismiss: {
        if openCopy { openCopy = false; read() }
      }) { item in
        FolioNameForm(book: item.book, names: item.names, mode: copying ? .copy : .rename,
                      name: copying ? "" : item.name) { value in
          if copying {
            try library.duplicate(item, as: value)
            openCopy = true
            naming = nil
          } else {
            try library.rename(item, to: value)
            naming = nil
          }
        } cancel: { naming = nil }
        .environmentObject(studio)
      }
      .alert(t("删除这本作品册？","Delete this portfolio?","Eliminare il portfolio?"),
             isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
             presenting: removal) { item in
        Button(role: .destructive) {
          do { try withAnimation(motion) { try library.remove(item) } }
          catch { library.refresh(); library.failed = true }
        } label: { line(t("删除","Delete","Elimina")) }
        Button(role: .cancel) {} label: { line(t("取消","Cancel","Annulla")) }
      } message: { item in
        Text(item.name + "\n" + t("保留原搭配、副本和已导出的文件。","Your designs, copies and exports are kept.",
                                  "Le composizioni, le copie e i file esportati rimangono disponibili."))
      }
      .alert(t("放弃未保存的编辑？","Discard unsaved edits?","Scartare le modifiche?"),
             isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
             presenting: pending) { next in
        Button(role: .destructive) { perform(next) } label: { line(t("继续","Continue","Continua")) }
        Button(role: .cancel) {} label: { line(t("取消","Cancel","Annulla")) }
      }
  }
}
