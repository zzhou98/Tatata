import SwiftUI

struct CollectionButton: View {
  let sets: ArrangementSets
  let scope: ArrangementSets.Scope?
  var source = false
  let open: () -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce

  private var caption: String {
    switch scope {
    case let .group(id):
      if let group = sets.groups.first(where: { $0.id == id }) { return group.name }
    case .unfiled: return studio.wording("未归集","Unfiled","Da ordinare")
    case .all where source: return studio.wording("已保存","Saved","Salvate")
    default: break
    }
    return source ? studio.wording("从搭配取叶","Leaf sources","Da raccolte") : studio.wording("搭配集","Collections","Raccolte")
  }
  var body: some View {
    let active = source ? scope != nil : scope != .all
    Button(action: open) {
      HStack(spacing: 5) {
        Image(systemName: active ? "folder.fill" : "folder")
        Text(verbatim: caption).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.62)
        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
      }.font(.subheadline.weight(.medium)).padding(.horizontal, source ? 12 : 8).frame(height: 34)
        .background(active ? Tone.gold : Tone.ink.opacity(0.07), in: Capsule())
        .frame(height: 44)
    }.animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
  }
}

// The same shelf filters saved designs or supplies the exact photographs used
// in a collection. Edits remain local until the user confirms them.
struct CollectionShelf: View {
  enum Purpose {
    case gallery, leaves, file(PlantArrangement)
  }
  let purpose: Purpose
  let saved: [PlantArrangement]
  let titles: [String:String]
  let sets: ArrangementSets
  let active: ArrangementSets.Scope?
  let commit: (ArrangementSets, ArrangementSets.Scope?) -> Void

  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @FocusState private var writing: Bool
  @State private var editing: ArrangementSets.Group?
  @State private var draft = ArrangementSets.Group()
  @State private var memberships: Set<UUID> = []
  @State private var deleting = false

