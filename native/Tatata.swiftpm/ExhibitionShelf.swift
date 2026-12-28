import SwiftUI

struct ExhibitionShelf: View {
  private enum Edit: Equatable { case create, rename(UUID), remove(UUID), replace(UUID) }
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.dismiss) private var dismiss
  @FocusState private var writing: Bool
  @State private var archive: ExhibitionArchive
  @State private var chosen: UUID?
  @State private var editing: Edit?
  @State private var draft = ""
  @State private var expandedCurrent = false
  @State private var changed = false
  @State private var covers: [PlantArrangement] = []

  init(defaults: UserDefaults) {
    _archive = State(initialValue: ExhibitionArchive(defaults))
  }
  private var motion: Animation { reduce ? .easeOut(duration: 0.15) : .smooth(duration: 0.36) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String {
    studio.wording(zh, en, it)
  }
  private func line(_ value: String, lines: Int = 1) -> some View {
    Text(verbatim: value).translating(studio.letterPhase)
      .lineLimit(lines).minimumScaleFactor(0.7)
  }
  private var selection: SavedExhibition? { archive.shows.first { $0.id == chosen } }
  private var current: ExhibitionPlan? { studio.currentPlan }
  private var title: String { t("我的展览", "My exhibitions", "Le mie mostre") }
  private var saveTitle: String { t("保存当前展览", "Save current show", "Salva mostra attuale") }
  private var removeTitle: String { t("删除", "Delete", "Elimina") }
  private var renameTitle: String { t("改名", "Rename", "Rinomina") }
  private var replaceTitle: String { t("用当前设置更新", "Update from current show", "Usa la mostra attuale") }
  private func begin(_ mode: Edit?) {
    writing = false
    draft = ""
    if case .rename = mode { draft = selection?.name ?? "" }
    withAnimation(motion) { editing = mode }
  }
  private func confirm() {
    guard let editing else { return }
    switch editing {
    case .create, .rename: guard draft.count <= 40, !ExhibitionArchive.title(draft).isEmpty else { return }
    default: break
    }
    let ok: Bool
    var next = chosen
    switch editing {
    case .create:
      guard let current else { return }
      next = archive.save(current, named: draft)
      ok = next != nil
    case .rename(let id): ok = archive.rename(id, to: draft)
    case .remove(let id):
      ok = archive.remove(id)
      next = nil
    case .replace(let id):
      guard let current else { return }
      ok = archive.replace(id, with: current)
    }
    guard ok else { changed = true; return }
    begin(nil)
    withAnimation(motion) { chosen = next }
  }
  private func info(_ plan: ExhibitionPlan) -> String {
    let count = String(plan.ids.count)
    let time = studio.menuCopy.durationLabel(plan.dwell)
    let unit = plan.options.alternate ? t("每面", "per side", "per lato") : t("每款", "per work", "per opera")
    let works = plan.ids.count == 1 ? t("1 款", "1 work", "1 opera") : t(count + " 款", count + " works", count + " opere")
    return works + "  ·  " +
      t(unit + " " + time, time + " " + unit, time + " " + unit)
  }
  private func source(_ plan: ExhibitionPlan) -> String {
    if let theme = plan.theme { return studio.text(theme.exhibitionTitle) }
    return t("作品选集", "Selected works", "Opere scelte")
  }
  private func cover(_ plan: ExhibitionPlan) -> some View {
    let order = plan.order(in: studio.plants)
    return ZStack {
      if plan.options.welcome, let item = covers.first(where: { $0.id == plan.cover }) {
        ArrangementArt(design: item, branded: false, previewPixels: 240)
      } else if let i = order.first {
        Shot(studio.plants[i].foliage, size: 240)
      } else { Image(systemName: "photo") }
    }.frame(width: 54, height: 72)
      .clipShape(RoundedRectangle(cornerRadius: 9))
      .shadow(color: Tone.ink.opacity(0.12), radius: 5, y: 3)
      .accessibilityHidden(true)
  }
  private func header(_ plan: ExhibitionPlan, name: String, selected: Bool) -> some View {
    HStack(spacing: 12) {
      cover(plan)
      VStack(alignment: .leading, spacing: 5) {
        line(name, lines: 2).font(Tone.title(20))
        line(info(plan)).font(.caption.monospacedDigit())
        line(source(plan)).font(.caption).opacity(0.7)
      }.frame(maxWidth: .infinity, alignment: .leading)
      Image(systemName: "chevron.right").font(.caption.bold())
        .rotationEffect(.degrees(selected ? 90 : 0))
    }.contentShape(Rectangle()).multilineTextAlignment(.leading)
  }

  private func property(_ text: String, icon: String) -> some View {
    HStack(spacing: 9) {
      Image(systemName: icon).frame(width: 17)
      line(text, lines: 2)
    }.font(.subheadline)
  }
  private func programme(_ plan: ExhibitionPlan) -> some View {
    let opt = plan.options
    let delay = studio.menuCopy.durationLabel(Double(plan.delay))
    let opening = [opt.welcome ? t("欢迎页","Welcome","Benvenuto") : nil,
                   opt.studioOpening ? t("工作室影集","Studio album","Album dello studio") : nil,
                   opt.lightOpening ? studio.text(LightPrelude.title) : nil]
      .compactMap { $0 }.joined(separator: " + ")
    return VStack(alignment: .leading, spacing: 9) {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 7) {
          ForEach(plan.order(in: studio.plants), id: \.self) { i in
            let p = studio.plants[i]
            VStack(spacing: 5) {
              Shot(p.foliage, size: 200).frame(width: 57, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 8))
              Text(verbatim: p.sku).font(.caption2.monospaced())
            }.accessibilityElement(children: .ignore).accessibilityLabel(p.copy(studio.lang).name)
          }
        }
      }.scrollBounceBehavior(.basedOnSize)
      if !opening.isEmpty {
        property(opening + "  ·  " + studio.menuCopy.durationLabel(Double(plan.openingSeconds)), icon: "play.rectangle")
      }
      if opt.welcome, let greeting = opt.greeting, !greeting.isEmpty {
        line(greeting, lines: 4).font(Tone.title(17)).padding(.leading, 26)
      }
      if !plan.cover.isEmpty && plan.coverID(in: covers).isEmpty {
        property(t("原搭配已移除，将使用默认封面。", "The arrangement is gone. The default cover will be used.",
                   "Composizione rimossa. Verrà usata la copertina predefinita."), icon: "info.circle")
      }
      property(t("空闲 " + delay + " 后播放", "Start after " + delay + " idle", "Avvio dopo " + delay + " di inattività"),
               icon: "clock")
      property((opt.shuffled ? t("随机播放","Shuffle","Ordine casuale") : t("顺序播放","In order","In ordine")) +
                 (opt.alternate ? t(" · 盆栽与叶片交替"," · Pot and leaves"," · Vaso e foglie") : ""),
               icon: opt.shuffled ? "shuffle" : "repeat")
      if opt.focus {
        property(studio.text(ExhibitionLabel.heading) + "  ·  " + studio.text(opt.label.name), icon: "text.quote")
        let codes = opt.exhibitionCodes.count
        property(t("沉浸展示","Immersive display","Vista immersiva") +
                  (codes > 0 ? "  ·  QR × " + String(codes) : ""), icon: "rectangle.inset.filled")
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func button(_ label: String, gold: Bool = false, destructive: Bool = false,
                      action: @escaping () -> Void) -> some View {
    Button(action: action) {
      line(label).font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 44)
        .foregroundStyle(destructive ? Color.red : Tone.ink)
        .background(gold ? Tone.gold : Tone.ink.opacity(0.07), in: Capsule())
    }
  }
  @ViewBuilder private func actions(_ show: SavedExhibition) -> some View {
    if show.plan.source(in: studio.plants) != nil {
      HStack(spacing: 8) {
        button(t("使用展览", "Apply", "Applica")) { studio.applyPlan(show.plan, play: false) }
        button(t("使用并播放", "Use & play", "Applica e avvia"), gold: true) { studio.applyPlan(show.plan, play: true) }
      }.disabled(studio.selectedLanguage != studio.lang)
    } else {
      property(t("展品有缺失，无法播放。", "Some works are unavailable.", "Alcune opere non sono disponibili."), icon: "info.circle")
    }
    HStack(spacing: 12) {
      Button { begin(.rename(show.id)) } label: { line(renameTitle).frame(minHeight: 44) }
      Spacer(minLength: 0)
      if let current, show.plan != current {
        Button { begin(.replace(show.id)) } label: { line(replaceTitle).frame(minHeight: 44) }
      }
      Spacer(minLength: 0)
      Button { begin(.remove(show.id)) } label: {
        Image(systemName: "trash").frame(width: 44, height: 44)
      }.accessibilityLabel(removeTitle)
    }.font(.footnote.weight(.medium))
  }

  private func editor(_ edit: Edit) -> some View {
    let removing: Bool
    let replacing: Bool
    switch edit {
    case .remove: (removing, replacing) = (true, false)
    case .replace: (removing, replacing) = (false, true)
    default: (removing, replacing) = (false, false)
    }
    let naming = !removing && !replacing
    let label = removing ? removeTitle : replacing ? t("确认更新", "Update", "Aggiorna") : t("保存", "Save", "Salva")
    return VStack(alignment: .leading, spacing: 12) {
      if naming {
        TextField("", text: $draft)
          .overlay(alignment: .leading) {
            if draft.isEmpty {
              line(t("展览名称", "Exhibition name", "Nome della mostra")).opacity(0.56).allowsHitTesting(false)
            }
          }
          .focused($writing).submitLabel(.done).onSubmit {
            confirm()
          }
          .padding(.horizontal, 12).frame(height: 46)
          .background(Tone.paper, in: RoundedRectangle(cornerRadius: 11))
          .accessibilityLabel(t("展览名称", "Exhibition name", "Nome della mostra"))
          .onAppear { writing = true }
        HStack {
          line(t("最多 40 字", "Up to 40 characters", "Fino a 40 caratteri"))
          Spacer()
          Text(verbatim: String(draft.count) + " / 40").monospacedDigit()
        }.font(.caption).opacity(0.8)
      } else {
        line(removing ? t("只删除这份展览，保留作品和当前设置。", "Delete this show? Works and active settings will stay.",
                          "Eliminare la mostra? Opere e impostazioni attive resteranno intatte.") :
          t("用当前展品和设置覆盖这份展览，保留原名。", "Replace the saved works and settings? The name stays.",
            "Sostituire le opere e le impostazioni salvate? Il nome resta invariato."), lines: 4)
          .font(.subheadline)
      }
      HStack {
        button(t("取消", "Cancel", "Annulla")) { begin(nil) }
        button(label, gold: !removing, destructive: removing) { confirm() }
          .disabled(naming && (ExhibitionArchive.title(draft).isEmpty || draft.count > 40))
      }
    }
  }

  private var contents: some View {
    VStack(alignment: .leading, spacing: 16) {
      if !archive.readable || changed {
        property(t("展览记录有变化，请重新打开。", "Reopen to reload the exhibition list.", "Riapri per ricaricare l’elenco."), icon: "info.circle")
      } else {
        if let plan = current {
          VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(motion) { expandedCurrent.toggle() } } label: {
              header(plan, name: t("当前展览","Current show","Mostra attuale"), selected: expandedCurrent)
            }
            if expandedCurrent { programme(plan) }
            if editing == .create { editor(.create) }
            else { button(saveTitle, gold: true) { chosen = nil; expandedCurrent = false; begin(.create) } }
          }.padding(15).background(Tone.ink.opacity(0.065), in: RoundedRectangle(cornerRadius: 18))
        } else {
          property(t("请先选择可播放的作品。", "Select works to play first.", "Scegli prima le opere da mostrare."), icon: "info.circle")
        }
        line(t("保存在这台设备上", "Saved on this device", "Salvate sul dispositivo"))
          .font(.subheadline.weight(.semibold)).padding(.top, 5)
        if archive.shows.isEmpty {
          line(t("保存选好的作品和播放设置，下一次可直接使用。", "Save the selected works and playback settings to use again.",
                 "Salva le opere scelte e le impostazioni per riutilizzarle."), lines: 4)
            .font(.subheadline).opacity(0.72)
        }
        ForEach(archive.shows) { show in
          let active = chosen == show.id
          VStack(alignment: .leading, spacing: 12) {
            Button {
              begin(nil)
              withAnimation(motion) { chosen = active ? nil : show.id }
            } label: { header(show.plan, name: show.name, selected: active) }
            if active {
              if let editing { editor(editing) }
              else { programme(show.plan); actions(show) }
            }
          }.padding(15).background(Tone.ink.opacity(active ? 0.075 : 0.037), in: RoundedRectangle(cornerRadius: 18))
            .id(show.id)
        }
      }
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 2) {
        line(title).font(Tone.title(22))
        Spacer(minLength: 0)
        LanguageStrip()
        Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
          .keyboardShortcut(.cancelAction).accessibilityLabel(studio.t("close"))
      }.frame(height: 54)
      ScrollViewReader { reader in
        ScrollView(showsIndicators: false) {
          contents.padding(.vertical, 12)
        }.scrollDismissesKeyboard(.interactively)
          .task(id: chosen) {
            guard let chosen else { return }
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            withAnimation(motion) { reader.scrollTo(chosen, anchor: .top) }
          }
      }
    }.padding(.horizontal, 15).frame(maxWidth: 650).frame(maxWidth: .infinity)
      .foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .buttonStyle(TouchStyle()).preferredColorScheme(.light)
      .animation(reduce ? .easeOut(duration: 0.16) : Tone.resize, value: studio.lang)
      .onAppear { covers = studio.showCovers }
  }
}

