import SwiftUI
import UIKit

extension Studio {
  var studyTitle: String {
    wording("探索刺绣", "Explore the embroidery", "Esplora il ricamo")
  }
}

struct EmbroideryReader: View {
  let plant: Plant
  let study: StitchStudy
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var colours = false
  @State private var reference = 0
  @State private var showPhoto = false
  private var studyImage: String? { showPhoto ? nil : plant.comparisonImage }
  @State private var focus: Focus
  init(plant: Plant, study: StitchStudy, initialFocus: Focus = .whole, initialStop: StitchStop? = nil) {
    self.plant = plant
    self.study = study
    _focus = State(initialValue: initialFocus)
    _stop = State(initialValue: initialStop)
  }
  @State private var light = SheenSetting()
  @State private var inspecting = false
  @State private var tourReturn = StitchReturn()
  @State private var stop: StitchStop?
  @State private var tourLight = SheenSetting()
  private var site: StitchSite? {
    guard let stop else { return nil }
    return StitchTour.tours[plant.sku]?[stop]
  }
  private var running: Bool { stop != nil }
  private var lighting: Binding<SheenSetting> { running ? $tourLight : $light }
  private var tourMotion: Animation { reduce ? .easeOut(duration: 0.15) : .smooth(duration: 0.36) }
  @State private var entered = false
  @Namespace private var selected
  enum Focus: Int, CaseIterable { case whole, motif, edge, nature }
  private var botanicalPhoto: BotanicalPhoto { plant.botanicalPhotos[reference] }
  private func label(_ mode: Focus) -> String {
    switch mode {
    case .whole: return studio.wording("全貌", "Whole", "Intera")
    case .motif: return studio.wording("纹样", "Pattern", "Motivo")
    case .edge: return studio.wording("叶缘", "Edge", "Bordo")
    case .nature: return studio.wording("植物对照", "Compare", "Confronto")
    }
  }
  private func choose(_ mode: Focus) {
    guard mode != focus else { return }
    // Only the tab and the text fade here. UIKit owns the plate transform.
    focus = mode
  }
  private func toggleTour() {
    guard focus != .nature else { return }
    if !running {
      tourReturn.pose = nil
      light.settle()
      tourLight = light
    } else {
      tourLight.settle()
    }
    stop = running ? nil : (focus == .edge ? .border : .direction)
  }
  private var tourButton: some View {
    let title = running ? studio.wording("退出导览", "End tour", "Esci")
      : studio.wording("针脚导览", "Stitch tour", "Guida")
    return Button(action: toggleTour) {
      HStack(spacing: 5) {
        Image(systemName: running ? "chevron.backward" : "point.topleft.down.to.point.bottomright.curvepath")
          .contentTransition(.opacity)
        Text(title).translating(studio.letterPhase)
          .lineLimit(1).minimumScaleFactor(0.65)
      }.font(.subheadline.weight(.semibold))
        .padding(.horizontal, 10).frame(maxWidth: 124, minHeight: 34)
        .background(running ? Tone.gold : Tone.ink.opacity(0.07), in: Capsule())
        .frame(height: 44)
    }.accessibilityLabel(title)
      .animation(tourMotion, value: running)
  }
  var body: some View {
    GeometryReader { geo in
      let width = geo.size.width
      let wide = width >= 740 || width > geo.size.height * 1.15
      let margin = DetailLayout(geo.size, immersive: studio.immersive).pad
      let top = PageHeader(geo.size).top(studio.immersive, normal: geo.size.height < 500 ? 3 : 12)
      let spacing: CGFloat = geo.size.height < 500 ? 6 : 14
      let ratio: CGFloat = plant.sku == "ANA17" ? 0.75 : 0.97
      let w = max(1, width - 2 * margin)
      let h = max(1, geo.size.height - top - 44 - spacing - 12)
      let heading: CGFloat = h < 360 ? 24 : 32
      let gap: CGFloat = wide ? min(w * 0.05, 68) : 14
      let phone = !wide && width < 600
      let available = max(1, (wide ? h : h * 0.55) - heading)
      let artLimit = wide ? max(1, min(w * 0.55, w - gap - min(292, w * 0.58))) : w
      let art = phone ? w : min(artLimit, available * ratio)
      let notesWidth = wide ? max(1, min(480, w - art - gap)) : w
      VStack(spacing: spacing) {
        HStack(spacing: 0) {
          if width >= 600 {
            Text(studio.studyTitle).translating(studio.letterPhase).font(Tone.title(24)).lineLimit(1).minimumScaleFactor(0.7)
              .padding(.trailing, 14)
          }
          if focus != .nature {
            tourButton
          } else if width < 600 {
            Text(plant.sku).font(.subheadline.bold()).tracking(1.6)
          }
          Spacer(minLength: 4)
          LanguageStrip()
          Button { dismiss() } label: {
            Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
          }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
        }.frame(maxWidth: wide ? art + gap + notesWidth : w)
          .frame(height: 44).fixedSize(horizontal: false, vertical: true)
          .background(Tone.paper).zIndex(2)
          .animation(tourMotion, value: focus == .nature)
          .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
        Group {
          let height = art / ratio + heading
          let canvas = StitchCanvas(plant: plant, study: study, botanicalPhoto: botanicalPhoto,
                                    studyImage: studyImage, focus: focus, heading: heading,
                                    site: site, tourReturn: tourReturn, light: lighting, select: choose, inspecting: $inspecting)
            .frame(width: art, height: height)
            .contentShape(Rectangle())
          // On shorter phones keep the full width and the tips of ANA17.
          // Let the page scroll instead of squeezing the reading column.
          if phone && h - height - gap < 202 {
            ScrollViewReader { reader in
              ScrollView {
                VStack(alignment: .leading, spacing: gap) {
                  canvas.id("study-art")
                  tools
                  descriptionBody
                }.frame(width: w)
              }.scrollIndicators(.hidden)
                .onChange(of: running) { _, _ in
                  withAnimation(reduce ? nil : tourMotion) { reader.scrollTo("study-art", anchor: .top) }
                }
            }
          } else {
            let axis = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
            axis {
              canvas
              VStack(alignment: .leading, spacing: 12) {
                tools
                ScrollViewReader { reader in
                  ScrollView {
                    descriptionBody.padding(.trailing, PageHeader.scrollGutter).id("study-notes")
                  }.scrollBounceBehavior(.basedOnSize)
                    .onChange(of: focus) { _, _ in reader.scrollTo("study-notes", anchor: .top) }
                    .onChange(of: stop) { _, _ in reader.scrollTo("study-notes", anchor: .top) }
                }
              }
              .frame(width: notesWidth,
                     height: wide ? min(540, h) : max(1, h - height - gap))
              .opacity(entered ? 1 : 0).offset(y: entered || reduce ? 0 : 14)
            }.frame(width: w, height: h).contentShape(Rectangle())
          }
        }.frame(width: w, height: h).contentShape(Rectangle()).clipped()
      }.padding(.horizontal, margin).padding(.top, top).padding(.bottom, 12)
    }
    .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
    .background(Tone.paper.ignoresSafeArea())
    .pageOrigin(studio.immersive).statusBarHidden(studio.immersive)
    .persistentSystemOverlays(studio.immersive ? .hidden : .automatic)
    .onAppear {
      withAnimation(reduce ? nil : .smooth(duration: 0.48).delay(0.09)) { entered = true }
    }
    .task {
      if studio.replayingTour || studio.replayingAtlas || ProcessInfo.processInfo.environment["TATATA_LIGHT_REPLAY"] == "1" {
        await replayLight()
      }
    }
    .fullScreenCover(isPresented: $colours) {
      MaterialBook(plant: plant, page: .colours).environmentObject(studio)
    }
    .accessibilityAction(.escape) { dismiss() }
  }
  private var descriptionBody: some View {
    Group {
      if let site {
        VStack(alignment: .leading, spacing: 10) {
          localized { $0.text(site.note) }
            .font(.body).lineSpacing(4).id(stop).transition(.opacity)
          localized { $0.wording("轻点绣面回到观察点，双指缩放看细节。",
            "Tap the embroidery to recenter. Pinch to see the stitches up close.",
            "Tocca il ricamo per tornare al dettaglio. Pizzica per ingrandire.") }
            .font(.footnote).opacity(0.72)
        }.multilineTextAlignment(.leading)
      } else {
        notes
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
      .padding(.bottom, 20)
      .animation(tourMotion, value: stop)
      .animation(.easeInOut(duration: reduce ? 0.14 : 0.25), value: focus)
  }
  private var tools: some View {
    VStack(spacing: 12) {
      ZStack {
        if let stop {
          ChoiceRail(labels: [studio.wording("走线", "Direction", "Direzione"),
                              studio.wording("配色", "Colour", "Colore"),
                              studio.wording("包边", "Edging", "Bordatura")],
                     selected: stop.rawValue, phase: studio.letterPhase) { index in
            self.stop = StitchStop(rawValue: index)
          }.frame(height: 50).transition(.opacity)
        } else {
          tabs.transition(.opacity)
        }
      }.animation(tourMotion, value: running)
      ZStack {
        if focus == .nature {
          Label {
            Text(studio.wording("拖动分隔线 · 双指缩放", "Drag the divider · Pinch to zoom",
                                "Trascina la linea · Pizzica per lo zoom"))
              .translating(studio.letterPhase)
          } icon: { Image(systemName: "arrow.left.and.right") }
            .font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.opacity)
        } else {
          SheenControl(light: lighting, touring: running).transition(.opacity)
        }
      }.frame(height: 44)
        .animation(.easeInOut(duration: reduce ? 0.14 : 0.24), value: focus == .nature)
    }
  }
  private var tabs: some View {
    HStack(spacing: 0) {
      ForEach(Focus.allCases, id: \.self) { mode in
        Button { choose(mode) } label: {
          Text(label(mode)).translating(studio.letterPhase).font(.subheadline.weight(.semibold))
            .lineLimit(1).minimumScaleFactor(0.69)
            .frame(maxWidth: .infinity, minHeight: 44)
        }.accessibilityAddTraits(focus == mode ? .isSelected : [])
      }
    }.background {
      GeometryReader { area in
        let span = area.size.width / CGFloat(Focus.allCases.count)
        Capsule().fill(Tone.gold)
          .frame(width: span)
          .offset(x: CGFloat(focus.rawValue) * span)
          .animation(reduce ? nil : .smooth(duration: 0.36), value: focus)
      }.allowsHitTesting(false)
    }.padding(3).background(Tone.ink.opacity(0.065), in: Capsule())
  }
  // Reserve the largest translation at the actual column width. Neither the
  // scroll position nor the photos depend on the language being displayed.
  private func localized(_ text: (MenuCopy) -> String) -> some View {
    let ui = studio.catalog.ui
    let current = text(MenuCopy(lang: studio.lang, ui: ui))
    return ZStack(alignment: .topLeading) {
      Text(text(MenuCopy(lang: "zh", ui: ui))).hidden()
      Text(text(MenuCopy(lang: "en", ui: ui))).hidden()
      Text(text(MenuCopy(lang: "it", ui: ui))).hidden()
    }.accessibilityHidden(true)
      .overlay(alignment: .topLeading) {
        Text(current).translating(studio.letterPhase)
      }.accessibilityElement(children: .ignore).accessibilityLabel(current)
      .fixedSize(horizontal: false, vertical: true)
  }
  private var notes: some View {
    return VStack(alignment: .leading, spacing: 13) {
      localized { words in plant.sku + "   /   " + words.text(plant.motif) }
        .font(.caption.weight(.semibold)).tracking(1.3).opacity(0.72)
      localized { words in plant.copy(words.lang).name }.font(Tone.title(28)).fixedSize(horizontal: false, vertical: true)
      if focus == .nature {
        if studyImage != nil {
          localized { $0.wording("如果绣叶真的长在植物上，会是什么样？双击放大或还原。",
            "What if the embroidered leaves came to life? Double-tap to zoom in or out.",
            "E se le foglie ricamate prendessero vita? Tocca due volte per ingrandire o tornare alla vista iniziale.") }
        } else {
          localized { words in words.wording("左右拖动，对照绣叶与植物实拍。", "Drag to compare the embroidery with the plant.",
                           "Trascina per confrontare il ricamo e la pianta.") }
        }
        ScrollView(.horizontal, showsIndicators: false) {
          LazyHStack(spacing: 8) {
            let path = plant.comparisonImage
            Button { withAnimation(reduce ? nil : .smooth(duration: 0.28)) { showPhoto = false } } label: {
              Shot(path, size: 400).frame(width: 54, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay { if !showPhoto {
                  RoundedRectangle(cornerRadius: 12).inset(by: -2).stroke(Tone.gold, lineWidth: 3)
                    .matchedGeometryEffect(id: "photo", in: selected)
                } }
            }.accessibilityLabel(studio.wording("拟真叶片", "Simulated leaf", "Foglia simulata"))
              .accessibilityAddTraits(showPhoto ? [] : .isSelected)
            ForEach(plant.botanicalPhotos.indices, id: \.self) { i in
              Button {
                withAnimation(reduce ? nil : .smooth(duration: 0.28)) { reference = i; showPhoto = true }
              } label: {
                Shot(plant.botanicalPhotos[i].path, size: 200)
                  .frame(width: 54, height: 72).clipShape(RoundedRectangle(cornerRadius: 10))
                  .overlay {
                    if studyImage == nil && reference == i {
                      RoundedRectangle(cornerRadius: 12).inset(by: -2).stroke(Tone.gold, lineWidth: 3)
                        .matchedGeometryEffect(id: "photo", in: selected)
                    }
                  }
              }.accessibilityLabel(studio.text(plant.botanicalPhotos[i].caption))
                .accessibilityAddTraits(studyImage == nil && reference == i ? .isSelected : [])
            }
          }.padding(4)
        }.frame(height: 80)
        if studyImage == nil {
          localized { words in words.text(botanicalPhoto.caption) }.font(.headline)
          localized { words in plant.copy(words.lang).fieldNote }.lineSpacing(5)
        }
      } else {
        localized { words in focus == .whole
          ? words.wording("点按金色标记看细节，也可双指缩放。", "Tap a gold dot for detail or pinch to zoom.",
                           "Tocca un punto dorato per i dettagli o pizzica per lo zoom.")
          : words.wording("双指缩放 · 拖动查看 · 轻点还原", "Pinch to zoom, drag to pan, tap to reset",
                           "Pizzica per lo zoom, trascina per spostare, tocca per tornare") }
          .font(.subheadline.weight(.medium))
        localized { words in focus == .whole ? plant.copy(words.lang).designStory : focus == .motif ? plant.copy(words.lang).introduction :
          words.wording("沿着轮廓看一圈。留意叶尖与凹口处的绣线怎样转向，再看边缘的颜色如何与叶面衔接。",
                         "Follow the outline. Notice how the thread turns at the tips and folds, and where the border changes colour.",
                         "Segui il contorno. Osserva come cambia la direzione del filo sulle punte e nelle pieghe e dove il bordo cambia colore.") }
          .lineSpacing(5).fixedSize(horizontal: false, vertical: true).id(focus)
        Divider()
        Button { colours = true } label: {
          HStack {
            Image(systemName: "swatchpalette")
            localized { $0.text(MaterialPage.colours.label) }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption)
          }.font(.subheadline.weight(.semibold)).frame(minHeight: 44).contentShape(Rectangle())
        }
        ForEach(plant.palette, id: \.rgb) { swatch in
          HStack(spacing: 12) {
            Capsule().fill(Color(uiColor: swatch.uiColor)).frame(width: 64, height: 15)
              .overlay(Capsule().strokeBorder(Tone.ink.opacity(0.16)))
            localized { words in words.text(swatch.name) }.font(.subheadline)
          }
        }
      }
    }.multilineTextAlignment(.leading)
  }
}

private struct LampTrack: View {
  @Binding var light: SheenSetting
  let axis: SheenSetting.Axis
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var grab: Double?
  @GestureState private var tracking = false
  @State private var side = 0
  @State private var tick = false