  init(_ purpose: Purpose, saved: [PlantArrangement], titles: [String:String] = [:],
       sets: ArrangementSets, active: ArrangementSets.Scope? = nil,
       commit: @escaping (ArrangementSets, ArrangementSets.Scope?) -> Void) {
    self.purpose = purpose
    self.saved = saved
    self.titles = titles
    self.sets = sets
    self.active = active
    self.commit = commit
    if case .file(let item) = purpose { _memberships = State(initialValue: sets.containing(item)) }
  }
  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.34) }
  private var filing: PlantArrangement? {
    if case .file(let design) = purpose { return design }
    return nil
  }
  private var sourcing: Bool {
    if case .leaves = purpose { return true }
    return false
  }
  private var existing: Bool { sets.groups.contains { $0.id == draft.id } }
  private var creating: Bool { !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  private var valid: Bool { (filing != nil && !creating) || sets.valid(draft) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.68)
  }
  private var heading: String {
    if editing != nil {
      return existing ? t("编辑搭配集","Edit collection","Modifica raccolta")
                      : t("新建搭配集","New collection","Nuova raccolta")
    }
    if filing != nil { return t("加入搭配集","Add to collections","Aggiungi alle raccolte") }
    if sourcing { return t("从搭配取叶","Leaves from designs","Foglie dalle composizioni") }
    return t("搭配集","Collections","Raccolte")
  }
  private func finish(_ next: ArrangementSets, _ scope: ArrangementSets.Scope?) {
    writing = false
    commit(next, scope)
    dismiss()
  }
  private func edit(_ group: ArrangementSets.Group) {
    withAnimation(motion) { draft = group; editing = group }
  }
  private func save() {
    guard valid else { return }
    var next = sets
    if let item = filing {
      var ids = memberships
      if creating {
        guard next.save(draft) else { return }
        ids.insert(draft.id)
      }
      next.file(item, in: ids)
      finish(next, active)
    } else if editing != nil, next.save(draft) {
      finish(next, .group(draft.id))
    }
  }
  private func deleteGroup() {
    var next = sets
    next.remove(draft.id)
    finish(next, active == .group(draft.id) ? .all : active)
  }
  private func name(_ item: PlantArrangement) -> String {
    titles[item.id] ?? t("搭配","Design","Opera") + String(format: " %02d", (saved.firstIndex(of: item) ?? 0) + 1)
  }

  @ViewBuilder private var newButton: some View {
    if case .gallery = purpose, editing == nil {
      Button { edit(.init()) } label: {
        HStack(spacing: 5) {
          Image(systemName: "plus")
          line(t("新建","New","Nuova"))
        }.font(.subheadline.weight(.semibold)).padding(.horizontal, 15)
          .frame(height: 38).background(Tone.gold, in: Capsule()).frame(height: 44)
      }
    }
  }
  private func toolbar(short: Bool) -> some View {
    HStack {
      LanguageStrip()
      Spacer(minLength: 0)
      if short {
        line(heading).font(Tone.title(22))
        Spacer(minLength: 0)
        newButton
      }
      if editing != nil || filing != nil {
        Button(action: save) {
          line(t("保存","Save","Salva")).font(.subheadline.weight(.semibold))
            .padding(.horizontal, 18).frame(height: 38).background(Tone.gold, in: Capsule()).frame(height: 44)
        }.keyboardShortcut(.defaultAction).disabled(!valid).opacity(valid ? 1 : 0.45)
      }
      Button {
        if editing != nil { writing = false; withAnimation(motion) { editing = nil } }
        else { dismiss() }
      } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
        .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 44)
  }

  private var nameField: some View {
    let hint = filing == nil ? t("搭配集名称","Collection name","Nome raccolta")
      : t("也可新建一个搭配集","Or create a collection","Oppure crea una raccolta")
    return VStack(spacing: 3) {
      HStack(spacing: 8) {
        Image(systemName: filing == nil ? "pencil" : "folder.badge.plus")
        TextField("", text: $draft.name)
          .focused($writing).accessibilityLabel(hint).submitLabel(.done).onSubmit { writing = false }
          .overlay(alignment: .leading) {
            if draft.name.isEmpty { line(hint).opacity(0.6).allowsHitTesting(false).accessibilityHidden(true) }
          }
        Text("\(draft.name.count)/24").monospacedDigit().font(.caption)
          .foregroundStyle(draft.name.count > 24 ? Color.red : Tone.ink.opacity(0.65))
      }.padding(.horizontal, 14).frame(height: 46).background(Tone.ink.opacity(0.06), in: Capsule())
      if creating && !valid {
        line(draft.name.count > 24 ? t("请使用 24 个字符以内","Use up to 24 characters","Massimo 24 caratteri")
             : t("已有同名搭配集","That name is taken","Nome già in uso"))
          .font(.caption).foregroundStyle(Color.red)
      }
    }
  }
  private func check(_ selected: Bool) -> some View {
    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
      .font(.title3).foregroundStyle(selected ? Tone.ink : Tone.ink.opacity(0.32), Tone.gold)
      .background(selected ? Tone.gold : .clear, in: Circle()).accessibilityHidden(true)
  }
  @ViewBuilder private func cover(_ items: [PlantArrangement]) -> some View {
    if items.isEmpty {
      Image(systemName: "folder").frame(width: 52, height: 62)
        .background(Tone.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
    } else {
      HStack(spacing: -18) {
        ForEach(items.prefix(2)) { item in
          ArrangementArt(design: item, branded: false, previewPixels: 250)
            .frame(width: 42, height: 56).clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Tone.paper, lineWidth: 1.5))
        }
      }
    }
  }
  private func row(_ group: ArrangementSets.Group) -> some View {
    let scope = ArrangementSets.Scope.group(group.id)
    let items = sets.designs(saved, in: scope)
    let selected = filing == nil ? active == scope : memberships.contains(group.id)
    return HStack(spacing: 5) {
      Button {
        if filing != nil {
          writing = false
          withAnimation(motion) { memberships.formSymmetricDifference([group.id]) }
        } else { finish(sets, scope) }
      } label: {
        HStack(spacing: 12) {
          cover(items).frame(width: 66, height: 64)
          VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: group.name).font(Tone.title(19)).lineLimit(2).multilineTextAlignment(.leading)
            let count = ArrangementSets.codes(items).count
            let unit = items.count == 1 ? t("份搭配","design","composizione") : t("份搭配","designs","composizioni")
            line("\(items.count) " + unit + " · \(count) " + t("片单叶","leaves","foglie"))
              .font(.caption).opacity(0.72)
          }
          Spacer(minLength: 0)
          if selected || filing != nil { check(selected) }
        }.contentShape(Rectangle())
      }.accessibilityAddTraits(selected ? .isSelected : [])
      if case .gallery = purpose {
        Button { edit(group) } label: { Image(systemName: "pencil").frame(width: 44, height: 44) }
          .accessibilityLabel(t("编辑","Edit","Modifica") + " " + group.name)
      }
    }.padding(.horizontal, 10).padding(.vertical, 7)
      .background(Tone.ink.opacity(selected ? 0.09 : 0.035), in: RoundedRectangle(cornerRadius: 16))
  }
  private func shortcut(_ scope: ArrangementSets.Scope?, title: String, symbol: String, count: Int) -> some View {
    Button { finish(sets, scope) } label: {
      HStack(spacing: 10) {
        Image(systemName: symbol).frame(width: 26)
        line(title)
        Spacer()
        Text(String(count)).monospacedDigit().opacity(0.66)
        if active == scope { check(true) }
      }.padding(.horizontal, 10).frame(minHeight: 46).contentShape(Rectangle())
    }.accessibilityAddTraits(active == scope ? .isSelected : [])
  }
  private var browser: some View {
    VStack(spacing: 9) {
      if let item = filing {
        HStack(spacing: 14) {
          cover([item])
          VStack(alignment: .leading, spacing: 3) {
            line(name(item)).font(Tone.title(21))
            line(t("可同时加入多个搭配集","Choose one or more collections","Puoi scegliere più raccolte"))
              .font(.caption).opacity(0.72)
          }
          Spacer(minLength: 0)
        }
        nameField
      } else if sourcing {
        shortcut(nil, title: t("全部单叶","All leaves","Tutte le foglie"), symbol: "leaf",
                 count: studio.plants.reduce(0) { $0 + $1.leafCount })
        shortcut(.all, title: t("来自全部已保存搭配","All saved designs","Da tutte le composizioni"),
                 symbol: "bookmark", count: ArrangementSets.codes(saved).count)
      } else {
        shortcut(.all, title: t("全部搭配","All designs","Tutte le composizioni"),
                 symbol: "square.grid.2x2", count: saved.count)
        shortcut(.unfiled, title: t("未归集","Unfiled","Da ordinare"),
                 symbol: "tray", count: sets.designs(saved, in: .unfiled).count)
      }
      Divider().padding(.vertical, 4)
      if sets.groups.isEmpty && filing == nil {
        Text(studio.wording("在「我的搭配」里新建搭配集，按主题整理作品，再从中挑选单叶。",
                            "Create a collection in My arrangements to group designs and reuse their leaves.",
                            "Crea una raccolta in Le mie composizioni per raggruppare le opere e riutilizzarne le foglie."))
          .translating(studio.letterPhase).multilineTextAlignment(.center).font(.subheadline)
          .opacity(0.72).padding(18)
      }
      LazyVStack(spacing: 9) {
        ForEach(sets.groups) { group in row(group) }
      }
    }
  }

  private func tile(_ item: PlantArrangement) -> some View {
    let selected = draft.members.contains(item.id)
    return Button {
      writing = false
      withAnimation(motion) { draft.members.formSymmetricDifference([item.id]) }
    } label: {
      VStack(spacing: 6) {
        ArrangementArt(design: item, branded: false, previewPixels: ArrangementArt.thumbnailPixels)
          .clipShape(RoundedRectangle(cornerRadius: 13))
          .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(selected ? Tone.ink : .clear, lineWidth: 2))
          .overlay(alignment: .topTrailing) {
            check(selected).background(Tone.paper, in: Circle()).padding(8)
          }
        line(name(item)).font(.subheadline.weight(.medium)).frame(height: 22)
      }
    }.accessibilityAddTraits(selected ? .isSelected : [])
  }
  private var editor: some View {
    VStack(spacing: 10) {
      nameField
      HStack {
        line(t("选择搭配","Select designs","Scegli le composizioni")).font(.headline)
        Text("\(draft.members.count) / \(saved.count)").font(.caption).monospacedDigit()
        Spacer()
        if existing {
          Button(role: .destructive) { writing = false; deleting = true } label: {
            Image(systemName: "trash").frame(width: 44, height: 44)
          }.accessibilityLabel(t("删除搭配集","Delete collection","Elimina raccolta"))
        }
      }.frame(height: 44)
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 116, maximum: 204), spacing: 14)], spacing: 18) {
        ForEach(saved) { tile($0) }
      }
    }
  }

  var body: some View {
    GeometryReader { geo in
      let short = geo.size.height < 500 && geo.size.width >= 580
      VStack(spacing: short ? 3 : 8) {
        toolbar(short: short)
        if !short {
          HStack(spacing: 6) {
            line(heading).font(Tone.title(26))
            Spacer(minLength: 0)
            newButton
          }.frame(height: 44)
        }
        ScrollView(.vertical, showsIndicators: false) {
          if editing != nil { editor } else { browser }
        }.scrollDismissesKeyboard(.interactively).id(editing?.id)
      }.frame(maxWidth: 630).padding(.horizontal, 18).padding(.vertical, short ? 4 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }.foregroundStyle(Tone.ink)
      .background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      .alert(t("删除搭配集？","Delete collection?","Eliminare la raccolta?"), isPresented: $deleting) {
        Button(role: .destructive, action: deleteGroup) { line(t("删除","Delete","Elimina")) }
        Button(role: .cancel) { } label: { line(t("取消","Cancel","Annulla")) }
      } message: {
        line(t("只删除搭配集，所有作品仍保留在「我的搭配」。",
               "Every design will remain in My arrangements.",
               "Tutte le opere resteranno in Le mie composizioni."))
      }
      .task { if studio.replayingAlbum { try? await replay() } }
  }

  private func replay() async throws {
    try await Task.sleep(for: .milliseconds(500))
    if sourcing, let first = sets.groups.first {
      finish(sets, .group(first.id))
    } else if case .gallery = purpose, saved.count == 3, sets.groups.isEmpty {
      edit(.init())
      try await Task.sleep(for: .milliseconds(440))
      draft.name = "Finestra"
      draft.members = [saved[0].id, saved[1].id]
      studio.translate(to: "it", reduce: reduce)
      studio.translate(to: "en", reduce: reduce)
      try await Task.sleep(for: .milliseconds(1150))
      guard studio.lang == "en", draft.name == "Finestra", draft.members.count == 2 else { return }
      save()
    }
  }
}