// The editor works on a local snapshot. Switching faces or browsing other
// works here never changes the home card, playback queue or saved playlist.
struct ExhibitionLabelReader: View {
  private struct Page: Hashable {
    let slot: Int
    let leaves: Bool
  }
  private struct Plate {
    let page: Page
    let image: UIImage
  }
  let order: [Int]
  let theme: StitchTheme?
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var style: ExhibitionLabel
  @State private var alternate: Bool
  @State private var page: Page
  @State private var plate: Plate?
  @State private var failed = false
  @State private var retry = 0
  private struct Request: Equatable { let page: Page; let retry: Int }

  init(order: [Int], theme: StitchTheme?, options: ExhibitionOptions, leaves: Bool) {
    self.order = order
    self.theme = theme
    _style = State(initialValue: options.label)
    _alternate = State(initialValue: options.alternate)
    _page = State(initialValue: Page(slot: 0, leaves: leaves))
  }

  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.34) }
  private var phase: Double { studio.letterPhase }
  private func text(_ value: String) -> some View {
    Text(verbatim: value).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func advance(_ offset: Int) {
    guard !order.isEmpty else { return }
    page = Page(slot: (page.slot + order.count + offset) % order.count, leaves: page.leaves)
  }
  @MainActor private func load(_ request: Page) async {
    failed = false
    guard order.indices.contains(request.slot), request != plate?.page else { return }
    let plant = studio.plants[order[request.slot]]
    let decoded = await Resources.load(plant.photo(request.leaves), 1440, retainPreview: false)
    guard !Task.isCancelled, page == request else { return }
    guard let decoded else { failed = true; return }
    withAnimation(motion) { plate = Plate(page: request, image: decoded) }
  }

  private var header: some View {
    HStack(spacing: 4) {
      text(studio.text(ExhibitionLabel.heading)).font(Tone.title(22))
      Spacer(minLength: 0)
      LanguageStrip()
      Button { studio.editingLabels = false } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 44)
  }

  private var artwork: some View {
    GeometryReader { geo in
      let width = min(geo.size.width, geo.size.height * 0.75)
      ZStack {
        if let plate {
          Image(uiImage: plate.image).resizable().scaledToFit()
            .id(plate.page.slot * 2 + (plate.page.leaves ? 1 : 0))
            .transition(.opacity)
        } else if !failed { ProgressView() }
      }
      .frame(width: width, height: width / 0.75)
      .background(Tone.ink.opacity(0.035))
      .clipShape(RoundedRectangle(cornerRadius: min(22, width * 0.07)))
      .frame(width: geo.size.width, height: geo.size.height)
    }.accessibilityHidden(true)
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 24).onEnded { drag in
        let delta = drag.translation
        if abs(delta.width) > max(28, abs(delta.height)) { advance(delta.width < 0 ? 1 : -1) }
      })
      .overlay {
        if failed {
          Button { retry += 1 } label: {
            text(studio.wording("重新加载", "Retry", "Riprova"))
              .padding(12).background(Tone.paper, in: Capsule())
          }
        }
      }
  }

  private func label(short: Bool) -> some View {
    let current = plate?.page ?? page
    let plant = studio.plants[order[current.slot]]
    let message = style.caption(for: plant, theme: theme, leaves: current.leaves, language: studio.lang)
    let series = studio.lang == "it" ? studio.t("series") + " " + plant.collection : plant.collection + " " + studio.t("series")
    return VStack(spacing: short ? 3 : 7) {
      HStack(spacing: 10) {
        StoryMark().frame(width: short ? 60 : 78, height: short ? 15 : 20)
        text((theme.map { studio.text($0.exhibitionTitle) } ?? series).uppercased() + "  ·  " + plant.sku)
          .font(.caption2.weight(.semibold)).tracking(1).opacity(0.75)
      }.frame(height: short ? 16 : 22)
      Text(verbatim: plant.copy(studio.lang).name).translating(phase).font(Tone.title(short ? 20 : 26))
        .lineLimit(short ? 1 : 2).minimumScaleFactor(0.58).frame(height: short ? 26 : 64)
      Text(verbatim: message ?? "").translating(phase)
        .font(Tone.title(short ? 15 : 18)).lineLimit(3).minimumScaleFactor(0.7)
        .frame(height: short ? 54 : 67, alignment: .top)
        .accessibilityHidden(message == nil).id(style).transition(.opacity)
    }.multilineTextAlignment(.center)
      .id(current).transition(.opacity)
  }

  private func arrow(_ forward: Bool) -> some View {
    Button { advance(forward ? 1 : -1) } label: {
      Image(systemName: forward ? "chevron.right" : "chevron.left").frame(width: 44, height: 44)
    }.disabled(order.count < 2)
      .accessibilityLabel(forward ? studio.wording("下一件", "Next work", "Opera successiva") :
        studio.wording("上一件", "Previous work", "Opera precedente"))
  }

  private func controls(compact: Bool) -> some View {
    VStack(spacing: compact ? 2 : 6) {
      HStack(spacing: 2) {
        ChoiceRail(labels: [studio.potTitle, studio.leafTitle], selected: page.leaves ? 1 : 0, phase: phase) { index in
          page = Page(slot: page.slot, leaves: index == 1)
        }.frame(maxWidth: 222)
        Spacer(minLength: 0)
        arrow(false)
        Text(verbatim: "\(page.slot + 1) / \(order.count)").font(.caption.monospacedDigit())
          .lineLimit(1).minimumScaleFactor(0.75).frame(width: 50)
        arrow(true)
      }
      ChoiceRail(labels: ExhibitionLabel.allCases.map { studio.text($0.name) },
                 selected: ExhibitionLabel.allCases.firstIndex(of: style) ?? 0, phase: phase) { index in
        withAnimation(motion) { style = ExhibitionLabel.allCases[index] }
      }
      Text(studio.text(style.hint)).translating(phase).font(.footnote)
        .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.78)
        .frame(maxWidth: .infinity).frame(height: compact ? 36 : 46).opacity(0.8).id(style).transition(.opacity)
      Toggle(isOn: $alternate) {
        text(studio.wording("盆栽与叶片交替", "Alternate pot / leaf", "Alterna vasi e foglie"))
          .font(.subheadline)
      }.tint(Tone.ink).frame(height: compact ? 36 : 42)
      Button { studio.applyLabels(style, alternate: alternate) } label: {
        text(studio.wording("应用展签", "Apply labels", "Applica didascalie")).font(.headline)
          .frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
      }.buttonStyle(TouchStyle())
    }.frame(maxWidth: 530)
  }

  var body: some View {
    GeometryReader { geo in
      let wide = geo.size.width >= 540 && geo.size.width > geo.size.height * 1.07
      let short = geo.size.height < (wide ? 510 : 709)
      let compact = geo.size.height < (wide ? 330 : 575)
      let gap: CGFloat = compact ? 3 : (short ? 6 : 14)
      VStack(spacing: gap) {
        header
        if !order.isEmpty {
          if wide {
            HStack(spacing: compact ? 12 : 24) {
              VStack(spacing: gap) {
                artwork
                label(short: short)
              }
              ScrollView(showsIndicators: false) {
                controls(compact: compact).frame(maxWidth: .infinity)
              }.scrollBounceBehavior(.basedOnSize)
                .frame(width: min(510, max(274, geo.size.width * 0.49)),
                       height: min(max(1, geo.size.height - 60 - gap), compact ? 222 : 258))
            }
          } else {
            ScrollView(showsIndicators: false) {
              VStack(spacing: gap) {
                artwork.frame(height: max(86, geo.size.height - (compact ? 395 : (short ? 436 : 526))))
                label(short: short)
                controls(compact: compact)
              }.frame(maxWidth: .infinity)
            }.scrollBounceBehavior(.basedOnSize)
          }
        }
      }.padding(.horizontal, geo.size.width < 360 ? 12 : 20).padding(.vertical, 6)
        .frame(maxWidth: 1150, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .task(id: Request(page: page, retry: retry)) { await load(page) }
  }
}