  private var horizontal: Bool { axis == .direction }
  private var range: ClosedRange<Double> { horizontal ? 0...1 : ThreadLight.elevations }
  private var span: Double { range.upperBound - range.lowerBound }
  private var target: Double { horizontal ? light.position : light.altitude }
  private func fraction(_ time: Date) -> Double {
    horizontal ? light.direction(at: time) : (light.elevation(at: time) - range.lowerBound) / span
  }

  private func move(_ event: DragGesture.Value, travel: Double) {
    let began = grab == nil
    // Catalyst gesture timestamps can be relative to boot. Use the same
    // clock as TimelineView so a new glide cannot arrive already finished.
    let now = Date.now
    if began {
      // Preserve the grab point on the knob. A press on the rail instead
      // starts a single glide that can follow the finger if it keeps moving.
      let offset = fraction(now) * travel + 15 - event.startLocation.x
      grab = abs(offset) <= 14 ? offset : 0
    }
    let unit = min(1, max(0, (event.location.x - 15 + (grab ?? 0)) / travel))
    light.slide(axis, to: range.lowerBound + span * unit, began: began, reduce: reduce, at: now)
    guard horizontal else { return }
    let next = unit < 0.48 ? -1 : unit > 0.52 ? 1 : 0
    if next != 0 {
      if side == -next { tick.toggle() }
      side = next
    }
  }

