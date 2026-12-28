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
  @State private var reference = 0
  @State private var showPhoto = false
  private var studyImage: String? { showPhoto ? nil : plant.comparisonImage }
  @State private var focus: Focus = .whole
  @State private var light = SheenSetting()
  @State private var entered = false
  @Namespace private var selected
  enum Focus: CaseIterable { case whole, motif, edge, nature }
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
    withAnimation(reduce ? .easeOut(duration: 0.15) : .smooth(duration: 0.42)) {
      focus = mode
    }
  }
  var body: some View {
    GeometryReader { geo in
      let width = geo.size.width
      let wide = width >= 740 || width > geo.size.height * 1.15
      let margin: CGFloat = width < 600 ? 16 : 32
      let top = PageHeader(geo.size).top(studio.immersive, normal: geo.size.height < 500 ? 3 : 12)
      VStack(spacing: geo.size.height < 500 ? 6 : 14) {
        HStack(spacing: 0) {
          if width > 520 {
            Text(studio.studyTitle).translating(studio.letterPhase).font(Tone.title(24)).lineLimit(1).minimumScaleFactor(0.7)
          } else {
            Text(plant.sku).font(.subheadline.bold()).tracking(1.6)
          }
          Spacer(minLength: 4)
          LanguageStrip()
          Button { dismiss() } label: {
            Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
          }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
        }.frame(height: 44).fixedSize(horizontal: false, vertical: true)
          .background(Tone.paper).zIndex(2)
        GeometryReader { area in
          let w = area.size.width, h = area.size.height
          let ratio: CGFloat = plant.sku == "ANA17" ? 0.75 : 0.97
          let gap: CGFloat = wide ? min(w * 0.05, 68) : 14
          let heading: CGFloat = h < 360 ? 24 : 32
          let available = max(1, (wide ? h : h * 0.55) - heading)
          let art = min(wide ? w * 0.55 : w, available * ratio)
          let axis = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
          axis {
            StitchCanvas(plant: plant, study: study, botanicalPhoto: botanicalPhoto, studyImage: studyImage,
                         focus: focus, heading: heading, light: $light, select: choose)
              .frame(width: art, height: art / ratio + heading)
              .contentShape(Rectangle())
            VStack(alignment: .leading, spacing: 12) {
              tabs
              if focus != .nature {
                SheenControl(light: $light)
                  .transition(.opacity)
              }
              ScrollViewReader { reader in
                ScrollView {
                  notes.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 20).id("study-notes")
                }.scrollBounceBehavior(.basedOnSize)
                  .onChange(of: focus) { _, _ in
                    reader.scrollTo("study-notes", anchor: .top)
                  }
              }
            }
            .frame(width: wide ? min(480, w - art - gap) : w,
                   height: wide ? min(540, h) : max(1, h - art / ratio - heading - gap))
            .opacity(entered ? 1 : 0).offset(y: entered || reduce ? 0 : 14)
          }.frame(width: w, height: h).contentShape(Rectangle())
        }.contentShape(Rectangle()).clipped()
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
      if ProcessInfo.processInfo.environment["TATATA_LIGHT_REPLAY"] == "1" {
        await replayLight()
      }
    }
    .accessibilityAction(.escape) { dismiss() }
  }
  private var tabs: some View {
    HStack(spacing: 0) {
      ForEach(Focus.allCases, id: \.self) { mode in
        Button { choose(mode) } label: {
          Text(label(mode)).translating(studio.letterPhase).font(.subheadline.weight(.semibold))
            .lineLimit(1).minimumScaleFactor(0.69)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
              if focus == mode {
                Capsule().fill(Tone.gold).matchedGeometryEffect(id: "tab", in: selected)
              }
            }
        }.accessibilityAddTraits(focus == mode ? .isSelected : [])
      }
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
      }.fixedSize(horizontal: false, vertical: true)
  }
  private var notes: some View {
    return VStack(alignment: .leading, spacing: 13) {
      localized { words in plant.sku + "   /   " + words.text(plant.motif) }
        .font(.caption.weight(.semibold)).tracking(1.3).opacity(0.72)
      localized { words in plant.copy(words.lang).name }.font(Tone.title(28)).fixedSize(horizontal: false, vertical: true)
      if focus == .nature {
        if studyImage != nil {
          localized { $0.wording("如果绣叶真的长在植物上，会是什么样？拖动分隔线对照，双击放大或还原。",
            "What if the embroidered leaves came to life? Drag the divider to compare. Double-tap to zoom in or out.",
            "E se le foglie ricamate prendessero vita? Trascina la linea per confrontarle. Tocca due volte per ingrandire o tornare alla vista iniziale.") }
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
          ? words.wording("点选叶片上的金色标记，放大观察绣线。", "Tap a gold dot to look closer at the stitches.",
                           "Tocca un punto dorato per osservare i fili.")
          : words.wording("局部放大 · 拖动查看，轻点还原", "Detail · Drag to pan, tap to reset",
                           "Dettaglio · Trascina per spostare, tocca per tornare") }
          .font(.subheadline.weight(.medium))
        localized { words in focus == .whole ? plant.copy(words.lang).designStory : focus == .motif ? plant.copy(words.lang).introduction :
          words.wording("沿着轮廓看一圈。留意叶尖与凹口处的绣线怎样转向，再看边缘的颜色如何与叶面衔接。",
                         "Follow the outline. Notice how the thread turns at the tips and folds, and where the border changes colour.",
                         "Segui il contorno. Osserva come cambia la direzione del filo sulle punte e nelle pieghe e dove il bordo cambia colore.") }
          .lineSpacing(5).fixedSize(horizontal: false, vertical: true).id(focus)
        Divider()
        localized { words in words.wording("作品配色", "Colour palette", "Tavolozza") }.font(.caption.weight(.semibold))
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

/// Local to one reader. A trip to Compare hides the effect without moving
/// the light or overwriting any of the user's saved appearance settings.
private struct SheenSetting: Equatable {
  var enabled = false
  var position = 0.32
}

private struct SheenControl: View {
  @Binding var light: SheenSetting
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var side = 0
  @State private var tick = false

  private var title: String { studio.wording("丝线光泽", "Thread sheen", "Riflessi") }
  private var direction: String { studio.wording("光线方向", "Light direction", "Direzione della luce") }
  private func set(_ value: Double) {
    light.enabled = true
    light.position = min(1, max(0, value))
    let next = value < 0.48 ? -1 : value > 0.52 ? 1 : 0
    if next != 0 {
      if side == -next { tick.toggle() }
      side = next
    }
  }

  var body: some View {
    HStack(spacing: 14) {
      Button {
        withAnimation(.easeInOut(duration: reduce ? 0.13 : 0.25)) { light.enabled.toggle() }
      } label: {
        HStack(spacing: 6) {
          Image(systemName: light.enabled ? "sun.max.fill" : "sun.max")
            .contentTransition(.opacity)
          Text(title).translating(studio.letterPhase)
            .lineLimit(1).minimumScaleFactor(0.7)
        }.font(.subheadline.weight(.semibold))
          .frame(width: 146, height: 36)
          .background(light.enabled ? Tone.gold : Tone.ink.opacity(0.065), in: Capsule())
          .frame(height: 44)
      }.accessibilityLabel(title)
        .accessibilityValue(light.enabled ? studio.wording("开", "On", "Attivi") : studio.wording("关", "Off", "Disattivi"))
        .accessibilityHint(studio.wording("模拟光线照在绣线上的效果。", "Simulate light on the threads.",
                                         "Simula la luce sui fili."))
      GeometryReader { geo in
        let travel = max(1, geo.size.width - 30)
        ZStack(alignment: .leading) {
          Capsule().fill(Tone.ink.opacity(0.23)).frame(height: 1)
            .padding(.horizontal, 15)
          ForEach(0...16, id: \.self) { i in
            Capsule().fill(Tone.ink.opacity(i.isMultiple(of: 4) ? 0.6 : 0.25))
              .frame(width: 1.5, height: i.isMultiple(of: 4) ? 13 : 6)
              .offset(x: 14.25 + travel * CGFloat(i) / 16)
          }
          Circle().fill(light.enabled ? Tone.gold : Tone.paper)
            .overlay(Circle().strokeBorder(Tone.ink.opacity(0.45)))
            .overlay {
              Image(systemName: "sun.max.fill").font(.system(size: 16))
                .rotationEffect(.degrees(reduce ? 0 : light.position * 90))
            }
            .frame(width: 30, height: 30)
            .offset(x: travel * light.position)
        }.frame(width: geo.size.width, height: 44)
          .contentShape(Rectangle())
          .gesture(DragGesture(minimumDistance: 0).onChanged {
            set(($0.location.x - 15) / travel)
          }.onEnded { _ in side = 0 })
      }.frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(direction)
        .accessibilityValue(light.position.formatted(.percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { change in
          switch change {
          case .increment: set(light.position + 0.05)
          case .decrement: set(light.position - 0.05)
          @unknown default: break
          }
        }
        .sensoryFeedback(.selection, trigger: tick)
    }
  }
}

@MainActor private final class SheenLayer {
  let layer = CALayer()
  private let low = CALayer(), high = CALayer()
  private var request: BlockOperation?
  private var frames: [CGImage] = []
  private var blend = ThreadLight.Blend(0)
  private var reduce = false

  init() {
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
    CATransaction.commit()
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
    CATransaction.commit()
    frames.removeAll()
  }

  func show(_ photo: CGImage, sku: String, position: Double, reduce: Bool) {
    self.reduce = reduce
    let next = ThreadLight.Blend(position)
    let previous = blend
    blend = next
    if !frames.isEmpty {
      if previous != next { display(changePair: previous.first != next.first) }
      return
    }
    guard request == nil,
          let mask = UIImage(named: "mask-\(sku)-leaf", in: Resources.bundle, compatibleWith: nil)?.cgImage
    else { return }
    let job = BlockOperation()
    request = job
    job.addExecutionBlock { [weak self, weak job] in
      guard let job, !job.isCancelled else { return }
      let result = autoreleasepool {
        ThreadLight.render(photo: photo, background: mask) { job.isCancelled }
      }
      DispatchQueue.main.async { [weak self, weak job] in
        guard let self, let job, self.request === job, !job.isCancelled else { return }
        self.request = nil
        guard let result else { return }
        self.frames = result
        self.display(changePair: true)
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

  // A drag only changes the weights of the two adjacent light directions.
  private func display(changePair: Bool) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if changePair {
      low.contents = frames[blend.first]
      high.contents = frames[blend.first + 1]
    }
    low.opacity = 1 - blend.fraction
    high.opacity = blend.fraction
    CATransaction.commit()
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
  @Binding var light: SheenSetting
  let select: (Focus) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var embroidery: String { studio.wording("刺绣", "Embroidery", "Ricamo") }
  private var nature: String {
    studyImage == nil ? studio.wording("植物实拍", "Plant photo", "Foto della pianta")
      : studio.wording("拟真叶片", "Simulated leaf", "Foglia simulata")
  }
  var body: some View {
    GeometryReader { geo in
      // Fit both full plates, including their original margins. Other modes
      // keep the established crop and gold observation points.
      let h = max(1, geo.size.height - heading)
      let w = focus == .nature ? min(geo.size.width, h * 0.75) : geo.size.width
      let size = CGSize(width: w, height: h)
      VStack(spacing: 0) {
        ZStack {
          HStack(spacing: 8) {
            Text(embroidery).translating(studio.letterPhase)
              .frame(maxWidth: .infinity, alignment: .leading)
            Text(nature).translating(studio.letterPhase)
              .frame(maxWidth: .infinity, alignment: .trailing)
          }.opacity(focus == .nature ? 1 : 0).accessibilityHidden(true)
          if focus != .nature && light.enabled {
            Text(studio.wording("模拟光照", "Simulated light", "Luce simulata"))
              .translating(studio.letterPhase).font(.caption.weight(.medium))
              .opacity(0.72).transition(.opacity)
          }
        }.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65)
          .padding(.horizontal, 8).frame(height: heading)
        ZStack {
          StitchViewport(path: plant.foliage, study: study, focus: focus, reduce: reduce,
                         sku: plant.sku, position: light.enabled ? light.position : nil,
                         right: focus == .nature ? studyImage ?? botanicalPhoto.path : nil,
                         title: plant.copy(studio.lang).name, leftLabel: embroidery, rightLabel: nature,
                         zoomLabel: studio.wording("放大或还原", "Zoom or reset", "Ingrandisci o ripristina")) {
            select(.whole)
          }
          if focus == .whole {
            dot(.motif, at: study.motif, in: size)
            dot(.edge, at: study.edge, in: size)
          }
        }.frame(width: w, height: h)
          .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
  let reduce: Bool
  let sku: String
  let position: Double?
  let right: String?
  let title, leftLabel, rightLabel, zoomLabel: String
  let reset: () -> Void
  @Environment(\.displayScale) private var scale

  func makeUIView(context: Context) -> StitchSurface { StitchSurface() }
  func updateUIView(_ view: StitchSurface, context: Context) {
    view.reset = reset
    view.accessibilityLabel = right == nil ? title : leftLabel + " / " + rightLabel
    view.accessibilityCustomActions = right == nil ? nil : [
      UIAccessibilityCustomAction(name: zoomLabel) { [weak view] _ in
        view?.toggleZoom(at: nil)
        return true
      }
    ]
    view.configure(path, right: right, study: study, focus: focus, scale: scale, reduce: reduce)
    view.setLight(position, sku: sku)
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

  func clear() {
    request?.cancel()
    request = nil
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

private final class StitchSurface: UIView {
  typealias Focus = EmbroideryReader.Focus
  private let photo = StitchPlate()
  private let sheen = SheenLayer()
  private var light: Double?
  private var sku = ""
  private let right = StitchPlate()
  private let clip = UIView()
  private let divider = UIView()
  private let handle = UIImageView(image: UIImage(systemName: "chevron.left.chevron.right",
    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)))
  private var path = ""
  private var selection: String?
  private var focus: Focus = .whole
  private var point = CGPoint.zero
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
  var reset: (() -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = true
    isAccessibilityElement = true
    addSubview(photo)
    photo.layer.addSublayer(sheen.layer)
    clip.clipsToBounds = true
    clip.addSubview(right)
    addSubview(clip)
    divider.backgroundColor = UIColor(Tone.paper)
    handle.contentMode = .center
    handle.tintColor = UIColor(Tone.ink)
    handle.backgroundColor = UIColor(Tone.paper).withAlphaComponent(0.96)
    handle.layer.cornerRadius = 21
    for v in [clip, divider, handle] {
      v.alpha = 0
      v.isUserInteractionEnabled = false
      if v !== clip {
        v.layer.shadowOpacity = 0.24
        v.layer.shadowRadius = 3
        v.layer.shadowOffset = .zero
        addSubview(v)
      }
    }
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
  }

  func configure(_ source: String, right nextImage: String?, study: StitchStudy,
                 focus next: Focus, scale: CGFloat, reduce: Bool) {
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
      if changed || nextImage == nil {
        clip.alpha = 0
        divider.alpha = 0
        handle.alpha = 0
        right.clear()
      }
      if let nextImage {
        right.load(nextImage) { [weak self] in
          guard let self else { return }
          self.updateTiles()
          let fade = CATransition()
          fade.type = .fade
          fade.duration = self.reduce ? 0.14 : 0.24
          self.clip.layer.add(fade, forKey: "reference")
          self.clip.alpha = 1
          self.handle.alpha = 1
          self.divider.alpha = 1
        }
      }
    }
    guard changed || focus != next else {
      if densityChanged { updateTiles() }
      return
    }
    pan.isEnabled = false
    pinch.isEnabled = false
    focus = next
    pan.isEnabled = enlarged || next == .nature
    pinch.isEnabled = next == .nature
    double.isEnabled = next == .nature
    accessibilityTraits = next == .nature ? [.image, .adjustable] : .image
    point = next == .edge ? study.edge : study.motif
    positionDivider()
    moveToFocus(animated: !changed)
  }

  func setLight(_ setting: Double?, sku: String) {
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
    sheen.show(image, sku: sku, position: light, reduce: reduce)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard photo.bounds.size != bounds.size, !bounds.isEmpty else { return }
    let old = photo.bounds.size
    let t = photo.transform
    for plate in [photo, right] {
      plate.bounds = bounds
      plate.center = CGPoint(x: bounds.midX, y: bounds.midY)
      plate.tiles.frame = bounds
    }
    sheen.fit(bounds.size)
    positionDivider()
    if focus == .nature, old.width > 0, old.height > 0 {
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

  private func moveToFocus(animated: Bool) {
    guard !bounds.isEmpty else { return }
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
    if animate && zoom == 1 {
      CATransaction.setCompletionBlock { [weak self] in
        guard let self, self.photo.transform.a == 1 else { return }
        self.updateTiles()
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
    if !animate || zoom > 1 { updateTiles() }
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

  private var nativeZoom: CGFloat { max(2, 12000 / max(1, bounds.height * scale)) }

  func toggleZoom(at location: CGPoint?) {
    guard focus == .nature else { return }
    capture()
    let center = CGPoint(x: bounds.midX, y: bounds.midY)
    if photo.transform.a > 1.001 {
      move(to: .zero, zoom: 1, animated: true)
    } else {
      zoom(from: location ?? center, to: center, factor: nativeZoom, animated: true)
    }
  }
  @objc private func doubleTap(_ g: UITapGestureRecognizer) { toggleZoom(at: g.location(in: self)) }
  @objc private func tap(_ g: UITapGestureRecognizer) {
    if enlarged { reset?() }
    else if focus == .nature && photo.transform.a == 1 {
      wipe(StitchStudy.split(g.location(in: self).x, width: bounds.width))
    }
  }
  @objc private func magnify(_ g: UIPinchGestureRecognizer) {
    guard focus == .nature, g.numberOfTouches >= 2 else { return }
    let point = g.location(in: self)
    if g.state == .began {
      capture()
      anchor = point
    }
    zoom(from: anchor, to: point, factor: min(2 * nativeZoom, max(1, origin.a * g.scale)), animated: false)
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
      let ending = enlarged && g.state == .ended && abs(origin.a - StitchStudy.zoom) > 0.001
      let z = ending ? StitchStudy.zoom : origin.a
      let target = CGSize(width: shift.width * z / origin.a, height: shift.height * z / origin.a)
      move(to: StitchStudy.clamped(target, in: bounds.size, scale: z), zoom: z, animated: ending)
    }
  }
}

// Console-only device regression, run from Studio.measureReturns. No screenshots,
// preference writes or changes to the library during a normal visit.
extension EmbroideryReader {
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
      light.enabled = true
      for _ in 0..<80 {
        try await Task.sleep(for: .milliseconds(40))
        if view.illuminated { break }
      }
      guard view.illuminated else { return }
      choose(.motif)
      for step in 0...24 {
        light.position = Double(step) / 24
        try await Task.sleep(for: .milliseconds(33))
      }
      guard view.illuminated, view.atRight else { return }
      print("ThreadLight", plant.sku, "motif", view.bounds.size, "right")
      choose(.edge)
      try await Task.sleep(for: .milliseconds(100))
      choose(.nature)
      try await Task.sleep(for: .milliseconds(700))
      guard view.unlit, view.aligned(plant.comparisonImage) else { return }
      print("ThreadLight", plant.sku, "comparison clean")
      choose(.edge)
      try await Task.sleep(for: .milliseconds(900))
      guard view.illuminated, view.atRight else { return }
      choose(.whole)
      light.enabled = false
      try await Task.sleep(for: .milliseconds(550))
      guard view.unlit else { return }
      print("ThreadLight", plant.sku, "restored")
      fflush(stdout)
      dismiss()
    } catch { return }
  }
}

extension StitchSurface {
  fileprivate var unlit: Bool { sheen.layer.sublayers?.allSatisfy { $0.contents == nil } == true }
  fileprivate var illuminated: Bool {
    sheen.layer.sublayers?.count == 2 && sheen.layer.sublayers?.allSatisfy { $0.contents != nil } == true
      && sheen.layer.superlayer === photo.layer && sheen.layer.frame.contains(photo.bounds.insetBy(dx: 1, dy: 1))
  }
  fileprivate var atRight: Bool { sheen.layer.sublayers?.last?.opacity == 1 }
  fileprivate func aligned(_ name: String) -> Bool {
    right.path == name && photo.transform == right.transform && photo.bounds == right.bounds
  }
}
