import SwiftUI

struct DraftShelf: View {
  let archive: DraftArchive
  let snapshot: ArrangementDraft
  let active: UUID?
  let resume: (ArrangementDraft) -> Void
  let renamed: (ArrangementDraft) -> Void
  let removed: (UUID) -> Void
  let fresh: () -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var drafts = [ArrangementDraft]()
  @State private var naming: ArrangementDraft?
  @State private var copying = false
  @State private var name = ""
  @State private var removal: ArrangementDraft?
  @State private var failed = false
  @FocusState private var writing: Bool

  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.34) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func title(_ item: ArrangementDraft) -> String {
    if !item.name.isEmpty { return item.name }
    let sku = item.design.leaves[item.slot]
    return studio.plants.first(where: { $0.sku == sku })?.copy(studio.lang).name ?? sku
  }
  private func refresh() {
    do { drafts = try archive.read(plants: studio.plants) }
    catch { failed = true }
  }
  private func edit(_ item: ArrangementDraft, asCopy: Bool) {
    withAnimation(motion) {
      copying = asCopy
      name = asCopy ? "" : item.name
      naming = item
    }
  }
  private func finish() {
    guard var item = naming, name.count <= 24 else { return }
    if copying { item = item.copy(named: name) }
    else { item.name = PlantArrangement.cleanTitle(name) }
    do {
      try archive.write(item)
      writing = false
      if copying {
        resume(item)
        dismiss()
      } else {
        renamed(item)
        withAnimation(motion) { refresh(); naming = nil }
      }
    } catch { failed = true }
  }
  private func delete(_ item: ArrangementDraft) {
    do {
      try archive.remove(item.id)
      removed(item.id)
      withAnimation(motion) { drafts.removeAll { $0.id == item.id } }
    } catch { failed = true }
  }
  private func open(_ item: ArrangementDraft) {
    if item.id != active { resume(item) }
    dismiss()
  }
  private func position(_ index: Int) -> String {
    [t("左","Left","Sinistra"),t("右","Right","Destra"),t("中","Centre","Centro")][index]
  }
  private func thumbnail(_ item: ArrangementDraft, width: CGFloat) -> some View {
    ArrangementArt(design: item.design, branded: false, previewPixels: ArrangementArt.thumbnailPixels)
      .frame(width: width, height: width * 4 / 3)
      .clipShape(RoundedRectangle(cornerRadius: 13))
      .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Tone.ink.opacity(0.08)))
  }
  private func summary(_ item: ArrangementDraft) -> some View {
    let count = item.history.pins.count
    return VStack(alignment: .leading, spacing: 5) {
      line(title(item)).font(Tone.title(20))
      HStack(spacing: 5) {
        line(position(item.slot))
        Text(verbatim: item.design.photoCode(item.slot)).monospacedDigit()
        if count > 0 {
          Image(systemName: "pin.fill")
            .accessibilityLabel(t("固定位置","Pinned positions","Posizioni bloccate"))
          Text(String(count))
        }
      }.font(.caption).opacity(0.78)
      HStack(spacing: 5) {
        Image(systemName: "arrow.uturn.backward").accessibilityLabel(t("撤销","Undo","Annulla"))
        Text(String(item.history.undoCount))
        Image(systemName: "arrow.uturn.forward").accessibilityLabel(t("重做","Redo","Ripeti"))
        Text(String(item.history.redoCount))
      }.font(.caption.monospacedDigit()).opacity(0.78)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func card(_ item: ArrangementDraft) -> some View {
    let current = item.id == active
    return VStack(spacing: 5) {
      Button { open(item) } label: {
        HStack(spacing: 12) {
          thumbnail(item, width: 87)
          VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
              if current {
                line(t("当前","Current","Attuale")).font(.caption.weight(.medium))
                  .padding(.horizontal, 8).frame(height: 22).background(Tone.gold, in: Capsule())
              }
              Text(item.updated, format: .dateTime.month(.twoDigits).day(.twoDigits).hour().minute())
                .environment(\.locale, Locale(identifier: studio.lang == "zh" ? "zh_CN" : studio.lang == "it" ? "it_IT" : "en_GB"))
                .font(.caption.monospacedDigit()).opacity(0.7).lineLimit(1).minimumScaleFactor(0.72)
            }.frame(height: 22)
            summary(item)
          }
          Image(systemName: "chevron.right").font(.caption).opacity(0.6)
        }.contentShape(Rectangle())
      }.accessibilityHint(t("继续编辑","Continue editing","Continua la modifica"))
      HStack(spacing: 2) {
        Button { edit(item, asCopy: false) } label: {
          HStack(spacing: 5) {
            Image(systemName: "pencil")
            line(t("改名","Rename","Rinomina"))
          }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        Button { edit(item, asCopy: true) } label: {
          HStack(spacing: 5) {
            Image(systemName: "doc.on.doc")
            line(t("编辑副本","Edit a copy","Modifica copia"))
          }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        Button { removal = item } label: {
          Image(systemName: "trash").frame(width: 44, height: 44)
        }.accessibilityLabel(t("删除草稿","Delete draft","Elimina bozza") + " " + title(item))
      }.font(.subheadline.weight(.medium))
    }.padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 3)
      .background(Tone.ink.opacity(current ? 0.08 : 0.04), in: RoundedRectangle(cornerRadius: 19))
  }
  private func list(compact: Bool) -> some View {
    VStack(spacing: 14) {
      Text(studio.wording("修改搭配后自动存到本机。点草稿继续，或编辑副本尝试另一种搭配。",
                          "Edits are saved on this device. Open a draft to continue, or edit a copy to try another idea.",
                          "Le modifiche restano su questo dispositivo. Apri una bozza per continuare o modifica una copia per provare un’altra idea."))
        .translating(studio.letterPhase).font(.subheadline).opacity(0.75)
        .lineLimit(compact ? 3 : 2, reservesSpace: true).minimumScaleFactor(0.78)
        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
      if active == nil {
        Button { edit(snapshot, asCopy: true) } label: {
          HStack(spacing: 10) {
            thumbnail(snapshot, width: 54)
            line(t("以当前搭配新建草稿","Start a draft from this design","Crea una bozza da questa composizione"))
              .font(.subheadline.weight(.medium))
            Spacer(minLength: 0)
            Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Tone.ink, Tone.gold)
          }.padding(10).background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
        }
      }
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 270, maximum: 515), spacing: 14)], spacing: 14) {
        ForEach(drafts) { item in card(item) }
      }
    }.padding(.vertical, 8)
  }
  private func editor(_ item: ArrangementDraft) -> some View {
    let hint = t("草稿名称","Draft name","Nome della bozza")
    return VStack(spacing: 14) {
      HStack(spacing: 12) {
        thumbnail(item, width: 94)
        summary(item)
      }
      HStack(spacing: 6) {
        TextField("", text: $name)
          .focused($writing).accessibilityLabel(hint).submitLabel(.done).onSubmit(finish)
          .overlay(alignment: .leading) {
            if name.isEmpty { line(hint).opacity(0.58).allowsHitTesting(false) }
          }
        Text("\(name.count)/24").monospacedDigit().font(.caption)
          .foregroundStyle(name.count > 24 ? Color.red : Tone.ink)
      }.padding(14).background(Tone.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
      line(t("留空使用所选叶片名称","Leave blank to use the selected leaf’s name",
             "Lascia vuoto per usare il nome della foglia")).font(.caption).opacity(0.72)
      Button(action: finish) {
        line(copying ? t("建立并继续","Create and edit","Crea e modifica") : t("保存","Save","Salva"))
          .font(.body.weight(.medium)).frame(maxWidth: .infinity, minHeight: 46).background(Tone.gold, in: Capsule())
      }.disabled(name.count > 24).opacity(name.count > 24 ? 0.44 : 1)
    }.frame(maxWidth: 470).padding(.vertical, 10)
  }
  private var heading: String {
    if naming == nil { return t("创作草稿","Drafts","Bozze") }
    return copying ? t("新建草稿","New draft","Nuova bozza") : t("草稿改名","Rename draft","Rinomina bozza")
  }
  @ViewBuilder private var start: some View {
    if naming == nil && active != nil {
      Button { fresh(); dismiss() } label: {
        HStack(spacing: 4) {
          Image(systemName: "plus")
          line(t("另起一份","Start fresh","Ricomincia"))
        }.font(.subheadline.weight(.medium)).padding(.horizontal, 12)
          .frame(height: 36).background(Tone.gold, in: Capsule()).frame(height: 44)
      }
    }
  }
  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 500 && geo.size.width > 560
      VStack(spacing: short ? 0 : 5) {
        HStack {
          LanguageStrip()
          Spacer()
          if short {
            line(heading).font(Tone.title(22))
            Spacer()
            start
          }
          Button {
            writing = false
            if naming != nil { withAnimation(motion) { naming = nil } } else { dismiss() }
          } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
            .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
        }
        if !short {
          HStack {
            line(heading).font(Tone.title(26))
            Spacer(minLength: 4)
            start
          }.frame(height: 44)
        }
        ScrollView(.vertical, showsIndicators: false) {
          if let naming { editor(naming) } else { list(compact: geo.size.width < 525) }
        }.scrollDismissesKeyboard(.interactively).id(naming?.id)
      }.frame(maxWidth: 864).padding(.horizontal, 16).padding(.vertical, short ? 3 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }.foregroundStyle(Tone.ink)
      .background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .onAppear(perform: refresh)
      .alert(t("删除草稿？","Delete draft?","Eliminare la bozza?"),
             isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
             presenting: removal) { item in
        Button(role: .destructive) { delete(item) } label: { line(t("删除","Delete","Elimina")) }
        Button(role: .cancel) {} label: { line(t("取消","Cancel","Annulla")) }
      } message: { item in
        line(title(item) + t(" 的编辑记录会被删除，已保存的搭配不受影响。",
                              " and its edit history will be deleted. Saved designs are kept.",
                              " e la sua cronologia saranno eliminate. Le composizioni salvate restano."))
      }
      .alert(t("暂时无法访问草稿","Couldn’t access drafts","Bozze non disponibili"), isPresented: $failed) {
        Button { refresh() } label: { line(t("重试","Retry","Riprova")) }
      }
  }
}