  var body: some View {
    GeometryReader { geo in
      let travel = max(1, geo.size.width - 30)
      ZStack(alignment: .leading) {
        Capsule().fill(Tone.ink.opacity(0.23)).frame(height: horizontal ? 1 : 4)
          .padding(.horizontal, 15)
        if horizontal {
          ForEach(0...16, id: \.self) { i in
            Capsule().fill(Tone.ink.opacity(i.isMultiple(of: 4) ? 0.6 : 0.25))
              .frame(width: 1.5, height: i.isMultiple(of: 4) ? 13 : 6)
              .offset(x: 14.25 + travel * CGFloat(i) / 16)
          }
        }
        TimelineView(.animation(paused: !light.moving)) { clock in
          let value = fraction(clock.date)
          if horizontal {
            Circle().fill(light.enabled ? Tone.gold : Tone.paper)
              .overlay(Circle().strokeBorder(Tone.ink.opacity(0.45)))
              .overlay {
                Image(systemName: "sun.max.fill").font(.system(size: 16))
                  .rotationEffect(.degrees(reduce ? 0 : value * 90))
              }
              .frame(width: 30, height: 30)
              .offset(x: travel * value)
          } else {
            ZStack(alignment: .leading) {
              Capsule().fill(Tone.ink.opacity(0.8)).frame(width: travel * value, height: 4).offset(x: 15)
              Circle().fill(Tone.paper).overlay(Circle().strokeBorder(Tone.ink.opacity(0.4)))
                .frame(width: 22, height: 22).offset(x: 4 + travel * value)
            }
          }
        }.frame(width: geo.size.width, alignment: .leading)
      }.frame(width: geo.size.width, height: geo.size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
          .updating($tracking) { _, flag, _ in flag = true }
          .onChanged { move($0, travel: travel) }
          .onEnded { _ in grab = nil; side = 0 })
        .onChange(of: tracking) { _, active in if !active { grab = nil; side = 0 } }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityValue(Text(verbatim: horizontal ? target.formatted(.percent.precision(.fractionLength(0))) : String(Int(target)) + "°"))
    .accessibilityAdjustableAction { change in
      let step = horizontal ? 0.05 : 1.0
      let value: Double
      switch change {
      case .increment: value = target + step
      case .decrement: value = target - step
      @unknown default: return
      }
      light.slide(axis, to: value, began: true, reduce: reduce, at: .now)
    }
    .sensoryFeedback(.selection, trigger: tick)
  }
}

private struct SheenControl: View {
  @Binding var light: SheenSetting
  let touring: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var title: String { studio.wording("丝线光泽", "Thread sheen", "Riflessi") }
  private var direction: String { studio.wording("光线方向", "Light direction", "Direzione della luce") }

  var body: some View {
    HStack(spacing: touring ? 7 : 14) {
      Button {
        withAnimation(.easeInOut(duration: reduce ? 0.13 : 0.25)) { light.toggle(reduce: reduce) }
      } label: {
        HStack(spacing: 6) {
          Image(systemName: light.enabled ? "sun.max.fill" : "sun.max")
            .contentTransition(.opacity)
          Text(title).translating(studio.letterPhase)
            .lineLimit(1).minimumScaleFactor(0.7)
        }.font(.subheadline.weight(.semibold))
          .padding(.horizontal, touring ? 7 : 0)
          .frame(width: touring ? 112 : 146, height: 36)
          .background(light.enabled ? Tone.gold : Tone.ink.opacity(0.065), in: Capsule())
          .frame(height: 44)
      }.accessibilityLabel(title)
        .accessibilityValue(light.enabled ? studio.wording("开", "On", "Attivi") : studio.wording("关", "Off", "Disattivi"))
        .accessibilityHint(studio.wording("改变光向，观察丝线反光和桌面投影。", "Move the light to see thread reflections and cast shadows.",
                                         "Sposta la luce per osservare riflessi e ombre sul piano."))
      LampTrack(light: $light, axis: .direction)
        .frame(height: 44)
        .accessibilityLabel(direction)
      if touring && !reduce {
        Button {
          light.playOrPause()
        } label: {
          Image(systemName: light.demonstrating ? "pause.fill" : "play.fill")
            .font(.subheadline.weight(.semibold)).contentTransition(.opacity)
            .frame(width: 36, height: 36)
            .background(light.demonstrating ? Tone.gold : Tone.ink.opacity(0.07), in: Circle())
            .frame(width: 44, height: 44)
        }.accessibilityLabel(light.demonstrating
          ? studio.wording("暂停掠光", "Pause the light", "Ferma la luce")
          : studio.wording("播放掠光演示", "Play the light sweep", "Avvia il gioco di luce"))
          .animation(.easeInOut(duration: 0.18), value: light.demonstrating)
          .transition(.opacity)
      }
    }
    .animation(reduce ? .easeOut(duration: 0.15) : .smooth(duration: 0.35), value: touring)
    .task(id: light.deadline) {
      guard let end = light.deadline else { return }
      do { try await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow))) } catch { return }
      if light.deadline == end { light.settle() }
    }
    .onDisappear { light.settle() }
    .onChange(of: reduce) { _, flag in if flag { light.settle() } }
  }
}

@MainActor private final class SheenLayer {
  let layer = CALayer()
  private let low = CALayer(), high = CALayer()
  private let table = CALayer(), receiver = CALayer(), fill = CALayer()
  private let shadows = ThreadLight.Table.levels.map { _ in CALayer() }
  private var direction = ThreadLight.Direction(0)
  private var request: BlockOperation?
  private var frames: [CGImage] = []
  private var blend = ThreadLight.Blend(0)
  private var reduce = false

  init() {
    table.mask = receiver
    table.addSublayer(fill)
    for shadow in shadows { table.addSublayer(shadow) }
    layer.addSublayer(table)
    layer.addSublayer(low)
    layer.addSublayer(high)
  }

  func fit(_ size: CGSize) {
    let width = max(size.width, size.height * 0.75)
    let height = width / 0.75
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.frame = CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                         width: width, height: height)
    low.frame = layer.bounds
    high.frame = layer.bounds
    table.frame = layer.bounds
    receiver.frame = table.bounds
    fill.frame = table.bounds
    project()
    CATransaction.commit()
  }

  private func project() {
    let scale = table.bounds.width / CGFloat(ThreadLight.Table.width)
    for (plane, level) in zip(shadows, ThreadLight.Table.levels) {
      let offset = direction.projection(height: level * scale)
      plane.frame = table.bounds.offsetBy(dx: offset.width, dy: offset.height)
      plane.opacity = direction.direct
    }
  }

  var cleared: Bool {
    frames.isEmpty && low.contents == nil && high.contents == nil && receiver.contents == nil &&
      fill.contents == nil && shadows.allSatisfy { $0.contents == nil }
  }
  var ready: Bool {
    low.contents != nil && high.contents != nil && receiver.contents != nil && fill.contents != nil &&
      shadows.allSatisfy { $0.contents != nil }
  }
  func projected(at position: Double, degrees: Double = ThreadLight.reference) -> Bool {
    let scale = table.bounds.width / CGFloat(ThreadLight.Table.width)
    return zip(shadows, ThreadLight.Table.levels).allSatisfy { plane, level in
      let offset = ThreadLight.Direction(position, degrees: degrees).projection(height: level * scale)
      return abs(plane.frame.minX - offset.width) < 0.01 && abs(plane.frame.minY - offset.height) < 0.01
    }
  }

  func clear() {
    guard request != nil || !frames.isEmpty else { return }
    request?.cancel()
    request = nil
    layer.removeAllAnimations()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    low.contents = nil
    high.contents = nil
    receiver.contents = nil
    fill.contents = nil
    for plane in shadows { plane.contents = nil }
    CATransaction.commit()
    frames.removeAll()
  }

  func show(_ photo: CGImage, sku: String, position: Double, degrees: Double, reduce: Bool) {
    self.reduce = reduce
    let next = ThreadLight.Blend(position)
    let previous = blend
    blend = next
    let oldElevation = direction.degrees
    direction = ThreadLight.Direction(position, degrees: degrees)
    if !frames.isEmpty {
      if previous != next || oldElevation != direction.degrees { display(changePair: previous.first != next.first) }
      return
    }
    guard request == nil,
          let mask = UIImage(named: "mask-\(sku)-leaf", in: Resources.bundle, compatibleWith: nil)?.cgImage,
          let original = UIImage(named: "shadow-\(sku)-leaf", in: Resources.bundle, compatibleWith: nil)?.cgImage
    else { return }
    let job = BlockOperation()
    request = job
    job.addExecutionBlock { [weak self, weak job] in
      guard let job, !job.isCancelled else { return }
      let result = autoreleasepool {
        ThreadLight.render(photo: photo, background: mask) { job.isCancelled }
      }
      let surface = ThreadLight.Table.make(background: mask, original: original) { job.isCancelled }
      DispatchQueue.main.async { [weak self, weak job] in
        guard let self, let job, self.request === job, !job.isCancelled else { return }
        self.request = nil
        guard let result, let surface else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.receiver.contents = surface.receiver
        self.fill.contents = surface.fill
        for (plane, image) in zip(self.shadows, surface.shadows) { plane.contents = image }
        self.frames = result
        self.display(changePair: true)
        CATransaction.commit()
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = self.reduce ? 0.12 : 0.3
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        self.layer.add(fade, forKey: "light")
      }
    }
    Resources.decoding.addOperation(job)
  }

  // Interpolate thread reflection, but project the shadow continuously at
  // the actual light angle. Keep every plate on the same display update.
  private func display(changePair: Bool) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if changePair {
      low.contents = frames[blend.first]
      high.contents = frames[blend.first + 1]
    }
    low.opacity = (1 - blend.fraction) * direction.sheen
    high.opacity = blend.fraction * direction.sheen
    project()
    CATransaction.commit()
  }
}

