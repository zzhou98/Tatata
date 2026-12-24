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
            StitchCanvas(plant: plant, study: study, botanicalPhoto: botanicalPhoto, studyImage: studyImage, focus: focus, heading: heading, select: choose)
              .frame(width: art, height: art / ratio + heading)
              .contentShape(Rectangle())
            VStack(alignment: .leading, spacing: 12) {
              tabs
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
          localized { $0.wording("左右拖动，看看绣叶的花纹长在鲜叶上是什么样。右侧为模拟图。", "Drag to see the embroidered pattern on a simulated living leaf.", "Trascina per vedere il motivo ricamato su una foglia simulata.") }
        } else {
          localized { words in words.wording("左右拖动，对照绣叶与植物实拍。", "Drag to compare the embroidery with the plant.",
                           "Trascina per confrontare il ricamo e la pianta.") }
        }
        ScrollView(.horizontal, showsIndicators: false) {
          LazyHStack(spacing: 8) {
            if let path = plant.comparisonImage {
              Button { withAnimation(reduce ? nil : .smooth(duration: 0.28)) { showPhoto = false } } label: {
                Shot(path, size: 400).frame(width: 54, height: 72)
                  .clipShape(RoundedRectangle(cornerRadius: 10))
                  .overlay { if !showPhoto {
                    RoundedRectangle(cornerRadius: 12).inset(by: -2).stroke(Tone.gold, lineWidth: 3)
                      .matchedGeometryEffect(id: "photo", in: selected)
                  } }
              }.accessibilityLabel(studio.wording("拟真叶片", "Simulated leaf", "Foglia simulata"))
                .accessibilityAddTraits(showPhoto ? [] : .isSelected)
            }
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

private struct StitchCanvas: View {
  typealias Focus = EmbroideryReader.Focus
  let plant: Plant
  let study: StitchStudy
  let botanicalPhoto: BotanicalPhoto
  let studyImage: String?
  let focus: Focus
  let heading: CGFloat
  let select: (Focus) -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var embroidery: String { studio.wording("刺绣", "Embroidery", "Ricamo") }
  private var nature: String {
    studyImage == nil ? studio.wording("实拍", "Plant", "Pianta")
      : studio.wording("拟真叶片", "Simulated leaf", "Foglia simulata")
  }
  var body: some View {
    VStack(spacing: 0) {
      // Both labels stay outside the crop, including at the extremes of the slider.
      HStack(spacing: 8) {
        Text(embroidery).translating(studio.letterPhase)
          .frame(maxWidth: .infinity, alignment: .leading)
        Text(nature).translating(studio.letterPhase)
          .frame(maxWidth: .infinity, alignment: .trailing)
      }.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65)
        .padding(.horizontal, 8).frame(height: heading)
        .opacity(focus == .nature ? 1 : 0).accessibilityHidden(true)
      GeometryReader { geo in
        let size = geo.size
        ZStack {
          StitchViewport(path: plant.foliage, study: study, focus: focus, reduce: reduce) { select(.whole) }
            .accessibilityLabel(plant.copy(studio.lang).name)
          if focus == .whole {
            dot(.motif, at: study.motif, in: size)
            dot(.edge, at: study.edge, in: size)
          }
          StitchComparison(path: focus == .nature ? studyImage ?? botanicalPhoto.path : nil,
                           embroidery: embroidery, nature: nature, size: size)
        }.frame(width: size.width, height: size.height)
          .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      }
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

// Keep the split and its gesture local. Only the mask and handle need to move.
private struct StitchComparison: View {
  let path: String?
  let embroidery, nature: String
  let size: CGSize
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var split: CGFloat = 0.5
  @State private var photo: UIImage?
  @State private var visible = false

  var body: some View {
    let fraction = visible || reduce ? split : 1
    let x = fraction * size.width
    ZStack {
      ZStack {
        if let photo {
          Image(uiImage: photo).resizable().scaledToFill()
            .frame(width: size.width, height: size.height).clipped()
            .id(ObjectIdentifier(photo)).transition(.opacity)
        }
      }.frame(width: size.width, height: size.height)
        .mask { Rectangle().scaleEffect(x: 1 - fraction, anchor: .trailing) }
      Rectangle().fill(Tone.paper).frame(width: 2)
        .shadow(color: .black.opacity(0.4), radius: 2)
        .position(x: x, y: size.height / 2)
      Image(systemName: "arrow.left.and.right").font(.body.bold())
        .frame(width: 46, height: 36).background(Tone.gold, in: Capsule())
        .shadow(color: .black.opacity(0.17), radius: 6, y: 2)
        .position(x: min(size.width - 25, max(25, x)), y: size.height / 2)
    }.frame(width: size.width, height: size.height)
      .opacity(visible ? 1 : 0).contentShape(Rectangle())
      .allowsHitTesting(path != nil && visible)
      .gesture(DragGesture(minimumDistance: 0).onChanged {
        split = StitchStudy.split($0.location.x, width: size.width)
      })
      .accessibilityHidden(path == nil)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(embroidery + " / " + nature)
      .accessibilityValue(embroidery + " " + Double(split).formatted(.percent.precision(.fractionLength(0))))
      .accessibilityAdjustableAction { direction in
        withAnimation(reduce ? nil : .smooth(duration: 0.18)) {
          split = min(1, max(0, split + (direction == .increment ? 0.1 : -0.1)))
        }
      }
      .task(id: path) {
        guard let path else {
          guard visible else { return }
          withAnimation(.easeOut(duration: reduce ? 0.14 : 0.25)) {
            visible = false
          } completion: {
            if !visible { photo = nil }
          }
          return
        }
        // Keep the previous frame until the replacement has been decoded.
        guard let image = await Resources.load(path, 1920, retainPreview: false), !Task.isCancelled else { return }
        if visible {
          withAnimation(.easeInOut(duration: reduce ? 0.14 : 0.28)) { photo = image }
        } else {
          photo = image
          withAnimation(reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.44).delay(0.15)) {
            visible = true
          }
        }
      }
  }
}

private struct StitchViewport: UIViewRepresentable {
  let path: String
  let study: StitchStudy
  let focus: EmbroideryReader.Focus
  let reduce: Bool
  let reset: () -> Void
  @Environment(\.displayScale) private var scale

  func makeUIView(context: Context) -> StitchSurface { StitchSurface() }
  func updateUIView(_ view: StitchSurface, context: Context) {
    view.reset = reset
    view.configure(path, study: study, focus: focus, scale: scale, reduce: reduce)
  }
  static func dismantleUIView(_ view: StitchSurface, coordinator: ()) { view.stop() }
}

// A single, persistent image transform owns both the resting position and
// the user's drag. Changing tabs never has to zero a second offset.
private final class StitchSurface: UIView {
  typealias Focus = EmbroideryReader.Focus
  private let photo = UIImageView()
  private let tiles = DetailTiles()
  private var path = ""
  private var focus: Focus = .whole
  private var point = CGPoint.zero
  private var scale: CGFloat = 1
  private var reduce = false
  private var loading: Task<Void, Never>?
  private var enlarged: Bool { focus == .motif || focus == .edge }
  private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(drag))
  private var origin = CGAffineTransform.identity
  var reset: (() -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = true
    photo.contentMode = .scaleAspectFill
    photo.clipsToBounds = true
    addSubview(photo)
    photo.addSubview(tiles)
    addGestureRecognizer(pan)
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
  }
  required init?(coder: NSCoder) { fatalError() }

  func stop() {
    loading?.cancel()
    loading = nil
    tiles.clear()
    reset = nil
  }

  func configure(_ source: String, study: StitchStudy, focus next: Focus, scale: CGFloat, reduce: Bool) {
    self.reduce = reduce
    let changed = path != source
    let densityChanged = self.scale != scale
    self.scale = scale
    if changed {
      loading?.cancel()
      tiles.clear()
      path = source
      let cached = Resources.cached(source, 1920)
      photo.image = cached ?? Resources.cached(source, 1440) ?? Resources.cached(source, 880)
      if cached == nil {
        loading = Task { [weak self] in
          guard let image = await Resources.load(source, 1920, retainPreview: false), !Task.isCancelled else { return }
          self?.photo.image = image
        }
      }
    }
    guard changed || focus != next else {
      if densityChanged && enlarged { updateTiles(photo.transform) }
      return
    }
    // Cancel an active recognizer before adopting the new target.
    pan.isEnabled = false
    focus = next
    pan.isEnabled = enlarged
    point = next == .edge ? study.edge : study.motif
    moveToFocus(animated: !changed)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard photo.bounds.size != bounds.size, !bounds.isEmpty else { return }
    photo.bounds = bounds
    photo.center = CGPoint(x: bounds.midX, y: bounds.midY)
    tiles.frame = photo.bounds
    moveToFocus(animated: false)
  }

  private func moveToFocus(animated: Bool) {
    guard !bounds.isEmpty else { return }
    let shift = enlarged ? StitchStudy.offset(center: point, in: bounds.size) : .zero
    move(to: shift, zoom: enlarged ? StitchStudy.zoom : 1, animated: animated)
  }

  private func updateTiles(_ transform: CGAffineTransform) {
    tiles.show(path, size: bounds.size, zoom: transform.a,
               shift: CGSize(width: transform.tx, height: transform.ty), scale: scale)
  }

  private func move(to shift: CGSize, zoom: CGFloat, animated: Bool) {
    let target = CGAffineTransform(a: zoom, b: 0, c: 0, d: zoom, tx: shift.width, ty: shift.height)
    if enlarged { updateTiles(target) }
    guard animated && window != nil else {
      photo.layer.removeAllAnimations()
      photo.transform = target
      if !enlarged { tiles.clear() }
      return
    }
    // Animate absolute layer values. UIKit's additive transform animation
    // can multiply a translation delta by the existing 2.45x scale.
    let layer = photo.layer
    let start = layer.presentation()?.transform ?? layer.transform
    if CATransform3DEqualToTransform(start, CATransform3DMakeAffineTransform(target)),
       photo.transform == target, layer.animation(forKey: "study") == nil {
      if !enlarged { tiles.clear() }
      return
    }
    let animation: CAAnimation
    if reduce {
      let fade = CATransition()
      fade.type = .fade
      fade.duration = 0.15
      animation = fade
    } else {
      let move = CABasicAnimation(keyPath: "transform")
      move.fromValue = NSValue(caTransform3D: start)
      move.toValue = NSValue(caTransform3D: CATransform3DMakeAffineTransform(target))
      move.duration = 0.48
      animation = move
    }
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if !enlarged {
      CATransaction.setCompletionBlock { [weak self] in
        guard let self, !self.enlarged else { return }
        self.tiles.clear()
      }
    }
    photo.transform = target
    layer.add(animation, forKey: "study")
    CATransaction.commit()
  }

  @objc private func tap() { if enlarged { reset?() } }
  @objc private func drag(_ gesture: UIPanGestureRecognizer) {
    guard enlarged && gesture.isEnabled else { return }
    switch gesture.state {
    case .began:
      origin = photo.layer.presentation()?.affineTransform() ?? photo.transform
      photo.layer.removeAllAnimations()
    case .changed, .ended, .cancelled: break
    default: return
    }
    let delta = gesture.translation(in: self)
    let shift = StitchStudy.clamped(CGSize(width: origin.tx + delta.x, height: origin.ty + delta.y),
                                    in: bounds.size, scale: origin.a)
    // A drag can interrupt the zoom itself. Resume around the visible centre.
    if (gesture.state == .ended || gesture.state == .cancelled) && abs(origin.a - StitchStudy.zoom) > 0.001 {
      let factor = StitchStudy.zoom / origin.a
      let target = CGSize(width: shift.width * factor, height: shift.height * factor)
      move(to: StitchStudy.clamped(target, in: bounds.size), zoom: StitchStudy.zoom, animated: true)
    } else {
      photo.transform = CGAffineTransform(a: origin.a, b: 0, c: 0, d: origin.a, tx: shift.width, ty: shift.height)
      updateTiles(photo.transform)
    }
  }
}
