import SwiftUI

// Scrubbing and comparisons only affect this sheet. Accepting a pose records
// one step in the arrangement editor, regardless of how many leaves changed.
struct LeafPoseView: View {
  let original: PlantArrangement
  let apply: (PlantArrangement, Int) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var draft: PlantArrangement
  @State private var slot: Int
  @State private var comparing = false
  @GestureState private var turn: Double = 0

  init(design: PlantArrangement, slot: Int, apply: @escaping (PlantArrangement, Int) -> Void) {
    original = design
    _draft = State(initialValue: design)
    _slot = State(initialValue: slot)
    self.apply = apply
  }
  private var motion: Animation { reduce ? .easeOut(duration: 0.13) : .smooth(duration: 0.31) }
  private var preview: PlantArrangement {
    if comparing { return original }
    guard turn != 0 else { return draft }
    var item = draft
    item.rotate(slot, byDegreesFromDefault: draft.angle(slot) + Int(turn.rounded()))
    return item
  }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func label(_ value: String) -> some View {
    Text(value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.68)
  }
  private func position(_ i: Int) -> String {
    [t("左叶","Left","Sinistra"), t("右叶","Right","Destra"), t("中叶","Centre","Centro")][i]
  }
  private func select(_ i: Int) {
    withAnimation(motion) { slot = i }
  }
  private func adjust(_ value: Int) {
    draft.rotate(slot, byDegreesFromDefault: value)
  }
  private func compare() {
    withAnimation(motion) { comparing.toggle() }
  }
  private func reset() {
    withAnimation(motion) { draft.resetPose() }
  }
  private func accept() {
    guard !comparing, draft != original else { return }
    apply(draft, slot)
    dismiss()
  }
  private var toolbar: some View {
    HStack {
      LanguageStrip()
      Spacer()
      Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
        .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 44)
  }
  private var heading: some View {
    HStack(spacing: 6) {
      label(t("调整叶姿","Leaf angles","Posa delle foglie")).font(Tone.title(25))
      Spacer(minLength: 0)
      Button(action: compare) {
        HStack(spacing: 5) {
          Image(systemName: comparing ? "arrow.uturn.backward" : "eye")
          label(comparing ? t("返回调整","Back to edit","Modifica") : t("查看原样","Original","Originale"))
        }.font(.subheadline.weight(.medium)).padding(.horizontal, 12).frame(height: 34)
          .background(comparing ? Tone.gold : Tone.ink.opacity(0.06), in: Capsule())
          .frame(height: 44)
      }.disabled(draft == original).opacity(draft == original ? 0.44 : 1)
    }.animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
  }
  private var art: some View {
    let item = preview
    return ArrangementArt(design: item)
      .aspectRatio(0.75, contentMode: .fit)
      .overlay {
        GeometryReader { geo in
          if !comparing {
            ForEach(item.leaves.indices, id: \.self) { i in
              let selected = slot == i
              Circle().fill(selected ? Tone.gold : Tone.paper.opacity(0.82))
                .frame(width: selected ? 15 : 10, height: selected ? 15 : 10)
                .overlay(Circle().stroke(Tone.ink.opacity(0.85), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.35), radius: 3)
                .position(item.magnet(i, in: geo.size))
            }
          }
        }.allowsHitTesting(false)
      }
      .background(Tone.paper, in: RoundedRectangle(cornerRadius: 19))
      .clipShape(RoundedRectangle(cornerRadius: 19))
      .shadow(color: .black.opacity(0.12), radius: 9, y: 5)
      .overlay {
        GeometryReader { geo in
          Color.clear.contentShape(Rectangle())
            .onTapGesture { point in
              if let i = draft.target(at: point, in: geo.size) { select(i) }
            }
            .simultaneousGesture(RotationGesture()
              .updating($turn) { angle, value, _ in value = angle.degrees }
              .onEnded { angle in adjust(draft.angle(slot) + Int(angle.degrees.rounded())) })
        }.allowsHitTesting(!comparing)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(item.checklist(plants: studio.plants, language: studio.lang))
  }
  private func step(_ delta: Int) -> some View {
    let next = draft.angle(slot) + delta
    let allowed = abs(next) <= draft.angleLimit(slot)
    return Button {
      withAnimation(motion) { adjust(next) }
    } label: {
      Image(systemName: delta < 0 ? "rotate.left" : "rotate.right").frame(width: 44, height: 44)
    }.disabled(!allowed).opacity(allowed ? 1 : 0.35)
      .accessibilityLabel(delta < 0 ? t("逆时针一度","One degree anticlockwise","Un grado in senso antiorario")
                          : t("顺时针一度","One degree clockwise","Un grado in senso orario"))
  }
  private func depth(_ forward: Bool) -> some View {
    let order = draft.backToFront
    let allowed = slot != (forward ? order.last : order.first)
    return Button {
      withAnimation(motion) { draft.moveLayer(slot, forward: forward) }
    } label: {
      HStack(spacing: 6) {
        Image(systemName: forward ? "square.2.layers.3d.top.filled" : "square.2.layers.3d.bottom.filled")
        label(forward ? t("前移一层","Bring forward","Porta avanti") : t("后移一层","Send back","Porta indietro"))
      }.font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
        .background(Tone.ink.opacity(0.065), in: Capsule())
    }.disabled(!allowed).opacity(allowed ? 1 : 0.38)
  }
  private func controls(short: Bool) -> some View {
    let order = draft.displayOrder
    let limit = Double(draft.angleLimit(slot))
    let rotation = preview.angle(slot)
    let degrees = rotation > 0 ? "+\(rotation)°" : "\(rotation)°"
    return VStack(spacing: short ? 0 : 7) {
      ChoiceRail(labels: order.map(position), selected: order.firstIndex(of: slot) ?? 0,
                 phase: studio.letterPhase) { select(order[$0]) }
      HStack(spacing: 6) {
        label(draft.photoCode(slot)).font(.subheadline.monospacedDigit())
        Spacer(minLength: 0)
        label(t("角度微调","Adjustment","Rotazione")).font(.caption).opacity(0.72)
        Text(degrees).monospacedDigit().font(.headline).frame(minWidth: 50, alignment: .trailing)
          .contentTransition(.numericText(value: Double(rotation)))
      }.padding(.horizontal, 8).frame(height: 30)
      HStack(spacing: 4) {
        step(-1)
        Slider(value: Binding(get: { Double(rotation) }, set: { adjust(Int($0.rounded())) }),
               in: -limit...limit, step: 1)
          .tint(Tone.ink).accessibilityLabel(position(slot)).accessibilityValue(degrees)
        step(1)
      }
      HStack(spacing: 10) { depth(false); depth(true) }
    }.disabled(comparing).opacity(comparing ? 0.48 : 1)
  }
  private var footer: some View {
    HStack(spacing: 10) {
      Button(action: reset) {
        HStack(spacing: 5) {
          Image(systemName: "arrow.counterclockwise")
          label(t("全部复位","Reset all","Reimposta"))
        }.frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
      }.disabled(!draft.hasPose).opacity(draft.hasPose ? 1 : 0.38)
      Button(action: accept) {
        label(t("采用叶姿","Apply","Applica")).frame(maxWidth: .infinity, minHeight: 46)
          .background(Tone.gold, in: Capsule())
      }.disabled(draft == original).opacity(draft == original ? 0.44 : 1)
        .keyboardShortcut(.defaultAction)
    }.font(.body.weight(.medium)).disabled(comparing).opacity(comparing ? 0.48 : 1)
  }

  var body: some View {
    GeometryReader { geo in
      let wide = geo.size.width >= 580 && geo.size.width > geo.size.height * 0.91
      let short = geo.size.height < 500
      let controlsWidth = min(425, geo.size.width * 0.49)
      let spread = min(1110, max(1, geo.size.height - (short ? 6 : 20)) * 0.75 + controlsWidth + 22 + 40)
      let layout = wide ? AnyLayout(HStackLayout(spacing: 22)) : AnyLayout(VStackLayout(spacing: 8))
      VStack(spacing: 3) {
        if !wide { toolbar; heading }
        layout {
          art.frame(maxWidth: .infinity, maxHeight: .infinity)
          VStack(spacing: short ? 1 : 10) {
            if wide { toolbar; heading }
            if short {
              PageScroll { controls(short: true) }
                .scrollBounceBehavior(.basedOnSize)
            } else {
              controls(short: false)
            }
            footer
          }.frame(width: wide ? controlsWidth : nil)
        }
      }.padding(.horizontal, wide ? 20 : 18).padding(.vertical, short ? 3 : 10)
        .frame(maxWidth: wide ? spread : 540).frame(maxWidth: .infinity, maxHeight: .infinity)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea()).buttonStyle(TouchStyle())
      .sensoryFeedback(.selection, trigger: draft.backToFront)
      .task { if studio.replayingAlbum { try? await replay() } }
  }

  private func replay() async throws {
    try await Task.sleep(for: .milliseconds(520))
    adjust(-12)
    draft.moveLayer(slot, forward: true)
    select(2)
    adjust(9)
    let edited = draft
    guard edited.angle(0) == -12, edited.angle(2) == 9,
          edited.backToFront == [1,0,2] else { return }
    compare()
    try await Task.sleep(for: .milliseconds(450))
    guard preview == original else { return }
    compare()
    for lang in ["en","it","zh"] {
      studio.translate(to: lang, reduce: reduce)
      try await Task.sleep(for: .milliseconds(1100))
      guard studio.lang == lang, preview == edited, slot == 2 else { return }
    }
    reset()
    guard draft == original else { return }
    draft = edited
    print("LeafPose applied", draft.id); fflush(stdout)
    accept()
  }
}