// Retain the previous framing in the reader, even if rotating the phone
// moves the canvas into or out of a scrolling layout during a tour.
private final class StitchReturn {
  var pose: (zoom: CGFloat, x: CGFloat, y: CGFloat)?
}

// Use the reader's existing heading, keeping both zoom and the viewport
// stable even on the shortest landscape layout.
private struct LampElevation: View {
  @Binding var light: SheenSetting
  let compact: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var label: String { studio.wording("光源仰角", "Light elevation", "Altezza della luce") }
  var body: some View {
    TimelineView(.animation(paused: !light.moving)) { tick in
      let value = light.elevation(at: tick.date)
      HStack(spacing: compact ? 3 : 7) {
        if compact {
          Image(systemName: "sun.horizon").accessibilityHidden(true)
        } else {
          Text(studio.wording("模拟光照", "Simulated light", "Luce simulata"))
            .translating(studio.letterPhase)
            .lineLimit(1).minimumScaleFactor(0.7).frame(width: 94, alignment: .leading)
        }
        LampTrack(light: $light, axis: .height)
          .accessibilityLabel(label)
          .accessibilityHint(studio.wording("仰角越低，影子越长。", "Lower the light to lengthen the shadow.",
                                            "Abbassa la luce per allungare l’ombra."))
        Text(verbatim: String(Int(value.rounded())) + "°")
          .monospacedDigit().frame(width: 32, alignment: .trailing).accessibilityHidden(true)
        Button { light.resetHeight(reduce: reduce) } label: {
          Image(systemName: "arrow.counterclockwise").frame(width: 36, height: 32).contentShape(Rectangle())
        }.disabled(light.altitude == ThreadLight.reference)
          .accessibilityLabel(studio.wording("恢复到 38°", "Reset to 38°", "Ripristina 38°"))
      }
      .font(.caption.weight(.medium))
    }
  }
}

private struct StitchCanvas: View {
  typealias Focus = EmbroideryReader.Focus
  let plant: Plant
  let study: StitchStudy
  let botanicalPhoto: BotanicalPhoto
  let studyImage: String?
  let focus: Focus
  let heading: CGFloat
  let site: StitchSite?
  let tourReturn: StitchReturn
  @Binding var light: SheenSetting
  let select: (Focus) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Binding var inspecting: Bool
  private var embroidery: String { studio.wording("刺绣", "Embroidery", "Ricamo") }
  private var nature: String {
    studyImage == nil ? studio.wording("植物实拍", "Plant photo", "Foto della pianta")
      : studio.wording("拟真叶片", "Simulated leaf", "Foglia simulata")
  }
  var body: some View {
    GeometryReader { geo in
      // Keep exactly one viewport for every mode, even during an interrupted zoom.
      let h = max(1, geo.size.height - heading)
      let w = geo.size.width
      let size = CGSize(width: w, height: h)
      VStack(spacing: 0) {
        ZStack {
          HStack(spacing: 8) {
            Text(embroidery).translating(studio.letterPhase)
              .frame(maxWidth: .infinity, alignment: .leading)
            Text(nature).translating(studio.letterPhase)
              .frame(maxWidth: .infinity, alignment: .trailing)
          }.opacity(focus == .nature ? 1 : 0).accessibilityHidden(true)
          HStack(spacing: 5) {
            if site != nil && (!light.enabled || w >= 390) {
              Text(plant.sku).tracking(1.3).font(.caption.weight(.semibold))
                .transition(.opacity)
              Spacer(minLength: 0)
            }
            if focus != .nature && light.enabled {
              LampElevation(light: $light, compact: w < 296)
                .transition(.opacity)
            }
          }.animation(.easeInOut(duration: reduce ? 0.14 : 0.25), value: site != nil)
        }.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65)
          .padding(.horizontal, 8).frame(height: heading)
          .animation(.easeInOut(duration: reduce ? 0.14 : 0.24), value: focus == .nature)
        ZStack {
          TimelineView(.animation(paused: !light.moving)) { clock in
            StitchViewport(path: plant.foliage, study: study, focus: focus, site: site, tourReturn: tourReturn, reduce: reduce,
                           sku: plant.sku, position: light.enabled ? light.direction(at: clock.date) : nil,
                           elevation: light.elevation(at: clock.date),
                           right: focus == .nature ? studyImage ?? botanicalPhoto.path : nil,
                           title: plant.copy(studio.lang).name, leftLabel: embroidery, rightLabel: nature,
                           zoomLabel: studio.wording("放大或还原", "Zoom or reset", "Ingrandisci o ripristina"),
                           inspect: { inspecting = $0 }, reset: { select(.whole) })
          }
          let visible = focus == .whole && !inspecting && site == nil
          Group {
            dot(.motif, at: study.motif, in: size)
            dot(.edge, at: study.edge, in: size)
          }.opacity(visible ? 1 : 0)
            .accessibilityHidden(!visible).allowsHitTesting(visible)
            .animation(.easeInOut(duration: 0.14).delay(visible && !reduce ? 0.35 : 0), value: visible)
        }.frame(width: w, height: h)
          .onAppear { if site == nil { inspecting = false } }
          .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
          .onChange(of: focus) { _, _ in inspecting = false }
      }.frame(width: w).frame(maxWidth: .infinity)
    }
  }

  private func dot(_ mode: Focus, at point: CGPoint, in size: CGSize) -> some View {
    Button { select(mode) } label: {
      Circle().fill(Tone.gold).frame(width: 14, height: 14)
        .overlay(Circle().strokeBorder(Tone.ink, lineWidth: 1.5))
        .background(Circle().fill(Tone.paper.opacity(0.6)).padding(-5))
        .shadow(color: .black.opacity(0.23), radius: 4, y: 1)
        .frame(width: 44, height: 44)
    }.accessibilityLabel(mode == .motif ? studio.text(plant.motif) :
                           studio.wording("叶缘", "Leaf edge", "Bordo della foglia"))
      .position(StitchStudy.project(point, in: size))
      .transition(.opacity)
  }

}

private struct StitchViewport: UIViewRepresentable {
  let path: String
  let study: StitchStudy
  let focus: EmbroideryReader.Focus
  let site: StitchSite?
  let tourReturn: StitchReturn
  let reduce: Bool
  let sku: String
  let position: Double?
  let elevation: Double
  let right: String?
  let title, leftLabel, rightLabel, zoomLabel: String
  let inspect: (Bool) -> Void
  let reset: () -> Void
  @Environment(\.displayScale) private var scale

  func makeUIView(context: Context) -> StitchSurface { StitchSurface() }
  func updateUIView(_ view: StitchSurface, context: Context) {
    view.inspect = inspect
    view.reset = reset
    view.accessibilityLabel = right == nil ? title : leftLabel + " / " + rightLabel
    view.accessibilityCustomActions = [
      UIAccessibilityCustomAction(name: zoomLabel) { [weak view] _ in
        view?.toggleZoom(at: nil)
        return true
      }
    ]
    view.configure(path, right: right, study: study, focus: focus, site: site, tourReturn: tourReturn, scale: scale, reduce: reduce)
    view.setLight(position, elevation: elevation, sku: sku)
  }
  static func dismantleUIView(_ view: StitchSurface, coordinator: ()) { view.stop() }
}

// Keep the previous preview visible until its replacement is decoded. The
// operation owns no view and cannot publish into a later selection.
private final class StitchPlate: UIImageView {
  let tiles = DetailTiles()
  private(set) var path = ""
  private var request: BlockOperation?

  init() {
    super.init(frame: .zero)
    contentMode = .scaleAspectFill
    clipsToBounds = true
    addSubview(tiles)
  }
  required init?(coder: NSCoder) { fatalError() }

  func cancelLoad() {
    request?.cancel()
    request = nil
  }

  func clear() {
    cancelLoad()
    path = ""
    tiles.clear()
    layer.removeAllAnimations()
    image = nil
  }

  func load(_ source: String, ready: @escaping @MainActor () -> Void) {
    request?.cancel()
    if image == nil {
      image = Resources.cached(source, 1440) ?? Resources.cached(source, 880)
    }
    let job = BlockOperation()
    request = job
    job.queuePriority = .veryHigh
    job.addExecutionBlock { [weak self, weak job] in
      guard job?.isCancelled == false else { return }
      let preview = autoreleasepool { Resources.image(source, 1920, retainPreview: false) }
      DispatchQueue.main.async { [weak self, weak job] in
        guard let self, let job, self.request === job, !job.isCancelled else { return }
        self.request = nil
        self.tiles.clear()
        self.path = source
        self.image = preview
        ready()
      }
    }
    Resources.decoding.addOperation(job)
  }
}

private final class StitchSurface: UIView, UIGestureRecognizerDelegate {
  typealias Focus = EmbroideryReader.Focus
  private let photo = StitchPlate()
  private let sheen = SheenLayer()
  private var light: Double?
  private var elevation = ThreadLight.reference
  private var sku = ""
  private let right = StitchPlate()
  private let comparison = UIView()
  private let clip = UIView()
  private var motionID = 0
  private var returningToWhole = false
  private let divider = UIView()
  private let handle = UIImageView(image: UIImage(systemName: "chevron.left.chevron.right",
    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)))
  private var path = ""
  private var selection: String?
  private var focus: Focus = .whole
  private var point = CGPoint.zero
  private var site: StitchSite?
  private var scale: CGFloat = 1
  private var split: CGFloat = 0.5
  private var reduce = false
  private var enlarged: Bool { focus == .motif || focus == .edge }
  private lazy var double = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
  private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(drag))
  private lazy var pinch = UIPinchGestureRecognizer(target: self, action: #selector(magnify))
  private var origin = CGAffineTransform.identity
  private var anchor = CGPoint.zero
  private var wiping = false
  private var lastSide: Int = 0
  private lazy var feedback = UISelectionFeedbackGenerator()
  var inspect: ((Bool) -> Void)?
  var reset: (() -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = true
    isAccessibilityElement = true
    addSubview(photo)
    photo.layer.addSublayer(sheen.layer)
    clip.clipsToBounds = true
    clip.addSubview(right)
    comparison.isUserInteractionEnabled = false
    comparison.alpha = 0
    addSubview(comparison)
    comparison.addSubview(clip)
    divider.backgroundColor = UIColor(Tone.paper)
    handle.contentMode = .center
    handle.tintColor = UIColor(Tone.ink)
    handle.backgroundColor = UIColor(Tone.paper).withAlphaComponent(0.96)
    handle.layer.cornerRadius = 21
    for v in [divider, handle] {
      v.layer.shadowOpacity = 0.24
      v.layer.shadowRadius = 3
      v.layer.shadowOffset = .zero
      comparison.addSubview(v)
    }
    pan.delegate = self
    pinch.delegate = self
    pan.maximumNumberOfTouches = 1
    #if targetEnvironment(macCatalyst)
      pan.allowedScrollTypesMask = [.continuous, .discrete]
    #endif
    addGestureRecognizer(pan)
    addGestureRecognizer(pinch)
    let tap = UITapGestureRecognizer(target: self, action: #selector(tap(_:)))
    double.numberOfTapsRequired = 2
    tap.require(toFail: double)
    addGestureRecognizer(tap)
    addGestureRecognizer(double)
  }
  required init?(coder: NSCoder) { fatalError() }

  func stop() {
    sheen.clear()
    light = nil
    photo.clear()
    right.clear()
    reset = nil
    inspect = nil
    motionID += 1
    comparison.layer.removeAllAnimations()
  }

  func configure(_ source: String, right nextImage: String?, study: StitchStudy,
                 focus next: Focus, site nextSite: StitchSite?, tourReturn: StitchReturn, scale: CGFloat, reduce: Bool) {
    self.reduce = reduce
    let changed = path != source
    let densityChanged = self.scale != scale
    self.scale = scale
    if changed {
      path = source
      split = 0.5
      photo.clear()
      sheen.clear()
      photo.load(source) { [weak self] in
        self?.updateTiles()
        self?.updateLight()
      }
    }
    if changed || selection != nextImage {
      selection = nextImage
      right.cancelLoad()
      if changed {
        comparison.layer.removeAllAnimations()
        comparison.alpha = 0
        right.clear()
      }
      if let nextImage {
        if right.path == nextImage {
          revealIfReady()
        } else {
          let swapping = focus == .nature && !right.path.isEmpty
          right.load(nextImage) { [weak self] in
            guard let self, self.selection == nextImage else { return }
            self.updateTiles()
            if swapping && self.comparison.alpha == 1 {
              let fade = CATransition()
              fade.type = .fade
              fade.duration = self.reduce ? 0.14 : 0.24
              self.clip.layer.add(fade, forKey: "reference")
            }
            self.revealIfReady()
          }
        }
      } else {
        setComparisonVisible(false)
      }
    }
    guard changed || focus != next || site != nextSite else {
      if densityChanged { updateTiles() }
      return
    }
    pan.isEnabled = false
    pinch.isEnabled = false
    double.isEnabled = false
    if !changed, site == nil, nextSite != nil, !bounds.isEmpty {
      let t = photo.transform
      tourReturn.pose = (t.a, t.tx / bounds.width, t.ty / bounds.height)
    }
    site = nextSite
    focus = next
    pan.isEnabled = true
    pinch.isEnabled = true
    double.isEnabled = true
    accessibilityTraits = next == .nature ? [.image, .adjustable] : .image
    point = next == .edge ? study.edge : study.motif
    positionDivider()
    if site == nil, !bounds.isEmpty, let pose = tourReturn.pose {
      tourReturn.pose = nil
      move(to: CGSize(width: pose.x * bounds.width, height: pose.y * bounds.height),
           zoom: pose.zoom, animated: true)
    } else {
      moveToFocus(animated: !changed)
    }
  }

  // Fade the right plate and its divider as a single unit. Decoding can
  // finish before or after a zoom-out. Neither callback may reset the camera.
  private func revealIfReady() {
    guard !returningToWhole, focus == .nature, let selection, right.path == selection else { return }
    setComparisonVisible(true)
  }

  private func setComparisonVisible(_ visible: Bool) {
    let target: CGFloat = visible ? 1 : 0
    let layer = comparison.layer
    guard comparison.alpha != target else {
      if !visible && layer.animation(forKey: "wipe") == nil { right.clear() }
      return
    }
    let from = layer.presentation()?.opacity ?? layer.opacity
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if !visible {
      CATransaction.setCompletionBlock { [weak self] in
        guard let self, self.selection == nil else { return }
        self.right.clear()
      }
    }
    layer.removeAnimation(forKey: "wipe")
    comparison.alpha = target
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = from
    fade.toValue = Float(target)
    fade.duration = reduce ? 0.14 : visible ? 0.28 : 0.20
    fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    layer.add(fade, forKey: "wipe")
    CATransaction.commit()
  }

  func setLight(_ setting: Double?, elevation: Double, sku: String) {
    self.elevation = elevation
    light = setting
    self.sku = sku
    updateLight()
  }

  private func updateLight() {
    guard focus != .nature, let light,
          photo.path == path, let image = photo.image?.cgImage else {
      sheen.clear()
      return
    }
    sheen.show(image, sku: sku, position: light, degrees: elevation, reduce: reduce)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard photo.bounds.size != bounds.size, !bounds.isEmpty else { return }
    let old = photo.bounds.size
    comparison.frame = bounds
    let t = photo.transform
    for plate in [photo, right] {
      plate.bounds = bounds
      plate.center = CGPoint(x: bounds.midX, y: bounds.midY)
      plate.tiles.frame = bounds
    }
    sheen.fit(bounds.size)
    positionDivider()
    if old.width > 0, old.height > 0 {
      move(to: CGSize(width: t.tx * bounds.width / old.width, height: t.ty * bounds.height / old.height),
           zoom: t.a, animated: false)
    } else {
      moveToFocus(animated: false)
    }
  }

  // The clip's local and screen coordinates coincide. Moving the divider
  // never changes a plate's frame, tile window or source sampling grid.
  private func positionDivider() {
    let x = min(bounds.width, (bounds.width * split * scale).rounded() / scale)
    let region = CGRect(x: x, y: 0, width: max(0, bounds.width - x), height: bounds.height)
    clip.bounds = region
    clip.center = CGPoint(x: region.midX, y: region.midY)
    divider.frame = CGRect(x: x - 1, y: 0, width: 2, height: bounds.height)
    handle.bounds.size = CGSize(width: 42, height: 42)
    handle.center = CGPoint(x: max(23, min(bounds.width - 23, x)), y: bounds.midY)
  }

  override var accessibilityValue: String? {
    get { focus == .nature ? Double(split).formatted(.percent.precision(.fractionLength(0))) : nil }
    set { super.accessibilityValue = newValue }
  }

  private func wipe(_ value: CGFloat) {
    split = min(1, max(0, value))
    positionDivider()
  }
  override func accessibilityIncrement() { wipe(split + 0.1) }
  override func accessibilityDecrement() { wipe(split - 0.1) }

  fileprivate func moveToFocus(animated: Bool) {
    guard !bounds.isEmpty else { return }
    if let site {
      move(to: site.offset(in: bounds.size), zoom: StitchSite.zoom, animated: animated)
      return
    }
    let shift = enlarged ? StitchStudy.offset(center: point, in: bounds.size) : .zero
    move(to: shift, zoom: enlarged ? StitchStudy.zoom : 1, animated: animated)
  }

  private func updateTiles() {
    let t = photo.transform
    for plate in [photo, right] where !plate.path.isEmpty {
      guard t.a > 1, !bounds.isEmpty else { plate.tiles.clear(); continue }
      plate.tiles.show(plate.path, size: bounds.size, zoom: t.a,
                       shift: CGSize(width: t.tx, height: t.ty), scale: scale,
                       limit: focus == .nature ? 12 : 24)
    }
  }

  // One absolute transform and animation time for both plates, including
  // interruptions. A new gesture starts at the displayed presentation pose.
  private func move(to shift: CGSize, zoom: CGFloat, animated: Bool) {
    let target = CGAffineTransform(a: zoom, b: 0, c: 0, d: zoom, tx: shift.width, ty: shift.height)
    let start = photo.layer.presentation()?.transform ?? photo.layer.transform
    let end = CATransform3DMakeAffineTransform(target)
    let animate = animated && window != nil && !CATransform3DEqualToTransform(start, end)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    motionID &+= 1
    let token = motionID
    returningToWhole = animate && zoom == 1
    if returningToWhole {
      CATransaction.setCompletionBlock { [weak self] in
        guard let self, self.motionID == token else { return }
        self.returningToWhole = false
        self.updateTiles()
        self.revealIfReady()
      }
    }
    for plate in [photo, right] {
      plate.layer.removeAnimation(forKey: "study")
      plate.transform = target
      if animate {
        let animation: CAAnimation
        if reduce {
          let fade = CATransition()
          fade.type = .fade
          fade.duration = 0.15
          animation = fade
        } else {
          let motion = CABasicAnimation(keyPath: "transform")
          motion.fromValue = NSValue(caTransform3D: start)
          motion.toValue = NSValue(caTransform3D: end)
          motion.duration = 0.46
          animation = motion
        }
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        plate.layer.add(animation, forKey: "study")
      }
    }
    CATransaction.commit()
    if !returningToWhole {
      updateTiles()
      revealIfReady()
    }
  }

  private func capture() {
    origin = photo.layer.animation(forKey: "study") == nil ? photo.transform
      : photo.layer.presentation()?.affineTransform() ?? photo.transform
  }

  private func zoom(from start: CGPoint, to end: CGPoint, factor: CGFloat, animated: Bool) {
    let shift = StitchStudy.anchored(in: bounds.size, from: start, to: end,
      shift: CGSize(width: origin.tx, height: origin.ty), scale: origin.a, target: factor)
    move(to: shift, zoom: factor, animated: animated)
  }

  private var nativeZoom: CGFloat {
    max(2, 9000 / max(1, max(bounds.width, bounds.height * 0.75) * scale))
  }

  // At normal size a vertical swipe belongs to the page. A second finger
  // can take over a drag, including a drag that began on the divider.
  override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
    if gesture === pan {
      if photo.transform.a > 1.001 { return true }
      guard focus == .nature else { return false }
      let v = pan.velocity(in: self)
      return abs(v.x) >= abs(v.y)
    }
    return super.gestureRecognizerShouldBegin(gesture)
  }

  func gestureRecognizer(_ gesture: UIGestureRecognizer,
                         shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
    (gesture === pinch && other === pan) || (gesture === pan && other === pinch)
  }

  func toggleZoom(at location: CGPoint?) {
    capture()
    if site == nil, focus == .whole { inspect?(photo.transform.a <= 1.001) }
    let center = CGPoint(x: bounds.midX, y: bounds.midY)
    if photo.transform.a > 1.001 {
      move(to: .zero, zoom: 1, animated: true)
    } else {
      zoom(from: location ?? center, to: center, factor: nativeZoom, animated: true)
    }
  }
  @objc private func doubleTap(_ g: UITapGestureRecognizer) { toggleZoom(at: g.location(in: self)) }
  @objc private func tap(_ g: UITapGestureRecognizer) {
    if site != nil { moveToFocus(animated: true) }
    else if enlarged { reset?() }
    else if focus == .nature && photo.transform.a == 1 {
      wipe(StitchStudy.split(g.location(in: self).x, width: bounds.width))
    }
  }
  private func beginPinch(at point: CGPoint) {
    capture()
    anchor = point
    pan.isEnabled = false
    wiping = false
  }

  private func changePinch(to point: CGPoint, scale: CGFloat) {
    let factor = min(2 * nativeZoom, max(1, origin.a * scale))
    if site == nil, focus == .whole, (factor > 1.001) != (photo.transform.a > 1.001) {
      inspect?(factor > 1.001)
    }
    zoom(from: anchor, to: point, factor: factor, animated: false)
  }

  @objc private func magnify(_ g: UIPinchGestureRecognizer) {
    switch g.state {
    case .began, .changed:
      guard g.numberOfTouches >= 2 else { return }
      let point = g.location(in: self)
      if g.state == .began { beginPinch(at: point) }
      changePinch(to: point, scale: g.scale)
    default:
      pan.isEnabled = true
    }
  }
  @objc private func drag(_ g: UIPanGestureRecognizer) {
    guard g.isEnabled, ![.cancelled, .failed].contains(g.state) else { return }
    let delta = g.translation(in: self)
    let location = g.location(in: self)
    if g.state == .began {
      capture()
      let x = location.x - delta.x
      wiping = focus == .nature && (origin.a <= 1.001 || abs(x - divider.center.x) <= 23 ||
        handle.frame.insetBy(dx: -4, dy: -4).contains(CGPoint(x: x, y: location.y - delta.y)))
    }
    if wiping {
      if g.state == .began {
        lastSide = 0
        #if !targetEnvironment(macCatalyst)
          feedback.prepare()
        #endif
      }
      wipe(StitchStudy.split(location.x, width: bounds.width))
      // Give a single quiet midpoint tick. A small dead band prevents
      // repeated feedback when the finger rests on the divider.
      #if !targetEnvironment(macCatalyst)
        let side = location.x < bounds.midX - 2 ? -1 : location.x > bounds.midX + 2 ? 1 : 0
        if side != 0 {
          if lastSide == -side { feedback.selectionChanged() }
          lastSide = side
        }
      #endif
    } else {
      let shift = CGSize(width: origin.tx + delta.x, height: origin.ty + delta.y)
      move(to: StitchStudy.clamped(shift, in: bounds.size, scale: origin.a), zoom: origin.a, animated: false)
    }
  }
}

// Console-only device regression, run from Studio.measureReturns. No screenshots,
// preference writes or changes to the library during a normal visit.
extension EmbroideryReader {
  @MainActor private func replayTour(_ view: StitchSurface, _ frame: CGRect) async throws {
    func wait(_ ms: Int) async throws { try await Task.sleep(for: .milliseconds(ms)) }
    guard let tour = StitchTour.tours[plant.sku] else { return }
    if plant.sku == "ANA09" {
      choose(.edge)
      light.aim(0.82)
    } else if plant.sku == "ANA17" {
      choose(.motif)
    }
    try await wait(600)
    guard view.checkPinch(focus, frame: frame) else { return }
    let prior = light
    let original = view.testZoom()
    toggleTour()
    try await wait(610)
    guard stop == (focus == .edge ? .border : .direction) else { return }
    for next in [StitchStop.colour, .direction, .border] {
      stop = next
      try await wait(next == .border ? 600 : 90)
    }
    guard view.onSite(tour[.border], frame), view.checkPinch(focus, frame: frame) else { return }
    print("TourReplay", plant.sku, "rapid border and pinch"); fflush(stdout)
    if plant.sku == "CAB01" {
      for lang in ["zh", "en", "it"] {
        studio.translate(to: lang, reduce: reduce)
        try await wait(910)
        guard studio.lang == lang, view.onSite(tour[.border], frame) else { return }
      }
      studio.translate(to: "en", reduce: reduce)
      try await wait(50)
      studio.translate(to: "zh", reduce: reduce)
      try await wait(920)
      guard studio.lang == "zh", view.onSite(tour[.border], frame) else { return }
      print("TourReplay zh en it rapid-zh"); fflush(stdout)
    }
    stop = .colour
    if !reduce {
      tourLight.playOrPause()
      try await wait(1020)
      guard view.illuminated, tourLight.demonstrating else { return }
      tourLight.playOrPause()
      try await wait(120)
      guard !tourLight.demonstrating, view.atSetting(tourLight.position) else { return }
      tourLight.playOrPause()
      if plant.sku == "CAB01" {
        try await wait(3860)
        guard tourLight.sweep == nil, view.atSetting(tourLight.position) else { return }
      }
    }
    tourLight.aim(0.08)
    try await wait(640)
    guard view.onSite(tour[.colour], frame), view.illuminated, view.atSetting(0.08) else { return }
    _ = view.testZoom()
    view.moveToFocus(animated: true)
    try await wait(560)
    guard view.onSite(tour[.colour], frame) else { return }
    print("TourReplay", plant.sku, reduce ? "manual" : "sweep pause drag", "and recenter"); fflush(stdout)
    stop = .direction
    try await wait(130)
    toggleTour()
    try await wait(640)
    guard !running, light == prior, view.restored(original),
          prior.enabled ? view.atSetting(prior.position) : view.unlit else { return }
    choose(.nature)
    try await wait(1000)
    guard view.unlit, view.aligned(plant.comparisonImage), view.checkPinch(.nature, frame: frame) else { return }
    print("TourReplay", plant.sku, "pose light comparison restored"); fflush(stdout)
    dismiss()
  }

  @MainActor private func replayLight() async {
    func surface(_ node: UIView) -> StitchSurface? {
      if let view = node as? StitchSurface { return view }
      for child in node.subviews { if let view = surface(child) { return view } }
      return nil
    }
    do {
      try await Task.sleep(for: .milliseconds(650))
      guard let window = studio.bridge.flow?.window, let view = surface(window),
            !light.enabled, view.unlit else { return }
      let frame = view.convert(view.bounds, to: window)
      if studio.replayingTour {
        try await replayTour(view, frame)
        return
      }
      if studio.replayingAtlas {
        guard view.checkPinch(focus, frame: frame) else { return }
        print("AtlasReplay inspect", plant.sku, focus, "pinch"); fflush(stdout)
        dismiss()
        return
      }
      guard view.checkPinch(.whole, frame: frame) else { return }
      light.toggle(reduce: reduce)
      for _ in 0..<80 {
        try await Task.sleep(for: .milliseconds(40))
        if view.illuminated { break }
      }
      guard view.illuminated else { return }
      if !reduce && plant.sku == "CAB01" {
        try await Task.sleep(for: .milliseconds(1720))
        guard light.sweep == nil, view.atSetting(light.position) else { return }
        print("ThreadLight", plant.sku, "sweep settled")
      }
      choose(.motif)
      for step in 0...24 {
        light.aim(Double(step) / 24)
        try await Task.sleep(for: .milliseconds(33))
      }
      guard light.sweep == nil, view.illuminated, view.atRight, view.checkPinch(.motif, frame: frame) else { return }
      // Exercise the same tap path on the live surface. Check intermediate
      // reflection weights and all projected planes, not just the end state.
      light.slide(.direction, to: 0, began: true, reduce: reduce, at: .now)
      var samples = Set<Double>()
      for _ in 0..<32 {
        try await Task.sleep(for: .milliseconds(18))
        guard let point = view.checkedDirection else { return }
        if point > 0 && point < 1 { samples.insert(point) }
        if !light.moving && point == 0 { break }
      }
      guard (reduce || samples.count >= 3), view.atSetting(0) else { return }
      light.slide(.direction, to: 1, began: true, reduce: reduce, at: .now)
      light.slide(.height, to: 68, began: true, reduce: reduce, at: .now)
      try await Task.sleep(for: .milliseconds(120))
      light.slide(.direction, to: 0.12, began: true, reduce: reduce, at: .now)
      light.slide(.height, to: 27, began: true, reduce: reduce, at: .now)
      try await Task.sleep(for: .milliseconds(530))
      guard !light.moving, view.atSetting(0.12, degrees: 27) else { return }
      print("GlideReplay", plant.sku, samples.count, "intermediate light positions, retargeted both axes")
      fflush(stdout)
      light.aim(1)
      for degrees in [24.0, 68.0, 49.0] {
        light.raise(to: degrees)
        try await Task.sleep(for: .milliseconds(150))
        guard view.atSetting(1, degrees: degrees), view.illuminated else { return }
      }
      light.resetHeight(reduce: reduce)
      try await Task.sleep(for: .milliseconds(105))
      light.raise(to: 27)
      try await Task.sleep(for: .milliseconds(430))
      guard view.atSetting(1, degrees: 27) else { return }
      print("ThreadLight", plant.sku, "motif", view.bounds.size, "right")
      choose(.edge)
      try await Task.sleep(for: .milliseconds(100))
      choose(.nature)
      try await Task.sleep(for: .milliseconds(920))
      guard view.unlit, view.aligned(plant.comparisonImage),
            view.checkPinch(.nature, frame: frame) else { return }
      print("ThreadLight", plant.sku, "comparison clean")
      choose(.edge)
      try await Task.sleep(for: .milliseconds(900))
      guard view.illuminated, view.atSetting(1, degrees: 27), view.checkPinch(.edge, frame: frame) else { return }
      light.resetHeight(reduce: reduce)
      try await Task.sleep(for: .milliseconds(560))
      guard view.atSetting(1), !light.moving else { return }
      print("ElevationReplay", plant.sku, "low high interrupt compare reset"); fflush(stdout)
      for next in [Focus.whole, .motif, .edge, .nature] {
        choose(next)
        try await Task.sleep(for: .milliseconds(85))
      }
      choose(.whole)
      light.enabled = false
      try await Task.sleep(for: .milliseconds(550))
      guard view.unlit, view.checkPinch(.whole, frame: frame) else { return }
      print("StudyFrame", plant.sku, frame, "zoom 4/4")
      print("ThreadLight", plant.sku, "restored")
      fflush(stdout)
      dismiss()
    } catch { return }
  }
}

extension StitchSurface {
  fileprivate func testZoom() -> CGAffineTransform {
    let p = CGPoint(x: bounds.midX, y: bounds.midY)
    beginPinch(at: p)
    changePinch(to: CGPoint(x: p.x + 7, y: p.y - 6), scale: 1.24)
    pan.isEnabled = true
    return photo.transform
  }
  fileprivate func restored(_ pose: CGAffineTransform) -> Bool {
    let current = photo.transform
    return site == nil && current.a == pose.a && hypot(current.tx - pose.tx, current.ty - pose.ty) < 0.01
  }
  fileprivate func onSite(_ target: StitchSite, _ frame: CGRect) -> Bool {
    let shift = target.offset(in: bounds.size)
    let t = photo.transform
    return site == target && convert(bounds, to: window) == frame && t.a == StitchSite.zoom
      && hypot(t.tx - shift.width, t.ty - shift.height) < 0.01
  }
  // Exercise the same handlers as a pinch. Keep the two plates on the
  // same source pixel while the gesture centre moves. No touch synthesis.
  fileprivate func checkPinch(_ mode: Focus, frame: CGRect) -> Bool {
    let pose = photo.transform
    guard focus == mode, let window, convert(bounds, to: window) == frame,
          pinch.isEnabled, pan.isEnabled, pose.a == (site != nil ? StitchSite.zoom : enlarged ? StitchStudy.zoom : 1),
          site != nil || enlarged || pose == .identity, comparison.alpha == (mode == .nature ? 1 : 0)
    else { return false }
    let from = CGPoint(x: bounds.midX, y: bounds.midY)
    let to = CGPoint(x: from.x + 5, y: from.y - 7)
    let pixel = photo.convert(from, from: self)
    beginPinch(at: from)
    defer {
      pan.isEnabled = true
      move(to: CGSize(width: pose.tx, height: pose.ty), zoom: pose.a, animated: false)
    }
    changePinch(to: to, scale: 1.65)
    let result = photo.convert(pixel, to: self)
    guard hypot(result.x - to.x, result.y - to.y) < 0.1,
          photo.transform == right.transform, photo.transform.a > pose.a else { return false }
    changePinch(to: from, scale: 0.1)
    return photo.transform == .identity && right.transform == .identity
  }

  fileprivate var unlit: Bool { sheen.cleared }
  fileprivate var illuminated: Bool {
    sheen.ready
      && sheen.layer.superlayer === photo.layer && sheen.layer.frame.contains(photo.bounds.insetBy(dx: 1, dy: 1))
  }
  fileprivate func atSetting(_ value: Double, degrees: Double = ThreadLight.reference) -> Bool {
    light == value && elevation == degrees && sheen.projected(at: value, degrees: degrees) &&
      sheen.layer.sublayers?.last?.opacity == ThreadLight.Blend(value).fraction * ThreadLight.Direction(value, degrees: degrees).sheen
  }
  fileprivate var checkedDirection: Double? {
    guard let light, atSetting(light, degrees: elevation) else { return nil }
    return light
  }
  fileprivate var atRight: Bool { atSetting(1, degrees: elevation) }
  fileprivate func aligned(_ name: String) -> Bool {
    right.path == name && photo.transform == right.transform && photo.bounds == right.bounds
  }
}

// The opening shares the reader's masks and projector. Keep a single
// preview in memory for the work selected by the exhibition order.
private final class PreludePlate: UIImageView {
  private let sheen = SheenLayer()
  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = true
    contentMode = .scaleAspectFill
    layer.addSublayer(sheen.layer)
  }
  required init?(coder: NSCoder) { nil }
  override func layoutSubviews() {
    super.layoutSubviews()
    sheen.fit(bounds.size)
  }
  func display(_ photo: UIImage, sku: String, time: Double, reduce: Bool) {
    if image !== photo { image = photo }
    guard let cg = photo.cgImage else { return }
    let lamp = LightPrelude.lamp(at: time)
    sheen.show(cg, sku: sku, position: lamp.position, degrees: lamp.degrees, reduce: reduce)
  }
  func releasePlate() {
    sheen.clear()
    image = nil
  }
  var lit: Bool { sheen.ready }
}

private struct PreludePhoto: UIViewRepresentable {
  let image: UIImage
  let sku: String
  let time: Double
  let reduce: Bool
  func makeUIView(context: Context) -> PreludePlate { PreludePlate(frame: .zero) }
  // UIKit's image dimensions must never take precedence over the reserved
  // 3:4 area, including after the asynchronous preview finishes decoding.
  func sizeThatFits(_ proposal: ProposedViewSize, uiView: PreludePlate, context: Context) -> CGSize? {
    proposal.replacingUnspecifiedDimensions(by: .zero)
  }
  func updateUIView(_ view: PreludePlate, context: Context) {
    view.display(image, sku: sku, time: time, reduce: reduce)
  }
  static func dismantleUIView(_ view: PreludePlate, coordinator: ()) { view.releasePlate() }
}

// Full-screen programmes use the same seven light samples,
// projection and release path as the opening in the embroidery reader.
struct ExhibitionLight: View {
  let photo: UIImage
  let sku: String
  let time: Double
  let reduce: Bool
  var body: some View {
    PreludePhoto(image: photo, sku: sku, time: time, reduce: reduce)
  }
}

struct LightPreludeView: View {
  let plant: Plant
  let preview: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var scene
  @Environment(\.dismiss) private var dismiss
  @State private var image: UIImage?
  @State private var started: Date?
  @State private var elapsed = 0.0
  private var phase: Double { preview ? studio.letterPhase : studio.homeLetterPhase }
  private var copy: Message { plant.copy(studio.lang) }

  private func time(_ now: Date) -> Double {
    min(LightPrelude.seconds, max(0, elapsed + (started.map { now.timeIntervalSince($0) } ?? 0)))
  }
  private func seek(_ value: Double) {
    started = nil
    elapsed = min(LightPrelude.seconds, max(0, value))
  }
  private func play() {
    if started != nil { seek(time(.now)) }
    else {
      if elapsed >= LightPrelude.seconds { elapsed = 0 }
      started = .now
    }
  }
  private var action: String {
    if started != nil { return studio.wording("暂停", "Pause", "Pausa") }
    if elapsed >= LightPrelude.seconds { return studio.wording("重播", "Replay", "Rivedi") }
    return studio.wording("播放", "Play", "Riproduci")
  }

  private var controls: some View {
    HStack(spacing: 10) {
      Button(action: play) {
        Image(systemName: started != nil ? "pause.fill" : elapsed >= LightPrelude.seconds ? "arrow.counterclockwise" : "play.fill")
          .contentTransition(.opacity)
          .frame(width: 40, height: 40).background(Tone.gold, in: Circle()).frame(width: 44, height: 44)
      }.accessibilityLabel(action)
      TimelineView(.animation(paused: started == nil)) { tick in
        let now = time(tick.date)
        HStack(spacing: 8) {
          Slider(value: Binding(get: { now }, set: seek), in: 0...LightPrelude.seconds)
            .accessibilityLabel(studio.wording("光影进度", "Light progress", "Avanzamento della luce"))
            .accessibilityValue(studio.menuCopy.durationLabel(now))
          Text(verbatim: String(Int(now)) + " / 8 s").font(.footnote.monospacedDigit())
            .frame(width: 60).accessibilityHidden(true)
        }
      }
    }
    .frame(maxWidth: 560).tint(Tone.ink).disabled(image == nil)
  }

  private var plate: some View {
    Color.clear.overlay {
      if let image {
        TimelineView(.animation(paused: started == nil)) { tick in
          PreludePhoto(image: image, sku: plant.sku, time: time(tick.date), reduce: reduce)
        }
        .transition(.opacity)
      }
    }.background(Tone.ink.opacity(0.035)).clipShape(RoundedRectangle(cornerRadius: 19))
      .accessibilityElement(children: .ignore).accessibilityLabel(copy.name)
  }

  private func caption(_ large: Bool, _ small: Bool, width: CGFloat) -> some View {
    // Keep the text slots stable across languages. A short landscape
    // window can fit the whole name on one line beside the photograph.
    let oneLine = small && width >= 336
    let titleHeight: CGFloat = oneLine ? 34 : small ? 60 : large ? 96 : 74
    return VStack(spacing: small ? 5 : large ? 17 : 10) {
      StoryMark().frame(width: small ? 88 : large ? 156 : 115, height: small ? 22 : large ? 39 : 29)
      Text(verbatim: "MILANO   ·   " + plant.sku).tracking(2.4).font(.caption2.weight(.medium)).opacity(0.7)
      Text(copy.name).translating(phase).font(Tone.title(small ? 21 : large ? 34 : 26))
        .lineLimit(oneLine ? 1 : 2).minimumScaleFactor(0.62).frame(height: titleHeight)
      Text(studio.text(LightPrelude.caption)).translating(phase)
        .font(.system(size: small ? 13 : large ? 19 : 15))
        .lineSpacing(small ? 1 : 3).lineLimit(5).minimumScaleFactor(0.77)
        .frame(height: small ? 78 : large ? 134 : 106, alignment: .top)
    }.multilineTextAlignment(.center).frame(width: width)
  }

  private func exhibition(_ size: CGSize) -> some View {
    let wide = size.width > size.height * 1.08
    let small = size.height < 500 || (!wide && size.height < 645)
    let large = size.width > 800 && size.height > 590
    let gap: CGFloat = small ? 10 : wide ? 34 : 20
    let w = wide ? min(size.width * 0.50, size.height * 0.75) :
      max(1, min(size.width, (size.height - gap - (small ? 195 : large ? 337 : 258)) * 0.75))
    let captionWidth = min(460, max(1, size.width - (wide ? w + gap : 0)))
    let layout = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
    return layout {
      plate.frame(width: w, height: w / 0.75)
      caption(large, small, width: captionWidth).layoutPriority(1)
    }.frame(width: size.width, height: size.height)
  }

  var body: some View {
    VStack(spacing: 6) {
      if preview {
        HStack(spacing: 4) {
          Text(studio.text(LightPrelude.title)).translating(phase).font(Tone.title(20))
            .lineLimit(1).minimumScaleFactor(0.56)
          Spacer(minLength: 0)
          LanguageStrip()
          Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
            .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
        }.frame(height: 44)
          .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
      }
      GeometryReader { area in exhibition(area.size) }
      if preview {
        controls
      } else {
        Label(studio.wording("轻触浏览", "Tap to explore", "Tocca per esplorare"), systemImage: "hand.tap")
          .font(.subheadline).translating(phase).frame(height: 32)
      }
    }
    .padding(.horizontal, 18).padding(.vertical, 8)
    .foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
    .contentShape(Rectangle())
    .overlay {
      if !preview {
        Button { studio.enterFromWelcome() } label: {
          Color.clear.contentShape(Rectangle())
        }.accessibilityLabel(studio.wording("进入图鉴", "Explore the collection", "Esplora la collezione"))
      }
    }
    .task(id: plant.sku) {
      guard let result = await Resources.load(plant.foliage, 1920, retainPreview: false), !Task.isCancelled else { return }
      withAnimation(.easeInOut(duration: reduce ? 0.12 : 0.36)) { image = result }
      if !reduce { started = .now }
    }
    .task(id: started) {
      guard let start = started else { return }
      do { try await Task.sleep(for: .seconds(LightPrelude.seconds - elapsed)) } catch { return }
      if start == started { seek(LightPrelude.seconds) }
    }
    .onChange(of: scene) { _, value in if value != .active { seek(time(.now)) } }
    .onChange(of: reduce) { _, value in if value { seek(time(.now)) } }
  }

  @MainActor static func illuminated(in root: UIView) -> Bool {
    if let plate = root as? PreludePlate {
      guard let window = plate.window else { return false }
      let frame = plate.convert(plate.bounds, to: window)
      return plate.lit && frame.width > 1 && abs(frame.width - frame.height * 0.75) < 1.5
    }
    return root.subviews.contains { illuminated(in: $0) }
  }
}
