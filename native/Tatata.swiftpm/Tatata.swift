import SwiftUI
import UIKit

@main struct TatataApp: App {
  private let catalog: Catalog? = Resources.file("catalog.json").flatMap {
    try? Catalog.load(at: $0)
  }
  var body: some Scene {
    WindowGroup {
      if let catalog {
        LibraryRoot(catalog)
      } else {
        ContentUnavailableView(
          "Tatata", systemImage: "leaf",
          description: Text("请打开完整的 Tatata.swiftpm 工程，确认 Resources 中包含 catalog.json。"))
      }
    }
  }
}

struct TouchStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduce
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.contentShape(Rectangle())
      .scaleEffect(configuration.isPressed && !reduce ? 0.946 : 1)
      .opacity(configuration.isPressed ? 0.80 : 1)
      .animation(
        reduce ? nil : .spring(duration: configuration.isPressed ? 0.14 : 0.32, bounce: 0.22),
        value: configuration.isPressed
      )
      .hoverEffect(.highlight)
  }
}
struct RoundIcon: View {
  let symbol: String
  var size: CGFloat = 48
  var body: some View {
    Image(systemName: symbol).font(.system(size: size * 0.42, weight: .regular))
      .foregroundStyle(Tone.ink).frame(width: size, height: size).background(
        Circle().fill(Tone.paper)
      )
      .overlay(Circle().stroke(Tone.ink.opacity(0.38), lineWidth: 1))
  }
}

// Keep the hit rectangle stationary. Only the artwork responds to pressure,
// so moving out of the button cancels cleanly without committing the action.
private struct IconPress: ButtonStyle {
  var scale: CGFloat = 0.81
  var tilt: Double = 0
  @Environment(\.accessibilityReduceMotion) private var reduce
  func makeBody(configuration: Configuration) -> some View {
    let down = configuration.isPressed
    return configuration.label
      .scaleEffect(down && !reduce ? scale : 1)
      .rotationEffect(.degrees(down && !reduce ? tilt : 0))
      .opacity(down ? 0.68 : 1)
      .animation(
        reduce ? nil : (down ? .smooth(duration: 0.09) : .spring(duration: 0.34, bounce: 0.28)),
        value: down
      )
      .modifier(IconHover())
      .contentShape(Rectangle())
  }
}

private struct IconHover: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var hovering = false
  func body(content: Content) -> some View {
    content.scaleEffect(hovering && !reduce ? 1.09 : 1)
      .animation(reduce ? nil : .spring(duration: 0.25, bounce: 0.15), value: hovering)
      .onHover { hovering = $0 }
  }
}

private struct CloseMark: View {
  let closing: Bool
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let folded = closing && !reduce
    ZStack {
      ForEach([-1, 1], id: \.self) { sign in
        Capsule().frame(width: 21, height: 2)
          .rotationEffect(.degrees(folded ? 0 : Double(sign) * 45))
      }
    }
    .scaleEffect(x: folded ? 0.52 : 1, y: 1)
    .opacity(folded ? 0 : 1)
    .animation(
      reduce ? nil : (closing ? .easeIn(duration: 0.15) : .spring(duration: 0.32, bounce: 0.18)),
      value: closing
    )
    .frame(width: 44, height: 44)
  }
}

private struct HeartMark: View {
  let saved: Bool
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    ZStack {
      Image(systemName: "heart.fill")
        .mask { Rectangle().scaleEffect(y: saved ? 1 : 0, anchor: .bottom) }
        .animation(reduce ? nil : .smooth(duration: 0.21), value: saved)
      Image(systemName: "heart")
    }
    .symbolRenderingMode(.monochrome)
    .keyframeAnimator(initialValue: CGFloat(1), trigger: saved) { [reduce] mark, scale in
      mark.scaleEffect(reduce ? 1 : scale)
    } keyframes: { _ in
      CubicKeyframe(saved ? 1.21 : 0.82, duration: 0.13)
      CubicKeyframe(saved ? 0.95 : 1.04, duration: 0.13)
      SpringKeyframe(1, duration: 0.20, spring: .snappy)
    }
  }
}
// Use the page's outer margin for the desktop scroll indicator. Keep the
// column itself aligned with its header, toolbar and non-scrolling footer.
struct PageScroll<Content: View>: View {
  var margin: CGFloat = 18
  var indicators = false
  @ViewBuilder let content: () -> Content

  var body: some View {
    #if targetEnvironment(macCatalyst)
      let rail = min(margin, PageHeader.scrollGutter)
      ScrollView(.vertical, showsIndicators: indicators) {
        content().padding(.trailing, rail)
      }.padding(.trailing, -rail)
    #else
      ScrollView(.vertical, showsIndicators: indicators, content: content)
    #endif
  }
}

// Full-screen pages use the same title baseline, even in a short split window.
struct PageHeader {
  // Catalyst can draw a persistent scroll bar over the last control even
  // when the same view has an unobtrusive transient indicator on iOS.
  #if targetEnvironment(macCatalyst)
  static let scrollGutter: CGFloat = 18
  #else
  static let scrollGutter: CGFloat = 0
  #endif
  // Let illustrated spreads grow only when there is also room vertically.
  // In a short desktop window extra width alone must not enlarge the plates.
  func spread(_ width: CGFloat, upTo limit: CGFloat) -> CGFloat {
    min(limit, width + max(0, height - 850) * 0.8)
  }
  let height: CGFloat
  let narrow: Bool
  init(_ size: CGSize) {
    height = size.height
    narrow = size.width < 510
  }
  var row: CGFloat { narrow ? 54 : (height < 510 ? 52 : (height > 700 ? 90 : 62)) }
  var inset: CGFloat { narrow ? 6 : (height < 510 ? 2 : (height > 700 ? 16 : 6)) }
  var center: CGFloat { row / 2 + inset }
  func top(_ immersive: Bool, normal: CGFloat, control: CGFloat = 44) -> CGFloat {
    immersive ? center - control / 2 : normal
  }
}
extension View {
  func pageOrigin(_ immersive: Bool) -> some View {
    #if targetEnvironment(macCatalyst)
      self
    #else
      ignoresSafeArea(
        .container, edges: immersive && UIDevice.current.userInterfaceIdiom != .phone ? .top : [])
    #endif
  }
}

struct LanguageStrip: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    LanguageOptions(selected: studio.selectedLanguage) { code in
      studio.translate(to: code, reduce: reduce)
    }
  }
}

struct LanguageOptions: View {
  let selected: String
  let select: (String) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduce
  private let codes = ["zh", "en", "it"]
  var body: some View {
    let index = codes.firstIndex(of: selected) ?? 1
    HStack(spacing: 0) {
      ForEach(codes, id: \.self) { code in
        Button {
          select(code)
        } label: {
          Text(code.uppercased())
            .font(.system(size: 15, weight: .semibold))
            .opacity(code == selected ? 1 : 0.68)
            .frame(width: 44, height: 44)
        }
        .accessibilityLabel(code == "zh" ? "中文" : code == "en" ? "English" : "Italiano")
        .accessibilityAddTraits(code == selected ? .isSelected : [])
        .overlay(alignment: .trailing) {
          if code != codes.last {
            Text("/").font(.system(size: 14)).opacity(0.42)
              .frame(width: 10).offset(x: 5)
              .allowsHitTesting(false).accessibilityHidden(true)
          }
        }
      }
    }
    .animation(reduce ? nil : .easeOut(duration: 0.16), value: selected)
    .overlay(alignment: .bottom) {
      LanguageUnderline(index: index)
        .padding(.bottom, 7)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    .fixedSize()
  }
}

// Animate the centre and the stretch separately. A new selection retargets
// the moving spring and restarts the keyframes from their presented scale.
private struct LanguageUnderline: View {
  let index: Int
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    Capsule()
      .frame(width: 20, height: 2.5)
      .keyframeAnimator(initialValue: CGFloat(1), trigger: index) { [reduce] line, stretch in
        line.scaleEffect(x: reduce ? 1 : stretch, y: reduce ? 1 : 1 - (stretch - 1) * 0.16)
      } keyframes: { _ in
        CubicKeyframe(2.12, duration: 0.115)
        CubicKeyframe(0.82, duration: 0.155)
        SpringKeyframe(1, duration: 0.26, spring: .bouncy)
      }
      .offset(x: CGFloat(index - 1) * 44)
      .animation(reduce ? nil : .spring(duration: 0.46, bounce: 0.31), value: index)
  }
}

struct HeaderBar: View {
  var compact = false
  var chapters = false
  @EnvironmentObject var studio: Studio
  var body: some View {
    HStack(spacing: 8) {
      Button {
        studio.navigate(.home)
      } label: {
        Group {
          if compact {
            Image(systemName: "arrow.left")
          } else {
            Label {
              Text(studio.t("back")).translating(studio.letterPhase).lineLimit(1)
            } icon: {
              Image(systemName: "arrow.left")
            }
          }
        }.frame(minWidth: 44, minHeight: 44).accessibilityLabel(studio.t("back"))
      }
      Spacer(minLength: 0)
      LanguageStrip()
      if compact && !chapters { Spacer(minLength: 0) }
      Button {
        studio.navigate(.home)
      } label: {
        CloseMark(closing: studio.closingDetail)
      }.buttonStyle(IconPress(tilt: -14)).accessibilityLabel(studio.t("close"))
    }.font(.headline)
  }
}
private struct GridBlend: ViewModifier, Animatable {
  let layer: GridLayer
  var progress: Double
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  func body(content: Content) -> some View {
    content.opacity(layer.opacity(progress))
  }
}

// Animate only the two page containers. The actual photo, its seal and
// the side covers share the same transform and never change layer order.
private struct DetailBlend: ViewModifier, Animatable {
  let home: Bool
  let article: Bool
  var progress: Double
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  func body(content: Content) -> some View {
    let motion = ArticleReturn(progress)
    let opacity =
      article
      ? (home ? motion.homeOpacity : motion.detailOpacity) : (home ? progress : 1 - progress)
    let offset = home ? motion.homeOffset : motion.detailOffset
    content
      .offset(y: article ? offset : 0)
      .opacity(opacity)
      // The animatable progress already supplies the current frame. Don't
      // interpolate that frame again when the article branch switches on.
      .transaction { transaction in
        if article && progress < 1 { transaction.animation = nil }
      }
  }
}

// A single moving finger must release the scroll view without waiting for a
// second touch. A plain two-touch UIPan would keep the scroll view waiting.
private final class TwoFingerBackRecognizer: UIGestureRecognizer {
  private var contacts: [UITouch] = []
  private var start: [CGPoint] = []
  private var lastTime: TimeInterval = 0
  private(set) var distance = 0.0
  private(set) var speed = 0.0
  private var tracking: Bool { state == .began || state == .changed }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    guard contacts.count + touches.count <= 2 else {
      state = tracking ? .cancelled : .failed
      return
    }
    contacts.append(contentsOf: touches)
    start = contacts.map { $0.location(in: view) }
    lastTime = event.timestamp
  }
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
    guard !contacts.isEmpty else { return }
    func delta(_ i: Int) -> CGPoint {
      let point = contacts[i].location(in: view)
      return CGPoint(x: point.x - start[i].x, y: point.y - start[i].y)
    }
    let a = delta(0)
    guard contacts.count == 2 else {
      if hypot(a.x, a.y) >= 5 { state = .failed }
      return
    }
    let b = delta(1)
    let next = (a.x + b.x) / 2
    if !tracking && !TwoFingerBack.accepts(a, b) {
      if max(hypot(a.x, a.y), hypot(b.x, b.y)) >= 15 { state = .failed }
      return
    }
    let dt = event.timestamp - lastTime
    if dt > 0 {
      let blend = min(1, dt / 0.038)
      speed += ((next - distance) / dt - speed) * blend
      lastTime = event.timestamp
    }
    distance = next
    state = tracking ? .changed : .began
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
    if event.timestamp - lastTime > 0.065 { speed = 0 }
    state = tracking ? .ended : .failed
  }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
    state = tracking ? .cancelled : .failed
  }
  override func reset() {
    super.reset()
    contacts.removeAll(keepingCapacity: true)
    start.removeAll(keepingCapacity: true)
    distance = 0
    speed = 0
  }
}

// Listen at the window so mounting the incoming page cannot cancel the
// existing contacts. Keep mouse drags separate from Mac scroll events
// and leave the full-screen photo reader in control of its own gestures.
// A passive window observer never claims a touch from the article, a sheet
// or a horizontal drag. No timers are created per scroll event.
private final class VisitorMonitor: UIGestureRecognizer {
  weak var studio: Studio?
  override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
  override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    studio?.visitorTouching = true
    studio?.lastActivity = CACurrentMediaTime()
    if let studio, studio.screen == .home, !studio.settings, !studio.focusedShow, !studio.welcoming,
       studio.presenting || studio.interval > 0 { studio.resetIdle() }
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
  override func reset() {
    studio?.visitorTouching = false
    studio?.lastActivity = CACurrentMediaTime()
    super.reset()
  }
}

private struct PageInput: UIViewRepresentable {
  let studio: Studio
  let mode: PageGesture?
  let bridge: PhotoBridge
  let closeDetail: () -> Void
  let update: (PageGesture, UIGestureRecognizer.State, Double, Double) -> Void
  final class Marker: UIView, UIGestureRecognizerDelegate {
    private let monitor = VisitorMonitor()
    var input: PageInput? { didSet { monitor.studio = input?.studio } }
    private var active: PageGesture?
    private let twoFingerBack = TwoFingerBackRecognizer()
    private let edge = UIScreenEdgePanGestureRecognizer()
    private let pinch = UIPinchGestureRecognizer()
    private let pad = UIPanGestureRecognizer()
    private var pulledCard: Int?
    private var liftingPhoto = false
    private var recognizers: [UIGestureRecognizer] {
      #if targetEnvironment(macCatalyst)
        [pinch, pad]
      #else
        UIDevice.current.userInterfaceIdiom == .pad ? [pinch, edge, twoFingerBack] : [pinch, edge]
      #endif
    }
    private var width = 1.0

    override init(frame: CGRect) {
      super.init(frame: frame)
      isUserInteractionEnabled = false
      monitor.cancelsTouchesInView = false
      monitor.delaysTouchesEnded = false
      twoFingerBack.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
      edge.edges = .left
      edge.maximumNumberOfTouches = 1
      pad.allowedScrollTypesMask = .continuous
      for recognizer in recognizers {
        recognizer.delegate = self
        recognizer.addTarget(self, action: #selector(handle(_:)))
      }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      for recognizer in recognizers + [monitor] {
        recognizer.view?.removeGestureRecognizer(recognizer)
        window?.addGestureRecognizer(recognizer)
      }
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
      if g === pad {
        if event.type == .scroll { input?.studio.lastActivity = CACurrentMediaTime() }
        return event.type == .scroll
      }
      return true
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
      if g === pad { return true }  // Already limited to continuous scroll events.
      if g === twoFingerBack && (g.state == .began || g.state == .changed) { return true }
      guard let window, let mode = input?.mode, active == nil,
        window.rootViewController?.presentedViewController == nil,
        bounds.contains(touch.location(in: self))
      else { return false }
      return g === pinch ? mode.isGrid : mode == .back
    }
    func gestureRecognizer(
      _ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
      // Decide the axis before an enclosing vertical scroller can claim it.
      (g === pad || g === twoFingerBack) && (other.view as? UIScrollView)?.panGestureRecognizer === other
    }
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard let window, let mode = input?.mode, active == nil,
        window.rootViewController?.presentedViewController == nil
      else { return false }
      if g === twoFingerBack { return mode == .back }
      if g === pad {
        let d = pad.translation(in: window)
        let axis = d == .zero ? pad.velocity(in: window) : d
        let point = pad.location(in: window)
        pulledCard = nil
        liftingPhoto = false
        if mode == .back && input?.bridge.overGallery(point, in: window) == true {
          liftingPhoto = Trackpad.pullsCard(x: axis.x, y: -axis.y)
            && input?.bridge.hasLeftGallery(in: window) == true
          return liftingPhoto
        }
        if mode == .openGrid && Trackpad.pullsCard(x: axis.x, y: axis.y) {
          pulledCard = input?.bridge.flow?.card(at: point, in: window)
          return pulledCard != nil
        }
        guard Trackpad.accepts(mode, x: axis.x, y: axis.y) else { return false }
        var ancestor = window.hitTest(point, with: nil)
        while let view = ancestor {
          if view is UITextField || view is UISlider { return false }
          if let scroll = view as? UIScrollView,
            scroll.contentSize.width > scroll.bounds.width + 1 || scroll.zoomScale > 1 {
            return false
          }
          ancestor = view.superview
        }
        return true
      }
      if g === edge {
        let v = edge.velocity(in: window)
        return mode == .back && v.x > abs(v.y)
      }
      let direction = pinch.scale == 1 ? pinch.velocity : pinch.scale - 1
      return mode.isGrid && (mode == .openGrid ? direction < 0 : direction > 0)
    }
    @objc private func handle(_ g: UIGestureRecognizer) {
      if g.state == .began {
        active = input?.mode
        width = max(1, Double(bounds.width))
      }
      guard let active else { return }
      defer {
        if g.state != .began && g.state != .changed {
          self.active = nil
          pulledCard = nil
          liftingPhoto = false
        }
      }
      if g === pad {
        if liftingPhoto {
          if g.state == .ended, input?.mode == .back,
            Trackpad.opensCard(
              distance: -pad.translation(in: window).y, speed: -pad.velocity(in: window).y)
          {
            input?.closeDetail()
          }
          return
        }
        if let pulledCard {
          if g.state == .ended, input?.mode == .openGrid,
            Trackpad.opensCard(
              distance: pad.translation(in: window).y, speed: pad.velocity(in: window).y)
          {
            input?.bridge.flow?.openCard(pulledCard)
          }
          return
        }
        let x = pad.translation(in: window).x
        let v = pad.velocity(in: window).x
        if active == .openGrid {
          input?.bridge.flow?.scrollCovers(g.state, x: x, velocity: v)
        } else {
          let span = Trackpad.span(active, width: width)
          input?.update(active, g.state, min(1, max(0, x / span)), v / span)
        }
        return
      }
      // Two-finger swipes use the same horizontal return as the edge swipe and Mac.
      let distance: Double
      let velocity: Double
      if g === twoFingerBack {
        distance = twoFingerBack.distance
        velocity = twoFingerBack.speed
      } else if g === edge {
        distance = edge.translation(in: window).x
        velocity = edge.velocity(in: window).x
      } else {
        distance = pinch.scale - 1
        velocity = pinch.velocity
      }
      input?.update(active, g.state, active.progress(distance, width: width),
                    velocity / active.travel(width: width))
    }
  }
  func makeUIView(context: Context) -> Marker { Marker() }
  func updateUIView(_ uiView: Marker, context: Context) { uiView.input = self }
  static func dismantleUIView(_ uiView: Marker, coordinator: ()) { uiView.input = nil }
}

// Claim only the contact that wakes the deck. Removing hit testing in
// UIKit immediately keeps a second finger-down independent of SwiftUI's
// zoom-out and of the previous gesture's lifetime.
private struct ShowExit: UIViewRepresentable {
  let studio: Studio
  final class Surface: UIView {
    weak var owner: Studio?
    @discardableResult func leave() -> Bool {
      guard let owner, owner.focusedShow else { return false }
      isUserInteractionEnabled = false
      owner.exitExhibition()
      return true
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { leave() }
    override func accessibilityActivate() -> Bool { leave() }
    override func accessibilityPerformEscape() -> Bool { leave() }
  }
  func makeUIView(context: Context) -> Surface {
    let view = Surface()
    view.owner = studio
    view.isAccessibilityElement = true
    view.accessibilityTraits = .button
    return view
  }
  func updateUIView(_ uiView: Surface, context: Context) {
    uiView.accessibilityLabel = studio.wording("退出展览", "Exit exhibition", "Esci dalla mostra")
    uiView.isUserInteractionEnabled = studio.focusedShow
  }
}

struct LibraryRoot: View {
  @State private var brandFinished = false
  @State private var pageWidth: CGFloat = 0
  @State private var gesture: PageGesture?
  @State private var progress = 0.0
  @State private var settling: UUID?
  @StateObject private var studio: Studio
  @State private var normalTop: CGFloat = 0
  @State private var gridEntered = false
  @State private var mountedVisit: UInt64?
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduce
  init(_ book: Catalog) { _studio = StateObject(wrappedValue: Studio(book)) }
  var body: some View {
    // A grid transition belongs to the mounted grid, not the detail fade.
    // Hold the current colours through the first grid layout pass.
    let gridActive = studio.screen == .grid && (gridEntered || reduce)
    let pinch = gesture?.isGrid == true
    let gridProgress: Double = pinch ? (gesture?.gridFraction(progress) ?? 0) : (gridActive ? 1 : 0)
    let gridScale = pinch && !reduce ? gridProgress : 0
    let back = gesture == .back ? progress : 0
    let sliding = gesture == .back && !reduce
    let drift = sliding ? 1 - back : 0
    let homeVisible = studio.screen != .detail
    let visiting = !homeVisible || studio.closingDetail
    // Keep only the geometry anchor on the home screen. Mounting a hidden
    // album also starts its pager, staggered sections and image tasks.
    let guide = phase == .active && !studio.showingBrand && studio.screen == .home
      && studio.returningFrom == nil && !studio.automatic && !studio.presenting
      && !studio.welcoming && !studio.replayingShow && gesture == nil
    let visit = visiting ? studio.detailVisit : studio.detailVisit &+ 1
    // Keep a single gradient mounted across a detail transition, so the two
    // backgrounds never crossfade through a lighter or darker intermediate tint.
    let sharedDetail = studio.showsDetailGradient
    // Keep the field behind the moving photo until the album owns it.
    // On return the field fades back in with the home page.
    let showsGradient = homeVisible || studio.flying || sharedDetail
    ZStack {
      Tone.paper.ignoresSafeArea()
      // The uncoloured deck has no gradient images to load while swiping.
      HomeField()
      .opacity(showsGradient || sliding ? 1 : back)
      .animation(backdropTransition, value: showsGradient)
      .modifier(GridBlend(layer: .field, progress: gridProgress))
      if !brandFinished {
        BrandOpening(departure: studio.showingBrand ? 0 : 1)
          .transition(.identity)
          .zIndex(5).onTapGesture { revealHome() }
          #if !targetEnvironment(macCatalyst)
          .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { event in
            if PageSample.enabled, let frame = event.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
              print("OpeningKeyboard", Int(frame.height))
            }
          }
          #endif
      }
      Home(normalTop: normalTop)
        #if !targetEnvironment(macCatalyst)
          .ignoresSafeArea(
            .container, edges: UIDevice.current.userInterfaceIdiom == .phone ? [] : .top)
        #endif
        .ignoresSafeArea(.keyboard)
        .modifier(
          DetailBlend(home: true, article: studio.articleReturn, progress: homeVisible || sliding ? 1 : back)
        )
        .animation(homeTransition, value: homeVisible)
        .scaleEffect(1 - gridScale * 0.18)
        .offset(x: -36 * drift)
        .modifier(GridBlend(layer: .home, progress: gridProgress))
        .allowsHitTesting(
          studio.screen == .home && studio.returningFrom == nil && !studio.flying && gesture == nil
            && !studio.showingBrand && !studio.welcoming
        )
        .accessibilityHidden(studio.screen != .home || studio.focusedShow || studio.welcoming)
      if let programme = studio.runningOfficial {
        OfficialGallery(show: programme.first, preview: false, run: programme).id(programme)
          .zIndex(4.5).transition(.opacity)
      } else if let opening = studio.opening {
        Group {
          switch opening {
          case .greeting: ExhibitionWelcome()
          case .studio(let page): StudioOpeningView(page: page)
          case .light: LightPreludeView(plant: studio.preludePlant, preview: false)
          }
        }.zIndex(4.5).transition(.opacity)
      }
      if studio.focusedShow {
        ShowExit(studio: studio).frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea().transition(.identity).zIndex(4)
      }
      if guide && mountedVisit == nil {
        DetailPhotoGuide(visit: visit, path: studio.plant.photo(studio.leaves), immersive:studio.immersive)
          .id(visit).pageOrigin(studio.immersive)
          .allowsHitTesting(false).accessibilityHidden(true).transition(.identity)
      }
      // When the destination is known, let Core Animation present the photo
      // before constructing the album. Cold opens still need their live marker.
      if visiting && (mountedVisit == visit || !studio.bridge.usedPreparedTarget || !studio.flying || reduce) {
        PlantDetail(visit: visit, p: studio.plant)
          // The article has no text inputs. Its full-screen editors manage
          // their own keyboard, so keep the covered gallery at rest.
          .ignoresSafeArea(.keyboard)
          .id(visit)
          .pageOrigin(studio.immersive)
          .foregroundStyle(studio.detailInk)
          .background {
            // Keep the text readable over the most saturated part of the field.
            if sharedDetail && studio.darkField {
              Color.black.opacity(0.32).ignoresSafeArea()
            }
            // With gradients disabled in detail the root paper already
            // shows through. A second white layer would double the fade.
          }
          .background {
            if sliding {
              // Give the moving page its own backing so text never appears
              // superimposed on the underlying carousel during a slow swipe.
              Tone.paper.overlay {
                if sharedDetail {
                  CoverField(tracking: studio.tracking)
                    .overlay { Tone.paper.opacity(studio.paperOpacity) }
                }
              }
              .overlay(alignment: .leading) {
                LinearGradient(
                  colors: [.clear, .black.opacity(0.13)], startPoint: .leading, endPoint: .trailing
                ).frame(width: 20).offset(x: -20).opacity(drift)
              }
              .ignoresSafeArea()
            }
          }
          .modifier(
            DetailBlend(
              home: false, article: studio.closingArticle,
              progress: homeVisible ? 1 : (sliding ? 0 : back))
          )
          .offset(x: sliding ? pageWidth * back : 0)
          .accessibilityAction(.escape) { studio.navigate(.home) }
          .allowsHitTesting(!homeVisible && !studio.closingDetail && gesture == nil)
          .accessibilityHidden(homeVisible)
          .transition(.opacity).zIndex(1)
      }
      if studio.screen == .grid || studio.closingGrid || pinch {
        CatalogGrid(entered: gridEntered || pinch).pageOrigin(studio.immersive)
          .scaleEffect(pinch && !reduce ? 1.14 - gridScale * 0.14 : 1)
          .modifier(GridBlend(layer: .grid, progress: reduce && !pinch ? 1 : gridProgress))
          .task {
            guard !pinch else { return }
            // Let the first layout establish the column count before starting the wave.
            await Task.yield()
            guard !Task.isCancelled, studio.screen == .grid else { return }
            withAnimation(reduce ? nil : .linear(duration: GridLayer.duration)) {
              gridEntered = true
            }
          }
          .onDisappear { gridEntered = false }
          .allowsHitTesting((reduce || gridEntered) && !studio.closingGrid && gesture == nil)
          .accessibilityHidden(studio.closingGrid)
          .transition(reduce ? .opacity : .identity)
          .zIndex(2)
      }
    }
    .overlay {
      if studio.screen == .story {
        GeometryReader { geo in
          StudioStory(size: geo.size)
        }.pageOrigin(studio.immersive).transition(.opacity)
      }
    }
    .foregroundStyle(Tone.ink)
    .buttonStyle(TouchStyle())
    .environmentObject(studio)
    .preferredColorScheme(.light)
    #if !targetEnvironment(macCatalyst)
      .background {
        GeometryReader { area in
          Color.clear.onChange(of: area.safeAreaInsets.top, initial: true) { _, top in
            // Hiding the status bar reports zero after the button tap. Keep the last
            // normal inset so system layout cannot move the header a second time.
            if UIDevice.current.userInterfaceIdiom != .phone && !studio.hidesSystemBars && top > 0 {
              normalTop = top
            }
          }
        }
      }
    #endif
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
      if pageWidth != width && pageWidth > 0 { finishPage(false) }
      pageWidth = width
    }
    .background {
      PageInput(studio: studio, mode: pageMode, bridge: studio.bridge, closeDetail: { studio.navigate(.home) },
                update: handlePage).ignoresSafeArea()
    }
    // The opening is @Published on Studio. Pass its derived value from
    // the observing root, including the first frame before the deck plays.
    .modifier(SystemBarVisibility(studio: studio, exhibition: studio.exhibitionHidesBars))
    .onChange(of: phase, initial: true) { _, v in
      if v != .active { finishPage(false) }
      studio.setActive(v == .active)
    }
    .task(id: visiting ? visit : nil) {
      guard visiting else {
        // Retiring the album and measuring the next destination are two
        // independent layout passes. An immediate reopen uses its live marker.
        if mountedVisit != nil && !reduce {
          do { try await Task.sleep(for: .milliseconds(32)) } catch { return }
        }
        guard !Task.isCancelled else { return }
        mountedVisit = nil
        return
      }
      guard studio.bridge.usedPreparedTarget, studio.flying, !reduce else {
        mountedVisit = visit
        return
      }
      do { try await Task.sleep(for:.milliseconds(24)) } catch { return }
      guard !Task.isCancelled, studio.screen == .detail, studio.detailVisit == visit else { return }
      withAnimation(.easeOut(duration:0.22)) { mountedVisit = visit }
    }
    .onDisappear { finishPage(false); studio.setActive(false) }
    .task {
      if PageSample.enabled { print("TatataAboutVersion", Release.versionName, Release.buildNumber, Release.history.first?.current == true) }
      if studio.showingBrand {
        let clock = ContinuousClock()
        let start = clock.now
        let reveal = start.advanced(by: .milliseconds(reduce ? 330 : 810))
        do {
          // Keep the entire opening independent of UIKit text services.
          if PageSample.enabled { print("OpeningBegin", CACurrentMediaTime()) }
          try await clock.sleep(until: reveal)
          try Task.checkCancellation()
        } catch { return }
        if PageSample.enabled {
          let elapsed = start.duration(to: clock.now).components
          print("OpeningHomeMS", elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000)
        }
        revealHome()
      }
      let env = ProcessInfo.processInfo.environment
      if env["TATATA_FLICK"] == "1" || env["TATATA_RETURN_REPLAY"] == "1" {
        Task { @MainActor in await studio.measureReturns() }
      } else if ProcessInfo.processInfo.environment["TATATA_GALLERY_REPLAY"] == "1" {
        Task { @MainActor in await measureGallery(studio) }
      } else if PageSample.exhibit {
        Task { @MainActor in await studio.measureExhibit() }
      } else if PanelPaper.Surface.logTiming && ProcessInfo.processInfo.environment["TATATA_MENU_SEQUENCE"] == "1" {
        await studio.measureMenuSequence()
      }
    }
  }
  private var pageMode: PageGesture? {
    guard gesture == nil, !studio.focusedShow, !studio.flying, !studio.showingBrand, !studio.settings,
      studio.returningFrom == nil, phase == .active else { return nil }
    switch studio.screen {
    case .home:
      #if targetEnvironment(macCatalyst)
        return .openGrid
      #else
        // Only the grid-to-home spread remains on a touch screen.
        return nil
      #endif
    case .grid: return !studio.comparison.active && (gridEntered || reduce) ? .closeGrid : nil
    case .detail: return .back
    case .story: return nil
    }
  }
  private func handlePage(
    _ kind: PageGesture, _ state: UIGestureRecognizer.State, _ value: Double, _ speed: Double
  ) {
    guard settling == nil else { return }
    if state == .began {
      guard kind == pageMode else { return }
      studio.beginInteraction()
      gesture = kind
    }
    guard gesture == kind else { return }
    if state == .began || state == .changed {
      if kind != .openGrid { studio.bridge.flow?.scrubReturn(value) }
      progress = value
      return
    }
    let commit = state == .ended && kind.commits(value, speed: speed, width: pageWidth)
    if kind != .openGrid && commit { studio.bridge.flow?.resumeReturn() }
    let target: Double = commit ? 1 : 0
    let token = UUID()
    settling = token
    let remaining = abs(target - progress)
    let path = PhotoTravel.Curve(reduce ? 0.12 : 0.14 + 0.21 * remaining, 0.22, 0.78, 0.26,
                                 tail: kind == .back && commit && !reduce ? 0.08 * remaining : 0)
    let duration = path.duration
    withAnimation(.timingCurve(path.x1, path.y1, path.x2, 1, duration: duration)) {
      progress = target
    } completion: {
      if token == settling { finishPage(commit) }
    }
    // A tile loading or an interrupted child animation can keep SwiftUI's
    // transaction open. Don't leave both pages locked to new gestures.
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(duration + 0.08))
      if token == settling { finishPage(commit) }
    }
  }
  private func finishPage(_ commit: Bool) {
    guard let gesture else { return }
    var cleanup = Transaction(animation: nil)
    cleanup.disablesAnimations = true
    withTransaction(cleanup) {
      if commit {
        gridEntered = gesture == .openGrid
        studio.completeInteraction(gesture == .openGrid ? .grid : .home)
      } else {
        if gesture != .openGrid { studio.bridge.flow?.resumeReturn(cancelled:true) }
        if gesture == .closeGrid { gridEntered = true }
        studio.resetIdle()
      }
      self.gesture = nil
      progress = 0
      settling = nil
    }
  }
  private var backdropTransition: Animation {
    if !reduce && (studio.screen == .detail || studio.closingDetail) {
      return .easeInOut(duration: DetailFade.duration(opening: studio.screen == .detail))
    }
    return homeTransition
  }
  private var homeTransition: Animation {
    if reduce { return .easeOut(duration: 0.12) }
    if studio.closingArticle { return .linear(duration: PhotoTravel.returnDuration) }
    return studio.screen == .home ? .smooth(duration: 0.28).delay(0.13) : .easeOut(duration: 0.17)
  }
  private func revealHome() {
    guard studio.showingBrand else { return }
    withAnimation(.linear(duration: reduce ? 0.17 : StudioPose.fade), completionCriteria: .removed) {
      studio.showingBrand = false
    } completion: {
      brandFinished = true
    }
    studio.resetIdle()
  }
}
private struct HomeField: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    ZStack {
      if studio.leafGradient {
        CoverField(tracking: studio.tracking)
          .overlay { Tone.paper.opacity(studio.paperOpacity) }
          .compositingGroup()
          .transition(.opacity)
      }
    }
      .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
      .animation(reduce ? nil : .easeInOut(duration: 0.42), value: studio.leafGradient)
  }
}

// Keep both fields mounted. While the same pair is on screen, only change
// the upper layer's opacity. Paper is applied once by the parent.
private struct CoverField: UIViewRepresentable {
  @EnvironmentObject var studio: Studio
  @ObservedObject var tracking: CoverTracking

  final class Pair: UIView {
    let base = CardWash.Surface(frame: .zero)
    let top = CardWash.Surface(frame: .zero)
    private var keys: [(Int, Int)?] = [nil, nil]
    private var direct = false

    override init(frame: CGRect) {
      super.init(frame: frame)
      for field in [base, top] {
        field.frame = bounds
        field.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(field)
      }
      top.alpha = 0
    }
    required init?(coder: NSCoder) { fatalError("Use init(frame:)") }

    func display(_ studio: Studio, sample: CoverSample?) {
      let interactive = sample != nil || studio.closingGrid
      func bind(_ field: CardWash.Surface, slot: Int, index: Int) {
        let variant = studio.layouts[index]
        if let key = keys[slot], key == (index, variant), direct == interactive { return }
        field.configure(studio.plants[index], leaves: nil, variant: variant, interactive: interactive)
        keys[slot] = (index, variant)
      }
      bind(base, slot: 0, index: sample?.left ?? studio.index)
      if let sample { bind(top, slot: 1, index: sample.right) }
      direct = interactive
      UIView.performWithoutAnimation { top.alpha = CGFloat(sample?.fraction ?? 0) }
    }
  }
  func makeUIView(context: Context) -> Pair { Pair(frame: .zero) }
  func updateUIView(_ view: Pair, context: Context) {
    view.display(studio, sample: studio.leafGradient ? tracking.sample : nil)
  }
}

private struct FollowTitle: ViewModifier {
  @ObservedObject var tracking: CoverTracking
  @Environment(\.accessibilityReduceMotion) var reduce
  func body(content: Content) -> some View {
    let offset = reduce ? 0 : (tracking.sample?.displacement ?? 0)
    // Taper the outgoing title as it approaches the midpoint. A timed
    // transition here would leave old titles behind on a fast flick.
    content.offset(x: 30 * offset).opacity(1 - 2.2 * offset * offset)
  }
}

private struct CoverTicks: View {
  @ObservedObject var tracking: CoverTracking
  let index: Int
  let count: Int
  var body: some View {
    // Static ticks stay in the backing layer. Only the two moving
    // highlights need new paths while the deck is gliding.
    let sample = tracking.sample
    TickBed(count: count).equatable()
      .overlay {
        Canvas { context, size in
          let pitch = size.width / CGFloat(max(1, count))
          func mark(_ i: Int, _ strength: Double) {
            guard strength > 0 else { return }
            let w = 2 + 2 * strength
            let h = 10 + 15 * strength
            let rect = CGRect(x: pitch * (CGFloat(i) + 0.5) - w / 2,
                              y: (size.height - h) / 2, width: w, height: h)
            context.opacity = strength
            context.fill(Path(roundedRect: rect, cornerRadius: w / 2), with: .foreground)
          }
          if let sample {
            mark(sample.left, 1 - sample.fraction)
            mark(sample.right, sample.fraction)
          } else {
            mark(index, 1)
          }
        }
      }
  }
}

private struct TickBed: View, Equatable {
  let count: Int
  var body: some View {
    Canvas { context, size in
      let pitch = size.width / CGFloat(max(1, count))
      var path = Path()
      for i in 0..<count {
        let rect = CGRect(x: pitch * (CGFloat(i) + 0.5) - 1, y: size.height / 2 - 5,
                          width: 2, height: 10)
        path.addRoundedRect(in: rect, cornerSize: CGSize(width: 1, height: 1))
      }
      context.opacity = 0.35
      context.fill(path, with: .foreground)
    }
  }
}

private enum FullscreenPlacement {
  @MainActor static var inSettings: Bool {
    #if targetEnvironment(macCatalyst)
      return false
    #else
      return UIDevice.current.userInterfaceIdiom == .phone
    #endif
  }
}

// Keep system UI updates outside the page tree. A fullscreen tap does
// not change the phone's content proposal or the menu's anchor.
private struct SystemBarVisibility: ViewModifier {
  let studio: Studio
  let exhibition: Bool
  func body(content: Content) -> some View {
    let hidden = exhibition || studio.immersive
    content.statusBarHidden(hidden)
      .persistentSystemOverlays(hidden ? .hidden : .automatic)
  }
}

private struct HomeTitlePosition: ViewModifier {
  let studio: Studio
  let size: CGSize
  let normalTop: CGFloat
  let movement: Animation?
  func body(content: Content) -> some View {
    let title = content
      .background { if PanelPaper.Surface.logTiming { MenuRowMarker(studio: studio, title: true) } }
    let top = PageHeader(size).inset
    if FullscreenPlacement.inSettings {
      // Use the display link even for the short six-point translation.
      // Keep fractional positions through the projection until compositing.
      let phase = studio.travel[.fullscreen]?.fraction ?? (studio.immersive ? 1 : 0)
      let y = normalTop + phase * (top - normalTop)
      title.projectionEffect(ProjectionTransform(CGAffineTransform(translationX: 0, y: y)))
    } else {
      title.offset(y: studio.immersive ? top : normalTop)
        .animation(movement, value: studio.immersive)
    }
  }
}

private struct HomeCardScale: ViewModifier {
  let studio: Studio
  let movement: Animation?
  func body(content: Content) -> some View {
    if FullscreenPlacement.inSettings {
      let phase = studio.travel[.fullscreen]?.fraction ?? (studio.immersive ? 1 : 0)
      content.scaleEffect(movement == nil ? 1 : 1 + 0.035 * phase)
    } else {
      content.scaleEffect(studio.immersive && movement != nil ? 1.035 : 1)
        .animation(movement, value: studio.immersive)
    }
  }
}

private struct HomeContrast: ViewModifier {
  @EnvironmentObject private var studio: Studio
  func body(content: Content) -> some View {
    // Tint only the monochrome artwork. Changing the foreground style on
    // the whole home view would re-resolve the deck and every text layout.
    content.foregroundStyle(.white).colorMultiply(studio.homeInk)
  }
}

private struct ModeBacking: ViewModifier {
  @EnvironmentObject private var studio: Studio
  func body(content: Content) -> some View {
    content.background(Tone.paper.opacity(studio.darkField ? 0.94 : 0), in: Capsule())
  }
}

// Toggling the card tint only changes the deck, not the surrounding layout.
private struct GalleryDeck: View {
  let horizontal: Bool
  @EnvironmentObject private var studio: Studio
  var body: some View {
    Flow(studio: studio, page: studio.screen, horizontal: horizontal,
         cardField: studio.usesCardField ? studio.cardPaperOpacity : nil)
  }
}

// Keep each text layout mounted. A single phase drives all three fades
// while the deck moves. Update strings only at the zero-opacity crossing.
private struct ShowLine: ViewModifier {
  @ObservedObject var line: CoverSelection
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    content.opacity(1 - abs(line.phase))
      .offset(y: reduce ? 0 : line.phase * (line.phase < 0 ? 7 : 12))
  }
}

private struct ExhibitionMessage: View {
  @EnvironmentObject private var studio: Studio
  @ObservedObject var selection: CoverSelection
  let large: Bool
  var body: some View {
    let plant = studio.plants[selection.index]
    let style = studio.exhibitOptions.label
    let theme = studio.exhibitFrom.theme
    let brief = style == .original && theme?.sample(plant.sku) == nil
    let line = style.caption(for: plant, theme: theme, leaves: selection.leaves, language: studio.lang)
    Text(verbatim: line ?? "")
      .translating(studio.homeLetterPhase)
      .lineLimit(brief ? 2 : 3).minimumScaleFactor(0.68)
      .multilineTextAlignment(.center)
      .font(Tone.title(brief ? (large ? 26 : 20) : (large ? 18 : 15))).modifier(HomeContrast())
      .padding(.horizontal, brief ? 22 : 14)
      .accessibilityHidden(line == nil)
      .modifier(ShowLine(line: selection))
  }
}

private struct ShowChrome: ViewModifier {
  @EnvironmentObject private var studio: Studio
  private var focus: Bool { studio.focusedShow }
  let direction: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    content.opacity(focus ? 0 : 1)
      .offset(y: focus && !reduce ? direction * 14 : 0)
      .animation(reduce ? .linear(duration: 0.16) : .timingCurve(0.22,0.68,0.24,1,duration: focus ? 0.39 : 0.5), value: focus)
  }
}

private struct CoverSeries: View {
  @EnvironmentObject private var studio: Studio
  @ObservedObject var selection: CoverSelection
  let wide: Bool
  var body: some View {
    let p = studio.plants[selection.index]
    let theme = studio.focusedShow ? studio.exhibitFrom.theme : nil
    let series = studio.lang == "it" ? studio.t("series") + " " + p.collection : p.collection + " " + studio.t("series")
    Text(verbatim: (theme.map { studio.text($0.exhibitionTitle) } ?? series).uppercased() + "  ·  " + p.sku)
    .translating(studio.homeLetterPhase).tracking(wide ? 2 : 1).font(
      .system(size: wide ? 12 : 10, weight: .semibold)
    ).opacity(0.78)
    .lineLimit(1).minimumScaleFactor(0.6)
    .modifier(ShowLine(line: selection))
  }
}

private struct CoverCaption: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @ObservedObject var selection: CoverSelection
  let wide: Bool
  let width: CGFloat
  var body: some View {
    HStack(spacing: wide ? 22 : 8) {
      GalleryArrow(next: false, wide: wide).opacity(studio.focusedShow ? 0 : 1).animation(.easeOut(duration: 0.3), value: studio.focusedShow)
      // A new name may need two lines. Keep its measurement local so
      // crossing a slot cannot invalidate the surrounding deck and menu.
      Color.clear.frame(maxWidth: .infinity).frame(height: wide ? 88 : 78)
        .overlay {
          VStack(spacing: 9) {
            let p = studio.plants[selection.index]
            CoverSeries(selection: studio.focusedShow ? studio.showSeries : selection, wide: wide)
            // Long cultivars need two true line boxes. The text renderer can
            // otherwise draw beyond the fixed slot into the button below.
            let name = p.copy(studio.lang).name
            let size = min(46, width * (wide ? 0.048 : 0.041) + 8)
            ViewThatFits(in: .horizontal) {
              Text(name).translating(studio.homeLetterPhase)
                .font(Tone.title(size)).lineLimit(1).fixedSize()
              Text(name).translating(studio.homeLetterPhase)
                .font(Tone.title(min(size, wide ? 26 : 22)))
                .lineLimit(2).minimumScaleFactor(0.58)
            }
            .tracking(-0.7).multilineTextAlignment(.center)
            .frame(height: wide ? 64 : 56)
            .modifier(ShowLine(line: selection))
          }.frame(maxWidth: .infinity)
            .modifier(HomeContrast())
            .modifier(FollowTitle(tracking: studio.tracking))
            // Keep the text subtree mounted across slot boundaries. FollowTitle
            // supplies the interactive fade without a second insertion/removal.
            .contentTransition(studio.tracking.sample == nil ? .opacity : .identity)
        }
      GalleryArrow(next: true, wide: wide).opacity(studio.focusedShow ? 0 : 1).animation(.easeOut(duration: 0.3), value: studio.focusedShow)
    }.animation(
      reduce || studio.focusedShow || studio.tracking.sample != nil ? nil : .smooth(duration: 0.27),
      value: selection.index
    )
    .frame(maxWidth: min(820, max(620, width * 0.58))).padding(.horizontal, 14)
  }
}

private struct CoverProgress: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @ObservedObject var selection: CoverSelection
  let numbered: Bool
  var body: some View {
      HStack(spacing: 6) {
        if numbered {
          Text("00").monospacedDigit().hidden().overlay {
            Text(String(format: "%02d", selection.index + 1)).monospacedDigit()
              // Ticks already interpolate continuously while tracking.
              .contentTransition(studio.tracking.sample == nil
                ? .numericText(value: Double(selection.index)) : .identity)
          }
        }
        GeometryReader { proxy in
          CoverTicks(tracking: studio.tracking, index: selection.index, count: studio.plants.count)
            .contentShape(Rectangle()).gesture(
              DragGesture(minimumDistance: 0).onChanged { value in
                let i = Int(
                  value.location.x / max(1, proxy.size.width) * CGFloat(studio.plants.count))
                studio.choose(max(0, min(i, studio.plants.count - 1)))
              }
            ).accessibilityHidden(true)
        }.frame(maxWidth: 330, maxHeight: 46)
        if numbered { Text("\(studio.plants.count)").monospacedDigit() }
      }.font(.subheadline)
      .modifier(HomeContrast())
      .animation(
        reduce || studio.tracking.sample != nil ? nil : .spring(duration: 0.34, bounce: 0.14),
        value: selection.index)
  }
}

private struct ShowZoom: ViewModifier {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    let focus = studio.focusedShow
    content
          .scaleEffect(focus && !reduce ? 1.055 : 1)
          .animation(reduce ? nil : .timingCurve(0.24,0.05,0.18,1,duration: focus ? 1.48 : 0.48), value: focus)
  }
}

private struct ShowChannels: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var revealCodes = false
  let size: CGSize
  let pad, footer: CGFloat
  var body: some View {
    let focus = studio.focusedShow
          ZStack {
            if focus && revealCodes && !studio.exhibitOptions.exhibitionCodes.isEmpty {
              ExhibitionCodes(codes: studio.exhibitOptions.exhibitionCodes, lang: studio.lang, phase: studio.homeLetterPhase,
                              size: size, margin: pad, footer: footer).equatable()
                .transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 8)))
            }
          }.allowsHitTesting(false)
            .task(id: focus) {
              guard focus else { revealCodes = false; return }
              // Mount the channel tiles after the deck starts moving.
              if !reduce { try? await Task.sleep(for: .milliseconds(210)) }
              guard !Task.isCancelled else { return }
              withAnimation(.easeInOut(duration: reduce ? 0.15 : 0.38)) { revealCodes = true }
            }
            .animation(reduce ? .linear(duration: 0.15) : .easeInOut(duration: 0.38), value: focus)
  }
}

private struct ShowCaptionGroup: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  let horizontal, large: Bool
  let w, h: CGFloat
  var body: some View {
    let focus = studio.focusedShow
          VStack(spacing: 0) {
            CoverCaption(selection: focus ? studio.showTitle : studio.selection, wide: large, width: horizontal ? w / 2 : w)
              .padding(.top, horizontal ? 0 : min(52, max(18, h * 0.046)))
              .modifier(Lift(visible: !studio.showingBrand, delay: 0.31))
            Button {
              studio.navigate(.detail)
            } label: {
              HStack(spacing: 16) {
                Text(studio.t("view")).translating(studio.homeLetterPhase).lineLimit(1)
                Image(systemName: "plus")
              }
              .foregroundStyle(Tone.ink)
              .font(.system(size: large ? 19 : 16, weight: .semibold))
              .padding(.horizontal, 30).frame(minHeight: large ? 56 : 48).background(
                Tone.gold, in: Capsule())
            }.opacity(focus ? 0 : 1)
              .offset(y: focus && !reduce ? 9 : 0)
              .frame(maxWidth: .infinity)
              .overlay {
                ExhibitionMessage(selection: studio.showMessage, large: large)
                  .opacity(focus ? 1 : 0).accessibilityHidden(!focus).allowsHitTesting(false)
                  .animation(.easeInOut(duration: 0.28).delay(focus && !reduce ? 0.15 : 0), value: focus)
              }
              .animation(.easeInOut(duration: reduce ? 0.16 : 0.32), value: focus)
              .padding(.top, h > 650 ? 22 : 14)
              .modifier(Lift(visible: !studio.showingBrand, delay: 0.38))
          }
  }
}

struct Home: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  let normalTop: CGFloat
  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let h = geo.size.height
      let reservedTop = normalTop > 0 && !studio.immersive ? normalTop : 0
      let layout = GalleryLayout(width: w, height: h - reservedTop)
      let wide = w > 690
      let large = wide && !layout.horizontal
      let pad = min(56, max(12, w * 0.038))
      let headerPad = layout.headerMargin(phone: FullscreenPlacement.inSettings)
      let movement: Animation? = reduce ? nil : .smooth(duration: 0.38)
      let axis =
        layout.horizontal
        ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
      VStack(spacing: 0) {
        Color.clear.frame(height: layout.header + reservedTop)
        Spacer(minLength: layout.horizontal ? 0 : 6)
        axis {
          GalleryDeck(horizontal: layout.horizontal)
            .frame(maxWidth: .infinity).frame(
            height: layout.cardHeight
          )
          .modifier(HomeCardScale(studio: studio, movement: movement))
          .modifier(ShowZoom())
          .padding(.vertical, layout.horizontal ? 21 : 0)
          .frame(width: layout.horizontal ? w * 0.5 : nil)
          ShowCaptionGroup(horizontal: layout.horizontal, large: large, w: w, h: h)
        }
        Spacer(minLength: layout.horizontal ? 0 : 8)
        bottom(wide: wide, width: w - 2 * pad, stacked: layout.narrow)
          .padding(.horizontal, pad).frame(height: layout.footer)
          .modifier(Lift(visible: !studio.showingBrand, delay: 0.46))
          .modifier(ShowChrome(direction: 1))
      }.frame(width: w, height: h)
        .animation(movement, value: reservedTop)
        .overlay(alignment: .top) {
          VStack(spacing: 0) {
            top(wide: wide, width: w).frame(height: layout.titleRow ? 54 : layout.header)
            if layout.titleRow {
              Text(studio.t("title")).translating(studio.homeLetterPhase)
                .font(Tone.title(24)).lineLimit(1).minimumScaleFactor(0.75).frame(height: 38)
                .modifier(HomeContrast())
            }
          }.padding(.horizontal, headerPad)
            .modifier(HomeTitlePosition(studio: studio, size: geo.size, normalTop: normalTop,
                                        movement: movement))
            .modifier(Lift(visible: !studio.showingBrand, delay: 0.22))
            .modifier(ShowChrome(direction: -1))
        }
        .overlay(alignment: .bottom) {
          ShowChannels(size: geo.size, pad: pad, footer: layout.footer)
        }
        .overlay(alignment: .topTrailing) {
          SettingsOverlay(wide: wide, pad: headerPad, width: w, height: h, normalTop: normalTop)
        }
    }
  }
  func top(wide: Bool, width: CGFloat) -> some View {
    let tiny = width < 360
    let size = min(27, max(15, (width - 560) / 10.8))
    return ZStack {
      if wide {
        Text(studio.t("title")).translating(studio.homeLetterPhase).font(Tone.title(size))
          .lineLimit(1)
          .minimumScaleFactor(0.7).padding(
            .horizontal, 254)
          .modifier(HomeContrast())
      }
      HStack(spacing: wide ? 6 : (tiny ? 0 : 3)) {
        Button { studio.openStory() } label: {
          StoryMark()
            .frame(width: wide ? min(140, width * 0.145) : (tiny ? 62 : 82), height: 44)
            .modifier(HomeContrast())
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
          .accessibilityLabel(studio.wording("Tatata 品牌故事与工作室", "Tatata studio story", "Storia di Tatata Studio"))
        Spacer(minLength: 0)
        LanguageStrip().modifier(HomeContrast())
        Divider().frame(height: 20)
        SettingsToggle()
        if !FullscreenPlacement.inSettings { FullscreenButton(inPanel: false) }
      }.font(.title3)
    }
  }
  func bottom(wide: Bool, width: CGFloat, stacked: Bool) -> some View {
    let labelled = width >= 1010
    let compact = width < 795
    let side: CGFloat = labelled ? 406 : (compact ? 166 : 288)
    let numbered = stacked || wide || width > 500
    let grid =
      Button {
        studio.navigate(.grid)
      } label: {
        HStack {
          Image(systemName: "square.grid.2x2")
          if labelled {
            Text(studio.t("grid")).translating(studio.homeLetterPhase).lineLimit(1)
              .minimumScaleFactor(0.75)
          }
        }.frame(minWidth: 44, minHeight: 44)
      }.modifier(HomeContrast()).accessibilityLabel(studio.t("grid"))
    let site =
      Link(destination: URL(string: "https://tatatastudio.com/")!) {
        HStack {
          if width >= 865 { Text("tatatastudio.com") }
          Image(systemName: "arrow.up.right")
        }.frame(minWidth: 44, minHeight: 44)
      }.modifier(HomeContrast())
    let progress = CoverProgress(selection: studio.progressSelection, numbered: numbered)
    let mode = ModeSwitch(compact: stacked ? width < 330 : compact)
      .modifier(ModeBacking())
    return Group {
      if stacked {
        VStack(spacing: 0) {
          progress.frame(maxWidth: 294, maxHeight: 44)
          HStack(spacing: 0) {
            grid
            Spacer(minLength: 0)
            mode
            Spacer(minLength: 0)
            site
          }
        }
      } else {
        HStack(spacing: 8) {
          HStack(spacing: labelled ? 16 : 10) {
            grid
            mode
          }.frame(width: side, alignment: .leading)
          Spacer(minLength: 0)
          progress
          Spacer(minLength: 0)
          site.frame(width: side, alignment: .trailing)
        }
      }
    }.font(.headline)
  }
}
// A tapered shaft and two swept tips, mirrored around the same optical centre.
private struct ArrowMark: Shape {
  func path(in rect: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: 9.5))
    p.addLine(to: CGPoint(x: 33.6, y: 9.0))
    p.addQuadCurve(to: CGPoint(x: 25.7, y: 0.9), control: CGPoint(x: 28.5, y: 5.7))
    p.addLine(to: CGPoint(x: 26.9, y: 0))
    p.addQuadCurve(to: CGPoint(x: 39.5, y: 9.5), control: CGPoint(x: 32, y: 6.4))
    p.addLine(to: CGPoint(x: 39.5, y: 10.5))
    p.addQuadCurve(to: CGPoint(x: 26.9, y: 20), control: CGPoint(x: 32, y: 13.6))
    p.addLine(to: CGPoint(x: 25.7, y: 19.1))
    p.addQuadCurve(to: CGPoint(x: 33.6, y: 11), control: CGPoint(x: 28.5, y: 14.3))
    p.addLine(to: CGPoint(x: 0, y: 10.5))
    p.closeSubpath()
    return p.applying(CGAffineTransform(scaleX: rect.width / 40, y: rect.height / 20))
  }
}

private struct GalleryArrow: View {
  let next: Bool
  let wide: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var pulse = 0
  @State private var hovering = false

  private func advance() {
    // Keep shortcuts registered during the sheet transition. Rebuilding the
    // command set on every tap competes with the first animation frame.
    guard !studio.settings else { return }
    if !reduce { pulse &+= 1 }
    studio.choose(studio.index + (next ? 1 : -1))
  }

  var body: some View {
    let sign: CGFloat = next ? 1 : -1
    let size: CGFloat = wide ? 54 : 44
    Button(action: advance) {
      ArrowMark().fill(studio.homeInk)
        .frame(width: wide ? 38 : 30, height: wide ? 19 : 16)
        .scaleEffect(x: sign, y: 1)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: pulse) { arrow, travel in
          arrow.scaleEffect(x: 1 + travel * 0.17, y: 1 - travel * 0.055)
            .offset(x: sign * travel * 6)
        } keyframes: { _ in
          CubicKeyframe(1, duration: 0.13)
          CubicKeyframe(-0.2, duration: 0.17)
          SpringKeyframe(0, duration: 0.24, spring: .snappy)
        }
        .offset(x: hovering && !reduce ? sign * 2.5 : 0)
        .animation(reduce ? nil : .spring(duration: 0.28, bounce: 0.18), value: hovering)
        .frame(width: size, height: size)
        .contentShape(Rectangle())
    }
    .buttonStyle(ArrowPress(direction: sign))
    .onHover { hovering = $0 }
    .accessibilityLabel(studio.t(next ? "next" : "prev"))
    .keyboardShortcut(
      studio.screen == .home && !studio.flying && studio.returningFrom == nil
        && !studio.showingBrand && studio.runningOfficial == nil
        ? KeyboardShortcut(next ? .rightArrow : .leftArrow, modifiers: []) : nil)
  }
}

private struct ArrowPress: ButtonStyle {
  let direction: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduce
  func makeBody(configuration: Configuration) -> some View {
    let down = configuration.isPressed
    return configuration.label
      .scaleEffect(x: down && !reduce ? 0.84 : 1, y: 1)
      .offset(x: down && !reduce ? -3 * direction : 0)
      .opacity(down ? 0.72 : 1)
      .animation(reduce ? nil : .smooth(duration: down ? 0.10 : 0.15), value: down)
      .contentShape(Rectangle())
  }
}

private struct FullscreenButton: View {
  let inPanel: Bool
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let key = studio.immersive ? "exit" : "full"
    let title = inPanel ? studio.menuCopy.t(key) : studio.t(key)
    Button {
      studio.immersive.toggle()
      studio.resetIdle()
    } label: {
      HStack(spacing: 8) {
        if inPanel {
          // Reserve the larger label in every language. Neither the icon
          // nor the rows below move when the two strings have different widths.
          ZStack(alignment: .leading) {
            Text(studio.menuCopy.t("full")).opacity(studio.immersive ? 0 : 1)
            Text(studio.menuCopy.t("exit")).opacity(studio.immersive ? 1 : 0)
          }
          .animation(reduce ? nil : .easeInOut(duration: 0.22), value: studio.immersive)
          .accessibilityHidden(true)
          Spacer(minLength: 4)
        }
        FullscreenGlyph(active: studio.immersive, ink: inPanel ? Tone.ink : studio.homeInk)
      }.contentShape(Rectangle())
    }.buttonStyle(FullscreenPress())
      .accessibilityLabel(title)
  }
}

private struct SettingsToggle: View {
  @EnvironmentObject private var studio: Studio
  var body: some View {
    Button {
      studio.menu(!studio.settings)
    } label: {
      SettingsGlyph(open: studio.settings, ink: studio.homeInk)
    }
    .accessibilityLabel(studio.t("display"))
    .accessibilityAddTraits(studio.settings ? .isSelected : [])
  }
}

// A transparent SwiftUI fill can be elided between two UIKit subtrees.
// Keep the same view below the menu even when a hidden album is mounted.
// Only its background colour changes, never the view's opacity or position.
private struct MenuShade: UIViewRepresentable {
  let open: Bool
  let reduce: Bool
  final class Shade: UIView {
    var visible = false
  }
  func makeUIView(context: Context) -> Shade {
    let view = Shade()
    view.isUserInteractionEnabled = false
    view.isOpaque = false
    view.backgroundColor = UIColor(Tone.ink).withAlphaComponent(0)
    return view
  }
  func updateUIView(_ view: Shade, context: Context) {
    guard view.visible != open else { return }
    view.visible = open
    let colour = UIColor(Tone.ink).withAlphaComponent(open ? 0.085 : 0)
    let duration = reduce ? 0.13 : (open ? PanelStage.opening : PanelStage.closing)
    UIView.animate(withDuration: view.window == nil ? 0 : duration, delay: 0,
                   options: [.allowUserInteraction, .beginFromCurrentState,
                             reduce ? .curveEaseOut : .curveLinear]) {
      view.backgroundColor = colour
    }
  }
}

private struct SettingsOverlay: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  let wide: Bool
  let pad, width, height, normalTop: CGFloat
  var body: some View {
    let open = studio.settings && studio.screen == .home
    ZStack(alignment: .topTrailing) {
      let trailing = pad + (wide && !FullscreenPlacement.inSettings ? 50 : 0)
      let available = width - trailing - 12
      let panelWidth = min(350, max(200, available))
      let top: CGFloat =
        width < 510 || height < 510
        ? 56 : (height > 700 ? 78 : 58) + (studio.immersive
          ? PageHeader(CGSize(width: width, height: height)).inset : normalTop)
      MenuShade(open: open, reduce: reduce)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea().contentShape(Rectangle())
        .onTapGesture { studio.menu(false) }
        .accessibilityHidden(true)
      // Keep exactly one form mounted, even on a short phone in landscape.
      SettingsPanel()
        .geometryGroup()
        .frame(width: panelWidth)
        .frame(maxHeight: max(100, height - top - 12), alignment: .top)
        .padding(.trailing, max(8, min(trailing, width - panelWidth - 8))).padding(.top, top)
        .accessibilityAction(.escape) { studio.menu(false) }
    }
    // Language selection and the 270 ms home glyph fade can arrive in
    // separate transactions. Neither should interpolate the menu row heights.
    .transaction(value: studio.lang) { $0.animation = nil }
    .transaction(value: studio.selectedLanguage) { $0.animation = nil }
    .transaction { transaction in
      if studio.selectedLanguage != studio.lang { transaction.animation = nil }
    }
    .allowsHitTesting(open)
    .accessibilityHidden(!open)
    .sheet(isPresented: $studio.browsingShows, onDismiss: { studio.showsDismissed(reduce: reduce) }) {
      ExhibitionShelf(defaults: studio.showDefaults).environmentObject(studio)
    }
    .sheet(isPresented: $studio.editingShow) {
      ShowEditor(initial: studio.showDraft).environmentObject(studio)
    }
    .sheet(isPresented: $studio.browsingThemes, onDismiss: { studio.themesDismissed(reduce: reduce) }) {
      ThemeGallery(initial: studio.exhibitFrom.theme ?? .spots).environmentObject(studio)
    }
    .fullScreenCover(isPresented: $studio.previewingStudio) {
      StudioAlbumReader().environmentObject(studio)
    }
    .fullScreenCover(isPresented: $studio.browsingTickets) {
      TicketShelf().environmentObject(studio)
    }
    .fullScreenCover(isPresented: $studio.browsingOfficial, onDismiss: { studio.officialDismissed() }) {
      OfficialGallery(show: studio.idleOfficial?.first ?? .first, preview: true, editSeries: studio.idleOfficial?.isSeries == true).environmentObject(studio)
    }
    .fullScreenCover(isPresented: $studio.editingLabels) {
      ExhibitionLabelReader(order: studio.exhibitionOrder, theme: studio.exhibitFrom.theme,
                            options: studio.exhibitOptions, leaves: studio.leaves).environmentObject(studio)
    }
    .fullScreenCover(isPresented: $studio.previewingLight) {
      LightPreludeView(plant: studio.preludePlant, preview: true).environmentObject(studio)
    }
  }
}

// A switch publishes to Studio, but only the groups whose displayed
// values changed need a new root. System traits still reach the child
// controllers and observable subviews such as the tilt preview stay live.
private enum MenuInputs: Equatable {
  case fixed
  case flag(Bool)
  case schedule(ExhibitionSource, Set<String>, SavedComparisons, Bool, OfficialRun?)
  case gradient(Int, Int, Bool, Double)
  case colors(Double, Bool, Bool)
  case cardLevels(Double, Bool)
  case strength(TiltStrength)

  @MainActor init(_ stage: PanelStage, _ studio: Studio) {
    switch stage {
    case .paper, .title, .footer: self = .fixed
    case .fullscreen: self = .fixed // FullscreenButton observes its own flag.
    case .exhibition: self = .fixed // ExhibitionSwitch observes the live timing.
    case .schedule:
      self = .schedule(studio.exhibitFrom, studio.saved, studio.comparisonLibrary, studio.leaves, studio.idleOfficial)
    case .gradient:
      self = .gradient(studio.index, studio.layouts[studio.index], studio.leafGradient,
                       studio.leafGradient ? studio.paperOpacity : 0)
    case .colors:
      self = .colors(studio.levels.background, studio.gradientDetail, studio.gradientCards)
    case .cardLevels: self = .cardLevels(studio.levels.card, studio.levels.linked)
    case .appearance, .parallax: self = .fixed // AppearanceSwitches observes its own controls.
    case .strength: self = .strength(studio.tiltStrength)
    case .awake: self = .flag(studio.stayAwake)
    }
  }
}

// Keep controls live and accessible while Core Animation moves their container.
// SwiftUI layout and the native rendering cadence are independent on iPhone.
private struct PhoneMenuGroup<Content: View>: UIViewControllerRepresentable {
  let content: Content
  let stage: PanelStage
  let open: Bool
  let reduce: Bool
  let studio: Studio

  final class Controller: UIViewController {
    let host: UIHostingController<Content>
    var visible: Bool?
    var language = ""
    var inputs: MenuInputs?
    var reduced = false

    init(content: Content) {
      host = UIHostingController(rootView: content)
      super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { nil }
    override func viewDidLoad() {
      super.viewDidLoad()
      view.backgroundColor = .clear
      host.safeAreaRegions = []
      addChild(host)
      host.view.backgroundColor = .clear
      view.addSubview(host.view)
      host.didMove(toParent: self)
    }
    override func viewDidLayoutSubviews() {
      super.viewDidLayoutSubviews()
      host.view.bounds = CGRect(origin: .zero, size: view.bounds.size)
      host.view.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
    }
    func setVisible(_ open: Bool, reduce: Bool, stage: PanelStage) {
      guard visible != open || reduce != reduced else { return }
      let initial = visible == nil
      visible = open
      reduced = reduce
      let layer = host.view.layer
      let current = layer.presentation() ?? layer
      let oldY = current.transform.m42
      let oldAlpha = current.opacity
      let y: CGFloat = open || reduce ? 0 : -stage.travel
      let alpha: Float = open ? 1 : 0
      // A row still waiting for its reveal is already hidden. A new
      // opening after a quick close must still respect its own delay.
      let reversing = layer.animation(forKey: "menuRow") != nil && oldAlpha > 0 && oldAlpha < 1
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      defer { CATransaction.commit() }
      layer.removeAnimation(forKey: "menuRow")
      layer.opacity = alpha
      layer.transform = CATransform3DMakeTranslation(0, y, 0)
      guard !initial, let screen = view.window?.windowScene?.screen,
            oldAlpha != alpha || (!reduce && oldY != y) else { return }
      let shift = CABasicAnimation(keyPath: "transform.translation.y")
      shift.fromValue = oldY
      shift.toValue = y
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = oldAlpha
      fade.toValue = alpha
      let motion = panelAnimation(layer: layer, stage: stage, open: open,
        reduce: reduce, reversing: reversing, cap: Float(screen.maximumFramesPerSecond),
        began: CACurrentMediaTime(), fade: fade, movement: shift)
      layer.add(motion, forKey: "menuRow")
    }
  }

  func makeUIViewController(context: Context) -> Controller { Controller(content: content) }
  func updateUIViewController(_ controller: Controller, context: Context) {
    let language = studio.selectedLanguage
    let inputs = MenuInputs(stage, studio)
    if controller.visible != nil && (controller.inputs != inputs ||
      controller.language != language || controller.reduced != reduce) {
      controller.host.rootView = content
    }
    controller.inputs = inputs
    controller.language = language
    if PanelPaper.Surface.logTiming {
      if stage == .appearance { studio.menuRowMarker = controller.host.view }
      if stage == .awake { studio.menuAwakeMarker = controller.host.view }
      if PanelPaper.Surface.logLanguage {
        studio.revealProbe?.register(stage, view: controller.host.view)
        if stage == .footer { studio.menuFooterMarker = controller.host.view }
      }
    }
    controller.setVisible(open, reduce: reduce, stage: stage)
  }
  func sizeThatFits(_ proposal: ProposedViewSize, uiViewController controller: Controller,
                    context: Context) -> CGSize? {
    guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
    let size = controller.host.sizeThatFits(in: CGSize(width: width, height: 4096))
    return CGSize(width: width, height: ceil(size.height))
  }
}

private func panelAnimation(layer: CALayer, stage: PanelStage, open: Bool, reduce: Bool,
                            reversing: Bool, cap: Float, began: Double, fade: CABasicAnimation,
                            movement: CABasicAnimation) -> CAAnimationGroup {
  let group = CAAnimationGroup()
  let duration = reduce ? 0.13 : stage.duration(open: open)
  fade.duration = duration
  movement.duration = duration
  group.animations = reduce ? [fade] : [fade, movement]
  group.duration = duration
  group.timingFunction = reduce ? CAMediaTimingFunction(name: .easeOut)
    : CAMediaTimingFunction(controlPoints: 1.0 / 3, 0, 2.0 / 3, 1)
  group.fillMode = .backwards
  let delay = reduce || reversing ? 0 : stage.delay(open: open)
  group.beginTime = layer.convertTime(began, from: nil) + delay
  group.preferredFrameRateRange = CAFrameRateRange(minimum: min(80, cap), maximum: cap, preferred: cap)
  return group
}

private struct MenuGroup<Content: View>: View {
  let stage: PanelStage
  let content: Content
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    if UIDevice.current.userInterfaceIdiom == .phone {
      PhoneMenuGroup(content: content
        .buttonStyle(TouchStyle()).foregroundStyle(Tone.ink).tint(Tone.ink)
        .environmentObject(studio)
        .transaction(value: studio.selectedLanguage) { txn in
          txn.animation = nil
          txn.disablesAnimations = true
        }, stage: stage, open: studio.settings, reduce: reduce, studio: studio)
    } else {
      content.modifier(PanelReveal(stage: stage, reduce: reduce))
    }
  }
}

private extension View {
  func menuGroup(_ stage: PanelStage) -> some View { MenuGroup(stage: stage, content: self) }

  // Keep the controls at their natural size. Only the space exposed below
  // the switch changes, so even an interrupted close cannot move the switch.
  func menuDisclosure(_ expanded: Bool, spacing: CGFloat, travel: MenuTravel?) -> some View {
    frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.top, spacing)
      .modifier(MenuExposure(expanded: expanded, travel: travel))
      .allowsHitTesting(expanded)
      .accessibilityHidden(!expanded)
  }
}

// Measure the full controls once at their natural width. Only the clipping
// height changes, so switches and sliders never compress or overlap.
private struct ExposureLayout: Layout {
  let fraction: CGFloat
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let size = subviews[0].sizeThatFits(.init(width: proposal.width, height: nil))
    return CGSize(width: size.width, height: size.height * fraction)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
                     cache: inout ()) {
    subviews[0].place(at: bounds.origin, anchor: .topLeading,
                      proposal: .init(width: bounds.width, height: nil))
  }
}

// UISwitch draws outside its alignment rect. Only reveal the vertical
// extent of a disclosure. The panel owns the horizontal clipping boundary.
private struct DisclosureBounds: Shape {
  func path(in rect: CGRect) -> Path {
    Path(rect.insetBy(dx: -SettingsPanel.sideInset, dy: 0))
  }
}

private struct MenuExposure: ViewModifier {
  let expanded: Bool
  let travel: MenuTravel?
  func body(content: Content) -> some View {
    // Use the same layout sample for the rows, scroll viewport and paper.
    // Animating a nil-to-zero frame separately lets the backing resize first.
    let fraction = travel?.fraction ?? (expanded ? 1.0 : 0.0)
    ExposureLayout(fraction: fraction) { content }
      .clipShape(DisclosureBounds()).opacity(fraction)
  }
}

// Observe one moving group as well as the background during console runs.
private struct MenuRowMarker: UIViewRepresentable {
  let studio: Studio
  var title = false
  var stage: PanelStage = .appearance
  func makeUIView(context: Context) -> UIView {
    let view = UIView()
    view.isUserInteractionEnabled = false
    if title { studio.titleMarker = view }
    else if stage == .awake { studio.menuAwakeMarker = view }
    else if stage == .footer { studio.menuFooterMarker = view }
    else { studio.menuRowMarker = view }
    return view
  }
  func updateUIView(_ uiView: UIView, context: Context) {}
}

// A cubic with linear time and control values 0, 1 gives exactly 3t² − 2t³.
// Keep the value-triggered transaction outside all three effects. A scoped
// animation closure snapped offset to its endpoint before the delayed fade.
private struct PanelReveal: ViewModifier {
  let stage: PanelStage
  @EnvironmentObject private var studio: Studio
  let reduce: Bool
  func body(content: Content) -> some View {
    let open = studio.settings
    let curve: Animation = reduce ? .easeOut(duration: 0.13) :
      .timingCurve(1.0 / 3, 0, 2.0 / 3, 1, duration: stage.duration(open: open))
        .delay(stage.delay(open: open))
    let collapsed = !open && !reduce
    content
      .background {
        if PanelPaper.Surface.logTiming && (stage == .appearance || stage == .awake || stage == .footer) {
          MenuRowMarker(studio: studio, stage: stage)
        }
      }
      .opacity(open ? 1 : 0)
      .offset(y: collapsed ? -stage.travel : 0)
      .animation(curve, value: open)
  }
}

// Scale a single fixed outline with the paper. Its shadow path is only
// rebuilt when the actual panel dimensions change.
private struct PanelPaper: UIViewRepresentable {
  let studio: Studio
  let open: Bool
  let reduce: Bool
  final class Surface: UIView, MenuMotionClock {
    private let paper = CALayer()
    private var reduced = false
    override init(frame: CGRect) {
      super.init(frame: frame)
      isUserInteractionEnabled = false
      isOpaque = false
      paper.anchorPoint = CGPoint(x: 0.5, y: 0)
      paper.opacity = 0
      paper.transform = CATransform3DMakeScale(1, PanelStage.paper.collapsedScale, 1)
      layer.addSublayer(paper)
      paper.backgroundColor = UIColor(Tone.paper).cgColor
      paper.cornerRadius = 22
      paper.cornerCurve = .continuous
      paper.borderWidth = 1
      paper.borderColor = UIColor(Tone.ink).withAlphaComponent(0.09).cgColor
      paper.shadowColor = UIColor(Tone.ink).cgColor
      paper.shadowOpacity = 0.15
      paper.shadowRadius = 16
      paper.shadowOffset = CGSize(width: 0, height: 8)
      if Self.logTiming { print("TatataMenu ready"); fflush(stdout) }
    }
    required init?(coder: NSCoder) { nil }

    // Bound the refresh request to the transition and a short undo window.
    // Developer-console diagnostics. Opt in at launch only. Reuse this
    // display link and emit a single line after the transition has finished.
    weak var owner: Studio?
    static let logTiming = ProcessInfo.processInfo.environment["TATATA_MENU_LOG"] == "1"
    static let logLanguage = ProcessInfo.processInfo.environment["TATATA_LANGUAGE_SEQUENCE"] == "1"
    private var samples: [(Double, CGFloat, CGFloat)] = []
    private var rowSamples: [(Double, CGFloat)] = []
    private var detachedSamples = 0
    private var footerInsets: [CGFloat] = []
    // A coordinate converted from a detached layer is local to that
    // subtree. Preserve the raw trace and flag any such samples separately.
    private func attached(_ layer: CALayer, to window: CALayer) -> Bool {
      var current: CALayer? = layer
      let root = window.model()
      while let node = current {
        if node.model() === root { return true }
        current = node.superlayer
      }
      return false
    }
    private var began = 0.0
    private var event = ""
    private var measuringTilt = false
    private var arrivalTimes: [Double] = []
    private var screenSamples: [(Double, CGFloat, CGFloat, CGFloat)] = []
    private static let output = DispatchQueue(label: "Tatata.MenuTiming", qos: .utility)
    private func sample(_ timestamp: Double) {
      guard let surface = paper.presentation(), let windowLayer = window?.layer.presentation() else { return }
      let rect = surface.convert(surface.bounds, to: windowLayer)
      let ms = (timestamp - began) * 1000
      samples.append((ms, rect.minY, rect.height))
      arrivalTimes.append((CACurrentMediaTime() - began) * 1000)
      if event.hasPrefix("fullscreen."), let title = owner?.titleMarker?.layer.presentation(),
         let flow = owner?.bridge.flow?.layer.presentation(), let window {
        screenSamples.append((ms, title.convert(title.bounds, to: windowLayer).minY,
                              flow.convert(flow.bounds, to: windowLayer).height, window.safeAreaInsets.top))
      }
      if Self.logLanguage, event == "open" {
        owner?.revealProbe?.sample(elapsed: ms)
      }
      if Self.logLanguage, event == "open", let owner,
         let row = owner.menuFooterMarker?.layer.presentation(), row.opacity > 0.1,
         attached(row, to: windowLayer) {
        // Remove the intentional reveal travel before comparing to the resting row.
        let y = row.convert(row.bounds, to: windowLayer).minY
        owner.footerPositions.append(y + (1 - CGFloat(row.opacity)) * PanelStage.footer.travel)
      }
      if !FullscreenPlacement.inSettings, let footer = owner?.menuFooterMarker?.layer.presentation(),
         attached(footer, to: windowLayer), attached(surface, to: windowLayer) {
        footerInsets.append(rect.maxY - footer.convert(footer.bounds, to: windowLayer).maxY)
      }
      let marker = measuringTilt ? owner?.menuAwakeMarker : owner?.menuRowMarker
      if let row = marker?.layer.presentation() {
        if !attached(surface, to: windowLayer) || !attached(row, to: windowLayer) {
          detachedSamples += 1
        }
        rowSamples.append((ms, row.convert(row.bounds, to: windowLayer).minY))
      }
    }
    private func report(completed: Bool) {
      guard !samples.isEmpty else { return }
      // Never format diagnostics on the main thread at the start of
      // the next gesture. The captured arrays are immutable snapshots.
      Self.output.async { [samples, rowSamples, arrivalTimes, screenSamples, event, detachedSamples, footerInsets] in
        let locale = Locale(identifier: "en_US_POSIX")
        let result = completed ? "complete" : "interrupted"
        let values = samples.map { String(format: "%.3f:%.2f:%.2f", locale: locale, $0.0, $0.1, $0.2) }
        print("TatataMenu", event, result, values.joined(separator: " "))
        if !rowSamples.isEmpty {
          let row = rowSamples.map { String(format: "%.3f:%.2f", locale: locale, $0.0, $0.1) }
          print("TatataRow", event, result, row.joined(separator: " "))
        }
        if !screenSamples.isEmpty {
          let frames = screenSamples.map {
            String(format: "%.3f:%.3f:%.3f:%.2f", locale: locale, $0.0, $0.1, $0.2, $0.3)
          }
          print("TatataScreen", event, result, frames.joined(separator: " "))
        }
        let arrivals = arrivalTimes.map { String(format: "%.3f", locale: locale, $0) }
        print("TatataArrival", event, result, arrivals.joined(separator: " "))
        if !footerInsets.isEmpty {
          let margins = footerInsets.map { String(format: "%.2f", locale: locale, $0) }
          print("TatataFooterInset", event, result, margins.joined(separator: " "))
        }
        print("TatataDetached", event, result, detachedSamples)
        fflush(stdout)
      }
      samples = []
      rowSamples = []
      detachedSamples = 0
      footerInsets = []
      arrivalTimes = []
      screenSamples = []
    }
    private var moving: [MenuTravel] = []
    // Keep the offset inside the shrinking content range from the first
    // display tick. A fresh pan or a reversal takes precedence immediately.
    private var rewind: (start: CGFloat, fraction: CGFloat, span: CGFloat)?
    private func followDisclosure() {
      guard let rewind else { return }
      guard visible, let scroll = owner?.settingsScroll, !scroll.isDragging,
            !scroll.isTracking, !scroll.isDecelerating else {
        self.rewind = nil
        return
      }
      let fraction = owner?.travel[.exhibition]?.fraction ?? 0
      let remaining = max(0, min(1, 1 - (rewind.fraction - fraction) / rewind.span))
      let y = rewind.start * remaining * remaining * (2 - remaining) - scroll.adjustedContentInset.top
      scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y), animated: false)
      if remaining <= 0 { self.rewind = nil }
    }
    private var link: CADisplayLink?
    private var deadline = 0.0
    private var warmUntil = 0.0
    private var resting = false
    private var visible = false
    // The host never moves. Give Core Animation one top-anchored layer to
    // composite at the screen's cadence, independent of SwiftUI layout.
    private func animatePaper(open: Bool, reduce: Bool, cap: Float) {
      let stage = PanelStage.paper
      let presented = paper.presentation() ?? paper
      let oldScale = presented.transform.m22
      let oldOpacity = presented.opacity
      let scale: CGFloat = open || reduce ? 1 : stage.collapsedScale
      let opacity: Float = open ? 1 : 0
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      defer { CATransaction.commit() }
      let reversing = paper.animation(forKey: "reveal") != nil
      paper.removeAnimation(forKey: "reveal")
      paper.opacity = opacity
      paper.transform = CATransform3DMakeScale(1, scale, 1)
      guard window != nil, oldOpacity != opacity || (!reduce && oldScale != scale) else { return }
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = oldOpacity
      fade.toValue = opacity
      let stretch = CABasicAnimation(keyPath: "transform.scale.y")
      stretch.fromValue = oldScale
      stretch.toValue = scale
      let group = panelAnimation(layer: paper, stage: stage, open: open,
        reduce: reduce, reversing: reversing, cap: cap, began: began, fade: fade, movement: stretch)
      paper.add(group, forKey: "reveal")
    }
    func adjust(open: Bool, reduce: Bool) {
      guard visible != open || reduced != reduce else { return }
      defer { visible = open; reduced = reduce }
      let cap = Float(window?.windowScene?.screen.maximumFramesPerSecond ?? 60)
      began = CACurrentMediaTime()
      animatePaper(open: open, reduce: reduce, cap: cap)
      guard !reduce else { finish(); return }
      start(event: open ? "open" : "close", duration: open ? PanelStage.opening : PanelStage.closing,
            cap: cap, tilt: false)
    }
    func beginSwitch(_ action: MenuAction, enabled: Bool) {
      if action == .exhibition {
        rewind = nil
        if !enabled, visible, let scroll = owner?.settingsScroll, !scroll.isDragging {
          let offset = scroll.contentOffset.y + scroll.adjustedContentInset.top
          let fraction = owner?.travel[.exhibition]?.fraction ?? 1
          if offset > 0 && fraction > 0 {
            scroll.setContentOffset(scroll.contentOffset, animated: false)
            // The scroll range often disappears halfway through the stroke.
            // End the rewind before that point, with zero terminal velocity.
            let insets = scroll.adjustedContentInset
            let overflow = scroll.contentSize.height + insets.top + insets.bottom - scroll.bounds.height
            let span = max(0.001, (overflow - 2) / max(1, owner?.scheduleHeight ?? 1))
            rewind = (offset, fraction, min(fraction, span))
            if reduced { followDisclosure() }
          }
        }
      }
      guard visible, !reduced, let screen = window?.windowScene?.screen else { return }
      began = CACurrentMediaTime()
      if action != .fullscreen || FullscreenPlacement.inSettings, let track = owner?.travel[action] {
        let lead = FullscreenPlacement.inSettings && action == .parallax && !enabled && screen.maximumFramesPerSecond > 60
          ? 1.0 / 120 : 0
        track.begin(enabled, at: began, lead: lead)
        if !moving.contains(where: { $0 === track }) { moving.append(track) }
      }
      start(event: action.rawValue + (enabled ? ".on" : ".off"), duration: action.duration,
            cap: Float(screen.maximumFramesPerSecond), tilt: action == .parallax)
    }
    private func start(event: String, duration: Double, cap: Float, tilt: Bool) {
      guard window != nil, cap > 60 || Self.logTiming || !moving.isEmpty else { finish(); return }
      if Self.logTiming {
        report(completed: false)
        self.event = event
        measuringTilt = tilt
        samples.reserveCapacity(80)
        rowSamples.reserveCapacity(80)
        arrivalTimes.reserveCapacity(80)
        sample(began)
      }
      deadline = began + duration
      // A quick undo can reuse the display link. Bound idle work and
      // never keep the clock awake after the panel has closed.
      resting = false
      let canUndo = event == "exhibition.on" || event == "parallax.on"
      warmUntil = canUndo && cap > 60 ? deadline + 0.45 : 0
      guard link == nil else { return }
      let clock = CADisplayLink(target: self, selector: #selector(step(_:)))
      // Keep a short switch stroke at the device's preferred peak even
      // when the moving distance gets small. iOS still sets the actual rate.
      clock.preferredFrameRateRange = CAFrameRateRange(
        minimum: cap, maximum: cap, preferred: cap)
      clock.add(to: .main, forMode: .common)
      link = clock
    }
    @objc private func step(_ clock: CADisplayLink) {
      if resting {
        if clock.timestamp >= warmUntil { finish() }
        return
      }
      if Self.logTiming && clock.timestamp >= began { sample(clock.timestamp) }
      if !moving.isEmpty {
        let frame = clock.targetTimestamp - clock.timestamp
        moving.removeAll { $0.advance(to: clock.targetTimestamp, frame: frame) }
        followDisclosure()
        owner?.syncGradientInk()
      }
      guard clock.timestamp >= deadline && moving.isEmpty else { return }
      if visible && clock.timestamp < warmUntil {
        resting = true
        if Self.logTiming { report(completed: true) }
      } else {
        finish(completed: true)
      }
    }
    func finish(completed: Bool = false) {
      resting = false
      for track in moving { track.finish() }
      followDisclosure()
      if !moving.isEmpty { owner?.syncGradientInk() }
      moving.removeAll(keepingCapacity: true)
      if Self.logTiming { report(completed: completed) }
      link?.invalidate()
      link = nil
    }
    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window == nil { paper.removeAnimation(forKey: "reveal"); finish() }
    }
    private var outline = CGRect.zero
    override func layoutSubviews() {
      super.layoutSubviews()
      guard bounds != outline else { return }
      outline = bounds
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      paper.bounds = CGRect(origin: .zero, size: bounds.size)
      paper.position = CGPoint(x: bounds.midX, y: bounds.minY)
      paper.shadowPath = UIBezierPath(roundedRect: paper.bounds, cornerRadius: paper.cornerRadius).cgPath
      CATransaction.commit()
    }
  }
  func makeUIView(context: Context) -> Surface { Surface() }
  func updateUIView(_ uiView: Surface, context: Context) {
    studio.menuClock = uiView
    uiView.owner = studio
    uiView.adjust(open: open, reduce: reduce)
  }
  static func dismantleUIView(_ uiView: Surface, coordinator: ()) { uiView.finish() }
}

private struct ExhibitionPicker: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var heading: String {
    studio.menuCopy.wording("播放范围", "Show works from", "Opere in mostra")
  }
  private func title(_ source: ExhibitionSource) -> String {
    switch source {
    case .all: return studio.menuCopy.t("grid")
    case .favorites: return studio.menuCopy.t("favorites")
    case .collection(let name): return studio.menuCopy.t(name)
    case .themed(let theme): return studio.menuCopy.text(theme.exhibitionTitle)
    case .custom: return studio.menuCopy.wording("自定义清单", "My playlist", "Scaletta personale")
    case .comparison(let ids):
      let name = studio.comparisonLibrary.entries.first { $0.ids == ids }?.name ?? ""
      return name.isEmpty ? ids.map { $0.uppercased() }.joined(separator: " · ") : name
    }
  }
  private var symbol: String {
    switch studio.exhibitFrom {
    case .all: return "square.grid.2x2"
    case .favorites: return "heart.fill"
    case .collection: return "leaf"
    case .custom: return "list.number"
    case .themed: return "rectangle.stack"
    case .comparison: return "bookmark.fill"
    }
  }
  var body: some View {
    let order = studio.exhibitionOrder
    let current = title(studio.exhibitFrom)
    let play = studio.menuCopy.wording("立即播放", "Play now", "Avvia ora")
    VStack(alignment: .leading, spacing: 9) {
      Menu {
        Button { studio.browsingShows = true } label: {
          Label(studio.menuCopy.wording("我的展览", "My exhibitions", "Le mie mostre"), systemImage: "rectangle.stack.badge.person.crop")
        }
        Button { studio.browsingThemes = true } label: {
          Label(studio.menuCopy.wording("绣叶主题展", "Themed exhibitions", "Mostre a tema"), systemImage: "rectangle.stack")
        }
        Button { studio.editingShow = true } label: {
          Label(studio.menuCopy.wording("编排播放清单", "Edit playlist", "Modifica scaletta"), systemImage: "list.number")
        }
        Picker(heading, selection: $studio.exhibitFrom) {
          if studio.exhibitFrom.theme != nil {
            Label(current, systemImage: symbol).tag(studio.exhibitFrom)
          }
          if case .custom = studio.exhibitFrom {
            Label(current, systemImage: symbol).tag(studio.exhibitFrom)
          }
          Label(title(.all), systemImage: "square.grid.2x2").tag(ExhibitionSource.all)
          Label(title(.favorites), systemImage: "heart").tag(ExhibitionSource.favorites)
          Section(studio.menuCopy.wording("按系列", "Collections", "Collezioni")) {
            ForEach(Set(studio.plants.map(\.collection)).sorted(), id: \.self) { name in
              let source = ExhibitionSource.collection(name)
              Text(title(source)).tag(source)
            }
          }
          if !studio.comparisonLibrary.entries.isEmpty {
            Section(studio.menuCopy.wording("已存对比", "Saved comparisons", "Confronti salvati")) {
              ForEach(studio.comparisonLibrary.entries) { entry in
                let source = ExhibitionSource.comparison(entry.ids)
                let codes = entry.ids.map { $0.uppercased() }.joined(separator: " · ")
                Text(entry.name.isEmpty ? codes : entry.name + "  ·  " + codes).tag(source)
              }
            }
          }
        }
      } label: {
        HStack(spacing: 10) {
          Image(systemName: symbol).frame(width: 20)
          VStack(alignment: .leading, spacing: 3) {
            Text(heading).translating(studio.homeLetterPhase).font(.caption).opacity(0.7)
            Text(current).translating(studio.homeLetterPhase).font(.subheadline.weight(.semibold))
              .lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.85)
          }
          Spacer(minLength: 4)
          Image(systemName: "chevron.up.chevron.down").font(.caption.bold())
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.accessibilityLabel(heading).accessibilityValue(current)
      Divider()
      HStack(spacing: 8) {
        if !studio.playable {
          Text(studio.menuCopy.wording("请收藏两款作品，或为单款开启盆栽与叶片交替。", "Save two works or alternate pot and leaf for one.",
                              "Salva due opere o alterna vaso e foglie per una sola.")).translating(studio.homeLetterPhase)
            .font(.footnote).fixedSize(horizontal: false, vertical: true).frame(minHeight: 44)
        } else {
          ViewThatFits(in: .horizontal) {
            ForEach([3, 2, 1], id: \.self) { count in
              HStack(spacing: -6) {
                ForEach(order.prefix(count), id: \.self) { i in
                  Shot(studio.plants[i].preview(studio.leaves), size: 120)
                    .frame(width: 27, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Tone.paper, lineWidth: 1.5))
                }
              }.fixedSize()
            }
            Color.clear.frame(width: 0, height: 36)
          }.accessibilityHidden(true)
          Text("\(order.count)").font(.caption.weight(.medium).monospacedDigit())
            .accessibilityLabel("\(order.count) " + studio.menuCopy.wording("款作品", "works", "opere"))
          Spacer(minLength: 1)
          Button { studio.playNow(reduce: reduce) } label: {
            Label(play, systemImage: "play.fill").font(.subheadline.weight(.semibold))
              .lineLimit(1).minimumScaleFactor(0.75)
              .padding(.horizontal, 12).frame(minHeight: 44)
              .background(Tone.gold, in: Capsule())
          }.layoutPriority(1)
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, 9).padding(.horizontal, 12)
    .background(Tone.ink.opacity(0.048), in: RoundedRectangle(cornerRadius: 16))
    .animation(reduce ? nil : .smooth(duration: 0.24), value: studio.exhibitFrom)
  }
}

// Keep the indicator's footprint fixed and animate outside its motion
// readout. Tilt samples must not restart the switch animation.
private struct TiltPreviewReveal: ViewModifier {
  let visible: Bool
  let reduce: Bool
  func body(content: Content) -> some View {
    content
      .scaleEffect(visible || reduce ? 1 : 0.58)
      .rotationEffect(.degrees(visible || reduce ? 0 : -14))
      .offset(x: visible || reduce ? 0 : -5)
      .animation(reduce ? nil : (visible ? .spring(duration: 0.38, bounce: 0.20)
                                        : .smooth(duration: 0.26)), value: visible)
      .opacity(visible ? 1 : 0)
      .animation(reduce ? nil : .easeInOut(duration: visible ? 0.21 : 0.22), value: visible)
      .accessibilityHidden(!visible)
  }
}

// Keep device samples out of the parent form's layout and animations.
private struct TiltPreview: View {
  @ObservedObject var readout: TiltReadout
  @EnvironmentObject private var studio: Studio
  var body: some View {
    if readout.unavailable {
      Image(systemName: "exclamationmark.triangle")
        .accessibilityLabel(studio.menuCopy.wording("无法读取设备姿态", "Motion unavailable", "Movimento non disponibile"))
    } else {
      ZStack {
        RoundedRectangle(cornerRadius: 3).fill(Tone.ink.opacity(0.18)).frame(width: 26, height: 14)
        RoundedRectangle(cornerRadius: 3).fill(Tone.ink).frame(width: 14, height: 18)
          .overlay(Image(systemName: "leaf.fill").font(.system(size: 8)).foregroundStyle(Tone.gold))
          .offset(x: max(-10, min(10, readout.point.x * 0.62)),
                  y: max(-5, min(5, readout.point.y * 0.55)))
      }
      .frame(width: 34, height: 24).accessibilityHidden(true)
    }
  }
}

// Observe the transition only at its endpoints. Opening does not invalidate
// the form, its pickers, the gallery, or a stack of offscreen sliders.
private struct PanelBacking: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    PanelPaper(studio: studio, open: studio.settings, reduce: reduce)
      .accessibilityHidden(true)
  }
}

// Attach inside the form, outside individual hosted rows and nested pickers.
private struct SettingsScrollAnchor: UIViewRepresentable {
  let studio: Studio
  final class Marker: UIView {
    weak var owner: Studio?
    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard window != nil else { return }
      var ancestor = superview
      while let view = ancestor {
        if let scroll = view as? UIScrollView {
          owner?.settingsScroll = scroll
          return
        }
        ancestor = view.superview
      }
    }
  }
  func makeUIView(context: Context) -> Marker {
    let marker = Marker()
    marker.owner = studio
    marker.isUserInteractionEnabled = false
    return marker
  }
  func updateUIView(_ uiView: Marker, context: Context) {}
}

private struct PanelScrollReset: View {
  let proxy: ScrollViewProxy
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let open = studio.settings
    Color.clear.task(id: open) {
      guard !open else { return }
      try? await Task.sleep(for: .seconds(reduce ? 0.18 : PanelStage.closing + 0.08))
      guard !Task.isCancelled else { return }
      var reset = Transaction(animation: nil)
      reset.disablesAnimations = true
      withTransaction(reset) { proxy.scrollTo("settingsTop", anchor: .top) }
    }
  }
}

// Do not rebuild the entire settings form on each measured height.
@MainActor @Observable private final class MenuHeight {
  var value: CGFloat?
}
private struct MenuViewport: ViewModifier {
  let height: MenuHeight
  let animation: Animation?
  func body(content: Content) -> some View {
    content.frame(maxHeight: height.value, alignment: .top)
      .animation(animation, value: height.value)
  }
}

// Keep the shadow outside the clipping boundary and the labels inside
// it when a wide window is resized or a scroll is interrupted.
private struct PanelContentBounds: ViewModifier {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  func body(content: Content) -> some View {
    let open = studio.settings
    let stage = PanelStage.paper
    // Clip only the controls. The paper shadow remains outside this mask.
    // Lead the closing edge and trail the opening edge by two 60 Hz frames.
    let (delay, duration) = PanelStage.contentWindow(open: open)
    content.mask {
      RoundedRectangle(cornerRadius: 22, style: .continuous)
        .scaleEffect(x: 1, y: open || reduce ? 1 : stage.collapsedScale, anchor: .top)
        .opacity(open ? 1 : 0)
        .animation(reduce ? .linear(duration: 0.13) :
          .timingCurve(1.0 / 3, 0, 2.0 / 3, 1, duration: duration).delay(delay), value: open)
    }
  }
}

private struct SettingsPanel: View {
  static let sideInset: CGFloat = 22
  @Environment(\.accessibilityReduceMotion) var reduce
  @EnvironmentObject var studio: Studio
  @State private var contentHeight = MenuHeight()
  @State private var measuredLanguage = ""
  // Disclosure heights already interpolate on the panel's display link.
  // Suppress inherited layout animations during a toggle or reversal.
  private let resize: Animation? = nil
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text(studio.menuCopy.t("display")).font(Tone.title(25)).lineLimit(2).minimumScaleFactor(0.76)
        Spacer(minLength: 4)
        Button {
          studio.menu(false)
        } label: {
          Image(systemName: "xmark").frame(width: 44, height: 44)
        }.accessibilityLabel(studio.menuCopy.t("close"))
      }
      .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 8)
      .menuGroup(.title)
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            if FullscreenPlacement.inSettings {
              FullscreenButton(inPanel: true).menuGroup(.fullscreen)
            }
            exhibition
            gradient
            // The outer stack owns the only changing height. A hosting
            // controller otherwise centers its new rows in the old bounds.
            VStack(spacing: 0) {
              AppearanceSwitches()
              #if !targetEnvironment(macCatalyst)
                let enabled = studio.parallax && !reduce
                HStack(spacing: 4) {
                  Picker(studio.menuCopy.wording("视差强度", "Parallax strength", "Intensità"),
                         selection: $studio.tiltStrength) {
                    Text(studio.menuCopy.wording("轻微", "Subtle", "Lieve")).tag(TiltStrength.subtle)
                    Text(studio.menuCopy.wording("标准", "Standard", "Media")).tag(TiltStrength.standard)
                    Text(studio.menuCopy.wording("明显", "Strong", "Forte")).tag(TiltStrength.strong)
                  }.pickerStyle(.segmented)
                  Button {
                    studio.bridge.flow?.recenterTilt()
                  } label: {
                    Image(systemName: "scope").frame(width: 44, height: 44).contentShape(Rectangle())
                  }
                  .accessibilityLabel(studio.menuCopy.wording("以当前角度为中心", "Recenter tilt", "Ricentra inclinazione"))
                }
                .menuGroup(.strength)
                .frame(height: 44)
                .menuDisclosure(enabled, spacing: 16, travel: studio.travel[.parallax])
              #endif
              Toggle(isOn: $studio.stayAwake) {
                Text(studio.menuCopy.t("awake")).lineLimit(nil).fixedSize(horizontal: false, vertical: true)
              }
              .menuGroup(.awake)
              .padding(.top, 16)
            }
            VStack(alignment: .leading, spacing: 14) {
              Divider()
              AboutButton()
            }.menuGroup(.footer)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, Self.sideInset).padding(.top, 6).padding(.bottom, 8)
          .onGeometryChange(for: CGFloat.self) {
            ceil($0.size.height)
          } action: { height in
            guard height > 0 else { return }
            if measuredLanguage != studio.menuCopy.lang || !studio.settings {
              var reset = Transaction(animation: nil)
              reset.disablesAnimations = true
              withTransaction(reset) {
                measuredLanguage = studio.menuCopy.lang
                contentHeight.value = height
              }
            } else { contentHeight.value = height }
          }
          .background { SettingsScrollAnchor(studio: studio) }
          .id("settingsTop")
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.never)
        .transaction { transaction in
          // The rows already move with the disclosure. Avoid a second
          // offset correction as content crosses the scrollable threshold.
          if #available(iOS 18, macCatalyst 18, *) {
            transaction.scrollContentOffsetAdjustmentBehavior = .disabled
          }
        }
        .modifier(MenuViewport(height: contentHeight, animation: resize))
        .padding(.bottom, 14)
        .background { PanelScrollReset(proxy: proxy) }
      }
    }
    .tint(Tone.ink).foregroundStyle(Tone.ink)
    .modifier(PanelContentBounds())
    .background {
      PanelBacking()
    }
    .animation(resize, value: studio.parallax)
    .animation(resize, value: !FullscreenPlacement.inSettings && studio.interval > 0)
    .animation(resize, value: !FullscreenPlacement.inSettings && studio.leafGradient)
    .animation(resize, value: studio.gradientCards)
  }

  // Each hosted switch observes its own state. Reading the preview flag in
  // the outer stack would freeze the label captured by the hosting controller.
  private struct AppearanceSwitches: View {
    var body: some View {
      VStack(spacing: 16) {
        SealSwitch().menuGroup(.appearance)
        #if !targetEnvironment(macCatalyst)
          ParallaxSwitch().menuGroup(.parallax)
        #endif
      }
    }
  }

  private struct SealSwitch: View {
    @EnvironmentObject private var studio: Studio
    var body: some View {
      Toggle(
        studio.menuCopy.text([
          "zh": "显示意大利制造", "en": "Show Made in Italy", "it": "Mostra Made in Italy",
        ]), isOn: $studio.showSeal)
    }
  }

  private struct ParallaxSwitch: View {
    @EnvironmentObject private var studio: Studio
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
      Toggle(isOn: $studio.parallax) {
        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 8) {
            Text(studio.menuCopy.wording("卡片视差", "Card parallax", "Parallasse delle schede"))
            TiltPreview(readout: studio.tiltReadout)
              .frame(width: 34, height: 24)
              .modifier(TiltPreviewReveal(visible: studio.parallax && !reduce, reduce: reduce))
          }
          Text(reduce
            ? studio.menuCopy.wording("已随系统「减少动态效果」停用", "Disabled by Reduce Motion",
                             "Disattivata da Riduci movimento")
            : studio.menuCopy.wording("轻倾设备，卡片随之移动", "Tilt your device to gently shift the cards.",
                             "Inclina il dispositivo per muovere le schede."))
            .font(.caption).opacity(0.72)
        }.fixedSize(horizontal: false, vertical: true)
      }.disabled(reduce)
    }
  }

  private var exhibition: some View { ExhibitionControls() }
  private var gradient: some View { GradientControls() }
}

// Keep the two disclosure trees independent. Neither one needs to
// remeasure the other's hosted pickers or opacity sliders on a tap.
private struct ExhibitionSwitch: View {
  @EnvironmentObject private var studio: Studio
  var body: some View {
    Toggle(studio.menuCopy.t("show"), isOn: Binding(
      get: { studio.interval > 0 }, set: { studio.interval = $0 ? studio.lastDelay : 0 }))
  }
}

private struct ExhibitionControls: View {
  @EnvironmentObject private var studio: Studio
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ExhibitionSwitch().menuGroup(.exhibition)
      ExhibitionSchedule().padding(.bottom, 5)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
          studio.scheduleHeight = ceil(height) + 14
        }
        .menuDisclosure(studio.interval > 0, spacing: 14, travel: studio.travel[.exhibition])
    }
  }
}

// Keep UIKit's selection tracking and animation in place during rapid taps.
private struct ExhibitionSegments: View {
  let order: Bool
  @EnvironmentObject private var studio: Studio
  var body: some View {
    let copy = studio.menuCopy
    let labels = order
      ? [copy.wording("顺序", "In order", "In ordine"), copy.wording("随机", "Shuffle", "Casuale")]
      : Exhibition.delays.map { copy.lang == "zh" ? "\($0) 秒" : "\($0)s" }
    let choice = order ? (studio.exhibitOptions.shuffled ? 1 : 0)
      : (Exhibition.delays.firstIndex(of: studio.selectedDelay) ?? 1)
    ExhibitionSelector(labels: labels, selected: choice,
      title: order ? copy.wording("播放顺序", "Playback order", "Ordine") : copy.t("idle")) { index in
        if order { studio.exhibitOptions.shuffled = index == 1 }
        else if studio.interval > 0 { studio.interval = Exhibition.delays[index] }
      }.frame(maxWidth: .infinity).frame(height: 34)
  }
}

private struct ExhibitionSelector: UIViewRepresentable {
  let labels: [String]
  let selected: Int
  let title: String
  let choose: (Int) -> Void
  final class Control: UISegmentedControl {
    var choose: ((Int) -> Void)?
    @objc func changed() {
      guard selectedSegmentIndex >= 0 else { return }
      choose?(selectedSegmentIndex)
    }
  }
  func makeUIView(context: Context) -> Control {
    let control = Control(items: labels)
    control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    control.addTarget(control, action: #selector(Control.changed), for: .valueChanged)
    return control
  }
  func updateUIView(_ control: Control, context: Context) {
    control.choose = choose
    control.accessibilityLabel = title
    for (i, label) in labels.enumerated() where control.titleForSegment(at: i) != label {
      control.setTitle(label, forSegmentAt: i)
    }
    if control.selectedSegmentIndex != selected { control.selectedSegmentIndex = selected }
  }
}

// A single switch column for all exhibition options. The label owns the
// remaining space and wraps at the largest of the three translations.
private struct ExhibitionOption: View {
  let zh, en, it: String
  @Binding var isOn: Bool
  @EnvironmentObject private var studio: Studio

  init(_ zh: String, _ en: String, _ it: String, isOn: Binding<Bool>) {
    self.zh = zh
    self.en = en
    self.it = it
    _isOn = isOn
  }

  var body: some View {
    let title = studio.wording(zh, en, it)
    Toggle(isOn: $isOn) {
      ZStack(alignment: .leading) {
        Text(zh).hidden()
        Text(en).hidden()
        Text(it).hidden()
        Text(title).translating(studio.homeLetterPhase)
      }
      .multilineTextAlignment(.leading)
      .fixedSize(horizontal: false, vertical: true)
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
    .font(.subheadline)
    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 44)
    .accessibilityLabel(title)
  }
}

private struct OfficialEntry: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  private func text(_ s: String) -> some View {
    Text(verbatim: s).translating(studio.homeLetterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  var body: some View {
    let copy = studio.menuCopy
    VStack(spacing: 8) {
      Button { studio.browsingOfficial = true } label: {
        HStack(spacing: 9) {
          Image(systemName: "film")
          text(copy.text(OfficialShow.heading)).font(.subheadline.weight(.semibold))
          Spacer(minLength: 0)
          Image(systemName: "chevron.right").font(.caption.bold())
        }.frame(minHeight: 44).contentShape(Rectangle())
      }
      Divider()
      Button { studio.browsingTickets = true } label: {
        HStack(spacing: 9) {
          Image(systemName: "ticket")
          text(copy.wording("我的票册", "My tickets", "I miei biglietti")).font(.subheadline.weight(.semibold))
          Spacer(minLength: 0)
          Image(systemName: "chevron.right").font(.caption.bold())
        }.frame(minHeight: 44).contentShape(Rectangle())
      }
      if let show = studio.idleOfficial {
        Divider()
        Text(copy.text(show.title)).translating(studio.homeLetterPhase)
          .font(Tone.title(19)).multilineTextAlignment(.center).lineLimit(2)
          .minimumScaleFactor(0.74).frame(height: 48)
        HStack {
          Button { withAnimation(reduce ? .easeOut(duration: 0.15) : Tone.resize) { studio.setIdleOfficial(nil) } } label: {
            text(copy.wording("恢复原展览", "Restore my show", "Ripristina mostra"))
              .frame(maxWidth: .infinity, minHeight: 44)
          }
          Button { studio.playOfficial(show) } label: {
            text(copy.wording("立即播放", "Play now", "Avvia ora"))
              .frame(maxWidth: .infinity, minHeight: 44).background(Tone.gold, in: Capsule())
          }
        }.font(.subheadline.weight(.medium))
      }
    }.padding(.horizontal, 12).padding(.vertical, studio.idleOfficial == nil ? 1 : 7)
      .background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
  }
}

private struct ExhibitionSchedule: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      OfficialEntry().menuGroup(.schedule)
      if studio.idleOfficial != nil {
        VStack(alignment: .leading, spacing: 10) {
          Text(studio.menuCopy.t("idle")).font(.caption).translating(studio.homeLetterPhase)
          ExhibitionSegments(order: false)
        }.menuGroup(.schedule)
      } else {
        customSchedule
      }
    }
  }

  @ViewBuilder private var customSchedule: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 14) {
        ExhibitionPicker()
        ExhibitionSegments(order: true)
        VStack(spacing: 3) {
          ExhibitionOption("盆栽与叶片交替", "Alternate pot / leaf", "Alterna vasi e foglie",
                           isOn: $studio.exhibitOptions.alternate)
          ExhibitionOption("沉浸展示", "Immersive display", "Vista immersiva",
                           isOn: $studio.exhibitOptions.focus)
        }
      }.menuGroup(.schedule)
      // Keep the disclosure outside the host so the viewport and paper
      // follow its height in the same frame.
      VStack(spacing: 3) {
        Button { studio.editingLabels = true } label: {
          HStack(spacing: 7) {
            Image(systemName: "text.quote")
            Text(studio.menuCopy.text(ExhibitionLabel.heading)).translating(studio.homeLetterPhase)
            Spacer(minLength: 0)
            Text(studio.menuCopy.text(studio.exhibitOptions.label.name)).translating(studio.homeLetterPhase)
              .opacity(0.75)
            Image(systemName: "chevron.right").font(.caption.bold())
          }.font(.subheadline).lineLimit(1).minimumScaleFactor(0.68)
            .frame(minHeight: 44).padding(.horizontal, 12)
            .background(Tone.ink.opacity(0.065), in: Capsule())
        }.disabled(studio.exhibitionOrder.isEmpty)
        ExhibitionOption("官方与Ins二维码", "Website & Instagram QR", "QR sito e Instagram",
                         isOn: $studio.exhibitOptions.webPair)
        ExhibitionOption("微信与小红书二维码", "WeChat & REDnote QR", "QR WeChat e REDnote",
                         isOn: $studio.exhibitOptions.messagingPair)
      }.menuGroup(.schedule)
        .menuDisclosure(studio.exhibitOptions.focus, spacing: 3, travel: studio.travel[.codes])
    }
    VStack(alignment: .leading, spacing: 14) {
      let copy = studio.menuCopy
      WelcomeSettings()
      Text(copy.t("idle")).font(.caption).translating(studio.homeLetterPhase)
      ExhibitionSegments(order: false)
      let dwellTitle = studio.exhibitOptions.alternate ? copy.wording("每面停留", "Time per side", "Durata per lato") : copy.dwellTitle
      VStack(spacing: 4) {
        HStack {
          ZStack(alignment: .leading) {
            Text(copy.dwellTitle).hidden()
            Text(copy.wording("每面停留", "Time per side", "Durata per lato")).hidden()
            Text(dwellTitle).translating(studio.homeLetterPhase)
              .id(studio.exhibitOptions.alternate)
              .transition(reduce ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 6)),
                                                        removal: .opacity.combined(with: .offset(y: -5))))
          }.font(.subheadline).lineLimit(1).minimumScaleFactor(0.75)
            .animation(reduce ? .linear(duration: 0.14) : .smooth(duration: 0.4), value: studio.exhibitOptions.alternate)
          Spacer()
          Text(studio.menuCopy.durationLabel(studio.dwell)).font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .contentTransition(.numericText(value: studio.dwell))
            .animation(reduce ? nil : .easeOut(duration: 0.14), value: studio.dwell)
        }
        Slider(value: $studio.dwell, in: Exhibition.dwellRange, step: Exhibition.dwellStep)
          .accessibilityLabel(dwellTitle)
          .accessibilityValue(studio.menuCopy.durationLabel(studio.dwell))
        HStack {
          Text(studio.menuCopy.durationLabel(1))
          Spacer()
          Text(studio.menuCopy.durationLabel(10))
        }.font(.caption).opacity(0.7).accessibilityHidden(true)
      }
    }.menuGroup(.schedule)
  }
}

private struct GradientControls: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Toggle(isOn: $studio.leafGradient) {
        HStack(spacing: 9) {
          Text(studio.menuCopy.t("leafGradient")).fixedSize(horizontal: false, vertical: true)
          CardWash(
            plant: studio.plant, leaves: nil, variant: studio.layouts[studio.index],
            paperOpacity: studio.leafGradient ? studio.paperOpacity : 0, animatePaper: true
          )
          .clipShape(Capsule())
          .frame(width: 38, height: 14)
          .overlay(Capsule().stroke(Tone.ink.opacity(0.12), lineWidth: 0.5))
          .accessibilityHidden(true)
        }
      }
      .menuGroup(.gradient)
      VStack(spacing: 0) {
        VStack(spacing: 8) {
          levelSlider(
            "gradientTransparency",
            value: Binding(
              get: { studio.levels.background },
              set: { studio.levels.setBackground($0, cardsEnabled: studio.gradientCards) }))
          Button(action: studio.shuffleGradients) {
            Label(
              studio.menuCopy.text(["zh": "随机变换", "en": "Shuffle gradients", "it": "Mescola sfumature"]),
              systemImage: "shuffle"
            )
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Tone.ink.opacity(0.07), in: Capsule())
          }
          .buttonStyle(TouchStyle())
          Toggle(studio.menuCopy.t("gradientDetail"), isOn: $studio.gradientDetail)
          Toggle(studio.menuCopy.t("gradientCards"), isOn: $studio.gradientCards)
        }
        .font(.subheadline)
        .padding(12)
        .background(Tone.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 16))
        .menuGroup(.colors)
        VStack(spacing: 6) {
          levelSlider(
            "cardTransparency",
            value: Binding(
              get: { studio.levels.card }, set: { studio.levels.setCard($0) }))
          Toggle(isOn: $studio.levels.linked) {
            HStack(spacing: 7) {
              ZStack {
                Image(systemName: "link.badge.plus").opacity(studio.levels.linked ? 0 : 1)
                Image(systemName: "link").opacity(studio.levels.linked ? 1 : 0)
              }
              .animation(reduce ? nil : .easeInOut(duration: 0.22), value: studio.levels.linked)
              .accessibilityHidden(true)
              Text(studio.menuCopy.t("linkTransparency"))
            }
          }
        }
        .font(.subheadline)
        .padding(12)
        .background(Tone.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 16))
        .menuGroup(.cardLevels)
        .menuDisclosure(studio.gradientCards, spacing: 8, travel: studio.travel[.cards])
      }
      .menuDisclosure(studio.leafGradient, spacing: 14, travel: studio.travel[.gradient])
    }
  }
  private func levelSlider(_ key: String, value: Binding<Double>) -> some View {
    let percent = "\(Int(value.wrappedValue.rounded()))%"
    return VStack(spacing: 4) {
      HStack {
        Text(studio.menuCopy.t(key))
        Spacer()
        Text(percent).monospacedDigit().fontWeight(.semibold)
          .contentTransition(.numericText(value: value.wrappedValue))
      }
      Slider(value: value, in: 0...100, step: 1)
        .accessibilityLabel(studio.menuCopy.t(key))
        .accessibilityValue(percent)
    }
  }
}
// Animate the controls, keeping the three rails in place. Each spring
// retargets from its presentation position on a quick second tap.
private struct SettingsGlyph: View {
  let open: Bool
  let ink: Color
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    ZStack {
      Circle().fill(Tone.gold)
        .scaleEffect(open || reduce ? 1 : 0.72)
        .opacity(open ? 1 : 0)
        .animation(
          reduce ? .linear(duration: 0.12) : .spring(duration: 0.34, bounce: 0.14), value: open)
      VStack(spacing: 2) {
        ForEach(0..<3, id: \.self) { row in
          let offset: CGFloat = row == 0 ? -5.0 : (row == 1 ? 5.0 : -2.9)
          ZStack {
            Capsule().frame(width: 21, height: 1.75)
            Circle().fill(open ? Tone.gold : ink)
              .overlay(Circle().strokeBorder(open ? Tone.ink : ink, lineWidth: 1.65))
              .frame(width: 5.8, height: 5.8)
              .offset(x: open ? -offset : offset)
              .animation(
                reduce ? nil : .spring(duration: 0.32 + Double(row) * 0.08, bounce: 0.22),
                value: open)
          }
        }
      }
      .foregroundStyle(open ? Tone.ink : ink)
    }
    .frame(width: 44, height: 44)
    .contentShape(Rectangle())
    .accessibilityHidden(true)
  }
}

private struct FullscreenGlyph: View {
  let active: Bool
  let ink: Color
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    ZStack {
      Circle().fill(Tone.gold)
        .scaleEffect(active || reduce ? 1 : 0.72)
        .opacity(active ? 1 : 0)
        .animation(
          reduce ? .linear(duration: 0.12) : .spring(duration: 0.34, bounce: 0.14), value: active)
      ScreenCorners(progress: active ? 1 : 0)
        .stroke(style: StrokeStyle(lineWidth: 1.85, lineCap: .round, lineJoin: .round))
        .frame(width: 22, height: 22)
        .foregroundStyle(active ? Tone.ink : ink)
        .animation(reduce ? nil : .smooth(duration: 0.46), value: active)
    }
    .frame(width: 44, height: 44)
    .contentShape(Rectangle())
    .accessibilityHidden(true)
  }
}

// Each corner opens out, folds through its diagonal, then settles inward.
// The same continuous path runs backwards if the user taps mid-transition.
private struct ScreenCorners: Shape {
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }
  func path(in rect: CGRect) -> Path {
    var p = Path()
    let unit = min(rect.width, rect.height) / 22
    let phase = min(1, max(0, progress))
    let tip = 9.1 - 5.9 * phase + 1.85 * sin(2 * .pi * phase)
    let outside = 9.1 + 1.15 * sin(.pi * phase)
    let inside = 3.2 + 0.45 * sin(.pi * phase)
    for sx: CGFloat in [-1, 1] {
      for sy: CGFloat in [-1, 1] {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
          CGPoint(x: rect.midX + sx * unit * x, y: rect.midY + sy * unit * y)
        }
        p.move(to: point(inside, outside))
        p.addLine(to: point(tip, tip))
        p.addLine(to: point(outside, inside))
      }
    }
    return p
  }
}
private struct FullscreenPress: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) var reduce
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.contentShape(Rectangle())
      .scaleEffect(configuration.isPressed && !reduce ? 0.86 : 1)
      .animation(
        reduce ? nil : .spring(duration: 0.32, bounce: 0.22), value: configuration.isPressed)
  }
}

struct SavePiece: View {
  let plant: Plant
  var inDetail = false
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let saved = studio.saved.contains(plant.id)
    let button = Button {
      if UIDevice.current.userInterfaceIdiom == .phone {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
      }
      withAnimation(reduce ? nil : .spring(duration: 0.32, bounce: 0.18)) {
        studio.toggleSaved(plant)
      }
    } label: {
      if inDetail {
        HeartMark(saved: saved)
          .font(.system(size: 19, weight: .medium))
          .foregroundStyle(
            saved && studio.lightDetailInk ? Tone.gold : studio.detailInk
          )
          .frame(width: 44, height: 44)
      } else {
        Image(systemName: saved ? "heart.fill" : "heart")
          .font(.system(size: 17, weight: .medium))
          .contentTransition(.symbolEffect(.replace))
          .foregroundStyle(Tone.ink)
          .frame(width: 35, height: 35)
          .background(saved ? Tone.gold : Tone.paper.opacity(0.94), in: Circle())
          .overlay(Circle().stroke(Tone.ink.opacity(0.15)))
          .frame(width: 44, height: 44)
          .contentShape(Rectangle())
      }
    }
    Group {
      if inDetail {
        button.buttonStyle(IconPress())
      } else {
        button
      }
    }
    .accessibilityAddTraits(saved ? .isSelected : [])
    .accessibilityLabel(
      studio.t(saved ? "unsavePiece" : "savePiece") + " · " + plant.copy(studio.lang).name)
  }
}

// Interpolate the actual proposed widths, so search, menus and favourites
// share the same spring even when a native menu replaces its label at once.
private struct FilterWidth: AnimatableModifier {
  var width: CGFloat
  var animatableData: CGFloat {
    get { width }
    set { width = newValue }
  }
  func body(content: Content) -> some View {
    content.frame(width: max(44, width), height: 44)
  }
}

private struct BrowseTools: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Binding var filter: BrowseFilter
  @Binding var showingTraits: Bool
  @FocusState private var searching: Bool
  let total: Int
  let available: CGFloat
  let short: Bool
  @ScaledMetric(relativeTo: .subheadline) private var labelSize: CGFloat = 15
  var search: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass")
      ZStack(alignment: .leading) {
        if filter.query.isEmpty {
          Text(studio.t("find")).translating(studio.letterPhase)
            .foregroundStyle(Tone.ink.opacity(0.45)).lineLimit(1).minimumScaleFactor(0.84)
            .allowsHitTesting(false).accessibilityHidden(true)
        }
        TextField("", text: $filter.query).accessibilityLabel(studio.t("find"))
          .focused($searching)
          .textFieldStyle(.plain).autocorrectionDisabled().textInputAutocapitalization(.never)
          .submitLabel(.search)
      }
      if !filter.query.isEmpty {
        Button {
          filter.query = ""
        } label: {
          Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
        }.accessibilityLabel(
          studio.text([
            "zh": "清空搜索", "en": "Clear search", "it": "Cancella ricerca",
          ]))
      }
      Button {
        searching = false
        showingTraits = true
      } label: {
        HStack(spacing: 5) {
          Image(systemName: filter.traits.ordered.isEmpty ? "tag" : "tag.fill")
            .contentTransition(.symbolEffect(.replace))
          if available >= 330 && filter.query.isEmpty {
            Text(studio.wording("标签", "Tags", "Filtri")).translating(studio.letterPhase)
              .font(.subheadline.weight(.medium)).lineLimit(1).fixedSize()
              .transition(.opacity)
          }
        }.padding(.horizontal, 8).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }.padding(.trailing, -9).accessibilityLabel(studio.traitTitle)
        .accessibilityValue(filter.traits.ordered.map { studio.text($0.label) }.joined(separator: ", "))
    }.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 44)
      .background(Tone.ink.opacity(0.055), in: Capsule())
  }
  private func pill(_ text: String, _ symbol: String, _ active: Bool) -> some View {
    HStack(spacing: 7) {
      Image(systemName: symbol).frame(width: 18)
        .contentTransition(.symbolEffect(.replace))
      if !text.isEmpty {
        Text(text).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.78)
          .id(text).transition(reduce ? .opacity : .opacity.combined(with: .offset(y: 3)))
      }
    }
    .padding(.horizontal, 7)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundStyle(active ? Tone.paper : Tone.ink)
    .background(active ? Tone.ink : Tone.ink.opacity(0.055), in: Capsule())
  }

  private var paletteMenu: some View {
    let title = studio.text(["zh": "绣线颜色", "en": "Thread colour", "it": "Colore del filo"])
    let swatches = studio.colours
    let choice = swatches.first { $0.rgb == filter.shade }
    return Menu {
      Picker(title, selection: $filter.shade) {
        Text(studio.text(["zh": "全部颜色", "en": "All colours", "it": "Tutti i colori"]))
          .tag(nil as Int?)
        ForEach(swatches, id: \.rgb) { swatch in
          Text(studio.text(swatch.name)).tag(Optional(swatch.rgb))
        }
      }
    } label: {
      if let choice {
        Circle().fill(Color(uiColor: choice.uiColor)).frame(width: 23, height: 23)
          .overlay(Circle().stroke(Tone.ink.opacity(0.25)))
          .frame(width: 44, height: 44).background(Tone.ink.opacity(0.09), in: Capsule())
      } else {
        pill("", "paintpalette", false).frame(width: 44, height: 44)
      }
    }.accessibilityLabel(title).accessibilityValue(choice.map { studio.text($0.name) } ?? "")
  }
  private func controls(compact: Bool) -> some View {
    let series = studio.t(filter.collection.isEmpty ? "allSeries" : filter.collection)
    let leaves = studio.t(filter.count == 0 ? "anyLeaves" : filter.count == 2 ? "pair" : "triple")
    let saved = studio.t("favorites")
    let labels = [
      compact && filter.collection.isEmpty ? "" : series,
      compact ? (filter.count == 0 ? "" : String(filter.count)) : leaves,
      compact ? "" : saved,
    ]
    let font = UIFont.systemFont(ofSize: labelSize, weight: .medium)
    var widths: [CGFloat] = labels.map { title in
      title.isEmpty ? 44 : 49 + ceil((title as NSString).size(withAttributes: [.font: font]).width)
    }
    // Leave room for the result count in the smallest iPad split.
    let reserve = 136 + 64 * labelSize / 15
    if compact {
      widths[0] = min(widths[0], max(90, available - reserve - widths[1] - widths[2]))
    }
    // Give each sibling part of the space released by a shorter label.
    // The remaining room goes to the text field.
    let budget = min(available - reserve, compact ? 235 : 465 * labelSize / 15)
    let extra = max(0, min(30, (budget - widths.reduce(0, +)) * 0.16))
    return HStack(spacing: 8) {
      Button {
        withAnimation(reduce ? nil : Tone.resize) {
          studio.comparison = Comparison(active: !studio.comparison.active)
        }
      } label: {
        let showTitle = available > 346 || !compact
        let label = showTitle ? studio.compareTitle : ""
        let textWidth = ceil((label as NSString).size(withAttributes: [.font: font]).width)
        pill(label, "rectangle.split.2x1", studio.comparison.active)
          .modifier(FilterWidth(width: showTitle ? textWidth + 49 : 44))
      }.accessibilityLabel(studio.compareTitle)
        .accessibilityAddTraits(studio.comparison.active ? .isSelected : [])
      Menu {
        Picker(studio.t("allSeries"), selection: $filter.collection) {
          Text(studio.t("allSeries")).tag("")
          ForEach(Set(studio.plants.map(\.collection)).sorted(), id: \.self) { name in
            Text(studio.t(name)).tag(name)
          }
        }
      } label: {
        Color.clear.contentShape(Rectangle())
      }
      .modifier(FilterWidth(width: widths[0] + extra))
      .overlay {
        pill(labels[0], "square.stack", !filter.collection.isEmpty).allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .accessibilityLabel(series)
      Menu {
        Picker(studio.t("anyLeaves"), selection: $filter.count) {
          Text(studio.t("grid")).tag(0)
          Text(studio.t("pair")).tag(2)
          Text(studio.t("triple")).tag(3)
        }
      } label: {
        Color.clear.contentShape(Rectangle())
      }
      .modifier(FilterWidth(width: widths[1] + extra))
      .overlay {
        pill(labels[1], "leaf", filter.count != 0).allowsHitTesting(false).accessibilityHidden(true)
      }
      .accessibilityLabel(leaves)
      Button {
        filter.savedOnly.toggle()
      } label: {
        pill(labels[2], filter.savedOnly ? "heart.fill" : "heart", filter.savedOnly)
          .modifier(FilterWidth(width: widths[2] + extra)).contentShape(Capsule())
      }.accessibilityLabel(saved).accessibilityAddTraits(filter.savedOnly ? .isSelected : [])
      paletteMenu
      Text("\(total) / \(studio.plants.count)").monospacedDigit().foregroundStyle(
        Tone.ink.opacity(0.75)
      )
      .padding(.horizontal, 4).contentTransition(.numericText(value: Double(total)))
    }.fixedSize()
  }

  var body: some View {
    // Change the row arrangement only on resize, never on a language change.
    let compact = available < (short ? 915 : 720) * labelSize / 15
    let stacked = available < (compact ? 640 : 925) * labelSize / 15
    Group {
      if stacked {
        VStack(alignment: .leading, spacing: 8) {
          search
          ScrollView(.horizontal, showsIndicators: false) { controls(compact: compact) }
        }
      } else {
        HStack(spacing: 12) {
          search
          controls(compact: compact)
        }
      }
    }
    .font(.system(size: labelSize, weight: .medium)).padding(.horizontal, 5).padding(.bottom, 5)
    .animation(reduce ? nil : Tone.resize, value: studio.lang)
    .animation(reduce ? nil : Tone.resize, value: filter.collection)
    .animation(reduce ? nil : Tone.resize, value: filter.count)
    .animation(reduce ? nil : Tone.resize, value: filter.savedOnly)
    .animation(reduce ? nil : Tone.resize, value: filter.query.isEmpty)
    .animation(reduce ? nil : Tone.resize, value: total)
  }
}

// Keep both faces mounted while a tile turns so the swap cannot show a blank
// placeholder. Only visible tiles are built by the lazy grid.
struct TileTurn: ViewModifier, Animatable {
  let side: Double
  var progress: Double
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  func body(content: Content) -> some View {
    content
      .environment(\.tileLeaves, progress >= 0.5)
      .environment(\.tileTurning, progress > 0.001 && progress < 0.999)
      .scaleEffect(1 - 0.055 * sin(.pi * progress))
      .rotation3DEffect(
        .radians(CardTurn.angle(at: progress, side: side)),
        axis: (x: 0, y: 1, z: 0), perspective: 0.35)
  }
}
private struct TileLeavesKey: EnvironmentKey {
  static let defaultValue = false
}
private struct TileTurningKey: EnvironmentKey {
  static let defaultValue = false
}
extension EnvironmentValues {
  var tileTurning: Bool {
    get { self[TileTurningKey.self] }
    set { self[TileTurningKey.self] = newValue }
  }
  var tileLeaves: Bool {
    get { self[TileLeavesKey.self] }
    set { self[TileLeavesKey.self] = newValue }
  }
}
private struct TileFaces: View {
  let plant: Plant
  let paperOpacity: CGFloat?
  let variant: Int
  @Environment(\.tileLeaves) private var leaves
  var body: some View {
    ZStack {
      Shot(plant.preview(false), size: 880).opacity(leaves ? 0 : 1)
      Shot(plant.preview(true), size: 880).opacity(leaves ? 1 : 0)
    }.overlay {
      if let paperOpacity {
        CardWash(plant: plant, leaves: leaves, variant: variant, paperOpacity: paperOpacity)
          .allowsHitTesting(false).accessibilityHidden(true)
      }
    }.aspectRatio(0.75, contentMode: .fit)
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .compositingGroup()
      .animation(nil, value: leaves)
  }
}

private struct GridWave: ViewModifier {
  let rank: Int
  let count: Int
  let columns: Int
  let entered: Bool
  let closing: Bool
  @Environment(\.accessibilityReduceMotion) var reduce
  func body(content: Content) -> some View {
    let visible = reduce || (entered && !closing)
    let wave = GridTiming(rank: rank, count: count, columns: columns)
    let timing =
      closing
      ? Animation.timingCurve(0.35, 0, 0.68, 1, duration: 0.31).delay(wave.exitDelay)
      : Animation.spring(duration: 0.56, bounce: 0.14).delay(wave.entryDelay)
    content
      .scaleEffect(visible ? 1 : (closing ? 0.925 : 0.90), anchor: .bottom)
      .offset(x: visible ? 0 : -wave.side * 10, y: visible ? 0 : (closing ? 42 : 52))
      .animation(reduce ? nil : timing, value: visible)
      .opacity(visible ? 1 : 0)
      // The page blend controls overlap. This fade only staggers individual tiles.
      .animation(
        reduce
          ? nil : (closing ? timing : .easeInOut(duration: 0.185).delay(wave.entryDelay * 0.62)),
        value: visible)
  }
}

struct CatalogGrid: View {
  @Environment(\.accessibilityReduceMotion) private var reduce
  let entered: Bool
  @State private var filter = BrowseFilter()
  @State private var showingTraits = false
  @Namespace private var pieces
  @EnvironmentObject var studio: Studio
  var body: some View {
    GeometryReader { geo in
      let margin = max(geo.size.width < 580 ? 14 : 28, (geo.size.width - 1560) / 2)
      let top = PageHeader(geo.size).top(
        studio.immersive, normal: geo.size.height < 510 ? 3 : 10)
      let viewing = studio.comparison.viewing
      ZStack {
        grid(width: geo.size.width - 2 * margin, margin: margin, top: top, short: geo.size.height < 510)
          .safeAreaInset(edge: .bottom, spacing: 0) {
            if studio.comparison.active && !viewing {
              ComparisonTray(pieces: pieces, narrow: geo.size.width < 500)
                .transition(reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
          }
          .opacity(viewing ? 0 : 1)
          .allowsHitTesting(!viewing).accessibilityHidden(viewing)
        if viewing {
          ComparisonBoard(pieces: pieces, top: top)
            .transition(reduce ? .opacity : .opacity.combined(with: .scale(scale: 0.965)))
        }
      }
    }
    .accessibilityAction(.escape, leave)
    .onDisappear { if !showingTraits { studio.comparison = Comparison() } }
    .fullScreenCover(isPresented: $showingTraits) {
      TraitIndex(candidates: candidates, anchor: studio.plants[studio.index].sku,
                 selection: filter.traits) { tags in
        withAnimation(reduce ? .easeOut(duration: 0.16) : Tone.resize) { filter.traits = tags }
      }.environmentObject(studio)
    }
  }
  private var candidates: [Plant] {
    var base = filter
    base.traits = TraitSelection()
    return base.indices(in: studio.catalog, saved: studio.saved).map { studio.plants[$0] }
  }
  private func leave() {
    if studio.comparison.viewing {
      withAnimation(reduce ? nil : .smooth(duration: 0.32)) { studio.comparison.viewing = false }
    } else if studio.comparison.active {
      withAnimation(reduce ? nil : Tone.resize) { studio.comparison = Comparison() }
    } else {
      studio.navigate(.home)
    }
  }
  private func toolbar(width: CGFloat) -> some View {
    let compact = width < 700
    let narrow = width < 520
    return HStack(spacing: width < 380 ? 2 : 8) {
      if width >= 365 {
        Button {
          leave()
        } label: {
          Image(systemName: "arrow.left").frame(width: 44, height: 44)
        }.accessibilityLabel(studio.t("back"))
      }
      ModeSwitch(compact: compact).padding(.leading, width < 365 ? 0 : 4)
      Spacer(minLength: 0)
      LanguageStrip()
      Button {
        leave()
      } label: {
        CloseMark(closing: studio.closingGrid)
      }.buttonStyle(IconPress(tilt: -14)).accessibilityLabel(studio.t("close"))
    }.font(.headline)
      .overlay {
        if !narrow {
          Text(studio.t("grid")).translating(studio.letterPhase)
            .font(Tone.title(width < 780 ? 23 : 26)).lineLimit(1).minimumScaleFactor(0.65)
            .frame(width: max(90, width - (compact ? 400 : 576)))
            .allowsHitTesting(false)
        }
      }
  }
  private func grid(width: CGFloat, margin: CGFloat, top: CGFloat, short: Bool) -> some View {
    let columns = min(6, GalleryLayout.columns(contentWidth: width - 10))
    let closing = studio.closingGrid
    let visible = reduce || (entered && !closing)
    return VStack(spacing: short ? 5 : 12) {
      toolbar(width: width)
        .padding(.top, top).padding(.bottom, short ? 0 : 10)
        .offset(y: visible ? 0 : -12)
        .opacity(visible ? 1 : 0)
        .animation(
          reduce
            ? nil
            : (closing
              ? .easeInOut(duration: 0.23).delay(0.035) : .smooth(duration: 0.29).delay(0.13)),
          value: visible)
      let matches = filter.indices(in: studio.catalog, saved: studio.saved)
      BrowseTools(filter: $filter, showingTraits: $showingTraits,
                  total: matches.count, available: width - 10, short: short)
        .offset(y: visible ? 0 : (closing ? -6 : 12))
        .opacity(visible ? 1 : 0)
        .animation(
          reduce
            ? nil
            : (closing
              ? .smooth(duration: 0.25).delay(0.055) : .smooth(duration: 0.37).delay(0.04)),
          value: visible)
      ScrollViewReader { results in
        PageScroll(margin: margin, indicators: true) {
          Color.clear.frame(height: 0).id("resultsTop")
          if !filter.traits.ordered.isEmpty {
            TraitRibbon(selection: $filter.traits).padding(.horizontal, 5)
              .frame(maxWidth: .infinity, alignment: .leading).transition(.opacity)
          }
          if studio.comparison.active && !studio.comparisonLibrary.groups.isEmpty {
            SavedShelf().transition(.opacity)
          }
          if matches.isEmpty {
            VStack(spacing: 18) {
              let empty = filter.savedOnly && studio.saved.isEmpty
              Image(systemName: empty ? "heart" : "magnifyingglass").font(.largeTitle)
              Text(studio.t(empty ? "noSaved" : "noMatches")).font(Tone.title(22))
                .translating(studio.letterPhase)
                .multilineTextAlignment(.center)
              Button { filter = BrowseFilter() } label: {
                Text(studio.t("resetSearch")).translating(studio.letterPhase)
              }
                .font(.headline).padding(.horizontal, 20).padding(.vertical, 13)
                .background(Tone.gold, in: Capsule())
            }.padding(.top, 66).frame(maxWidth: .infinity)
          }
          LazyVGrid(
            columns: Array(
              repeating: GridItem(.flexible(minimum: 0), spacing: width < 490 ? 14 : 22),
              count: columns), alignment: .leading,
            spacing: 26
          ) {
            ForEach(matches, id: \.self) { i in
              let p = studio.plants[i]
              let rank = matches.firstIndex(of: i) ?? 0
              let side = Double(rank % columns) - Double(min(columns, matches.count) - 1) / 2
              let slot = Int(abs(side))
              Button {
                if studio.comparison.active {
                  withAnimation(reduce ? nil : Tone.resize) { studio.comparison.toggle(i) }
                } else {
                  studio.bridge.selectTile(i, studio)
                }
              } label: {
                VStack(alignment: .leading, spacing: 7) {
                  TileFaces(
                    plant: p, paperOpacity: studio.usesCardField ? studio.cardPaperOpacity : nil,
                    variant: studio.layouts[i]
                  )
                  .overlay(
                    RoundedRectangle(cornerRadius: 14).stroke(
                      (studio.comparison.active ? studio.comparison.order.contains(i) : studio.index == i) ? Tone.gold : .clear, lineWidth: 4)
                  )
                  .background(TileTarget(index: i, studio: studio))
                  .opacity(studio.flying && studio.index == i ? 0 : 1)
                  HStack {
                    Text(p.sku).tracking(1).opacity(0.65)
                    Spacer(minLength: 2)
                    Text(p.copy(studio.lang).symbolism).translating(studio.letterPhase).lineLimit(1)
                      .minimumScaleFactor(0.7)
                  }.font(.caption)
                  Text(p.copy(studio.lang).name).translating(studio.letterPhase).font(Tone.title(17))
                    .lineLimit(2, reservesSpace: true).minimumScaleFactor(0.72)
                    .multilineTextAlignment(.leading).frame(
                      maxWidth: .infinity, alignment: .leading
                    )
                }
              }
              .overlay(alignment: .topTrailing) {
                if studio.comparison.active {
                  if let slot = studio.comparison.order.firstIndex(of: i) {
                    Text(String(slot + 1)).font(.headline.weight(.bold))
                      .frame(width: 32, height: 32).background(Tone.gold, in: Circle()).padding(10)
                      .transition(.scale.combined(with: .opacity)).allowsHitTesting(false)
                  }
                } else {
                  SavePiece(plant: p).padding(5).opacity(studio.flying && studio.index == i ? 0 : 1)
                }
              }
              .disabled(studio.comparison.full && !studio.comparison.order.contains(i))
              .opacity(studio.comparison.full && !studio.comparison.order.contains(i) ? 0.48 : 1)
              .accessibilityAddTraits(studio.comparison.order.contains(i) ? .isSelected : [])
              .modifier(TileTurn(side: side, progress: studio.leaves ? 1 : 0))
              .animation(
                reduce ? nil : .linear(duration: CardTurn.duration).delay(CardTurn.lag(slot)),
                value: studio.leaves
              )
              .modifier(
                GridWave(
                  rank: rank, count: matches.count, columns: columns, entered: entered,
                  closing: closing)
              )
              .transition(reduce ? .opacity : .scale(scale: 0.94).combined(with: .opacity))
            }
          }
          .padding(5).padding(.bottom, columns == 6 ? 20 : 34)
        }
        .scrollDismissesKeyboard(.immediately)
        .animation(reduce ? nil : .smooth(duration: 0.3), value: matches)
        .onChange(of: filter) { _, _ in
          guard !closing else { return }
          // Only a new search/filter resets the list. Saving an item or
          // translating the labels must not throw the reader back to row one.
          results.scrollTo("resultsTop", anchor: .top)
        }
      }
    }.padding(.horizontal, margin)
  }
}

private struct BrandOpening: View, Animatable {
  var departure: Double
  var animatableData: Double {
    get { departure }
    set { departure = newValue }
  }
  @Environment(\.accessibilityReduceMotion) var reduce
  @State private var visible = false
  var body: some View {
    GeometryReader { geo in
      let phone = UIDevice.current.userInterfaceIdiom == .phone && geo.size.height > geo.size.width
      let pose = BrandDeparture(departure * StudioPose.fade, portraitPhone: phone)
      let width = min(350, geo.size.width * 0.42)
      ZStack {
        Tone.paper.opacity(reduce ? 1 - departure : pose.paper)
        StoryMark()
          .foregroundStyle(Color.black)
          .frame(width: width, height: width * 0.26)
          .mask {
            let edge = reduce ? 1.0 : 1 - pose.wipe
            LinearGradient(colors: [.white, .clear],
                           startPoint: UnitPoint(x: 0.5, y: edge * 1.8 - 0.8),
                           endPoint: UnitPoint(x: 0.5, y: edge * 1.8))
          }
          .scaleEffect(visible || reduce ? 1 : 0.96)
          .offset(y: visible || reduce ? 0 : 18)
          .opacity(visible ? 1 : 0)
          .scaleEffect(reduce ? 1 : pose.shrink)
          .offset(y: reduce ? 0 : -geo.size.height * pose.lift)
          .opacity(reduce ? 1 - departure : pose.ink)
          .accessibilityElement(children: .ignore).accessibilityLabel("Tatata")
      }.frame(width: geo.size.width, height: geo.size.height)
        .contentShape(Rectangle())
    }.ignoresSafeArea()
      .allowsHitTesting(departure == 0)
      .onAppear { withAnimation(reduce ? nil : .easeOut(duration: 0.38)) { visible = true } }
  }
}

private struct Lift: ViewModifier {
  let visible: Bool
  let delay: Double
  @Environment(\.accessibilityReduceMotion) var reduce
  func body(content: Content) -> some View {
    content.opacity(visible ? 1 : 0)
      .offset(y: visible || reduce ? 0 : 24)
      .animation(reduce || !visible ? nil : .smooth(duration: 0.54).delay(delay), value: visible)
  }
}
struct ModeSwitch: View {
  @EnvironmentObject var studio: Studio
  @Environment(\.accessibilityReduceMotion) var reduce
  @Namespace private var track
  let compact: Bool
  var body: some View {
    HStack(spacing: 4) {
      ForEach([false, true], id: \.self) { leaf in
        let title = leaf ? studio.leafTitle : studio.potTitle
        Button {
          guard studio.leaves != leaf else { return }
          if UIDevice.current.userInterfaceIdiom == .phone {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.62)
          }
          withAnimation(reduce ? nil : .spring(duration: 0.34, bounce: 0.13)) {
            studio.leaves = leaf
          }
        } label: {
          HStack(spacing: 8) {
            if leaf {
              Image(systemName: "leaf")
            } else {
              PottedIcon().stroke(
                style: StrokeStyle(lineWidth: 1.45, lineCap: .round, lineJoin: .round)
              ).frame(width: 17, height: 17)
            }
            if !compact {
              Text(title).translating(studio.screen == .detail ? 0 : studio.letterPhase).lineLimit(
                1)
            }
          }.font(.system(size: compact ? 16 : 14, weight: .medium))
            .padding(.horizontal, compact ? 0 : 14)
            .frame(minWidth: compact ? 46 : 90, minHeight: 38)
            .foregroundStyle(studio.leaves == leaf ? Tone.paper : Tone.ink)
            .background {
              if studio.leaves == leaf {
                Capsule().fill(Tone.ink).matchedGeometryEffect(id: "selection", in: track)
              }
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }.accessibilityLabel(title)
          .accessibilityAddTraits(studio.leaves == leaf ? .isSelected : [])
      }
    }.padding(.horizontal, 4).padding(.vertical, 1).background(
      Tone.ink.opacity(0.065), in: Capsule()
    ).fixedSize()
  }
}

private struct PottedIcon: Shape {
  func path(in rect: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 3, y: 9.5))
    p.addLine(to: CGPoint(x: 14, y: 9.5))
    p.addLine(to: CGPoint(x: 12.5, y: 16))
    p.addLine(to: CGPoint(x: 4.5, y: 16))
    p.closeSubpath()
    p.move(to: CGPoint(x: 8.5, y: 9.5))
    p.addCurve(
      to: CGPoint(x: 1, y: 2), control1: CGPoint(x: 8.5, y: 4), control2: CGPoint(x: 5, y: 2))
    p.addQuadCurve(to: CGPoint(x: 8.5, y: 8), control: CGPoint(x: 2, y: 8))
    p.addQuadCurve(to: CGPoint(x: 16, y: 1), control: CGPoint(x: 9, y: 1))
    p.addQuadCurve(to: CGPoint(x: 8.5, y: 8), control: CGPoint(x: 15, y: 7))
    return p
  }
}

// Keep shaping, kerning and line wrapping with SwiftUI. Transform only the
// positioned glyphs during a language change, leaving the layout undisturbed.
@available(iOS 18.0, macCatalyst 18.0, *)
private struct LetterMotion: TextRenderer {
  let progress: Double
  let arriving: Bool
  // Horizontal drawing insets can extend the line beyond a narrow scroll view.
  // Reserve only vertical room for the lifted glyphs.
  var displayPadding: EdgeInsets { EdgeInsets(top: 22, leading: 0, bottom: 22, trailing: 0) }
  func draw(layout: Text.Layout, in context: inout GraphicsContext) {
    if progress <= 0.0001 {
      for line in layout { context.draw(line) }
      return
    }
    guard progress < 1 else { return }
    let count = layout.reduce(0) { sum, line in sum + line.reduce(0) { $0 + $1.count } }
    let last = Double(max(count - 1, 1))
    let duration = arriving ? 0.57 : 0.61
    let stagger = arriving ? 0.43 : 0.39
    let sign = arriving ? 1.0 : -1.0
    // Each run has at most one stationary span. Keep its glyphs shaped and
    // draw them together. Fully departed glyphs need no bounds or transform.
    var offset = 0
    for line in layout {
      for run in line {
        defer { offset += run.count }
        var stationary: Int?
        for index in run.indices {
          let i = offset + index - run.startIndex
          let order = Double(i) / last
          let delay = (arriving ? 1 - order : order) * stagger
          if progress <= delay {
            if stationary == nil { stationary = index }
            continue
          }
          if let start = stationary {
            context.draw(run[start..<index])
            stationary = nil
          }
          let t = (progress - delay) / duration
          guard t < 1 else { continue }
          let slice = run[index]
          let rect = slice.typographicBounds.rect
          let weight = t * t * (3 - 2 * t)
          let (sway, lift) = i < Self.paths.count ? Self.paths[i] : Self.path(i)
          let reach = weight * min(23.0, rect.height * 0.54)
          let dx = reach * (0.39 * sway + 0.58 * (order - 0.5))
          let dy = sign * reach * lift
          let angle = weight * sway * (16 * Double.pi / 180)
          let scale = 1 - 0.18 * weight
          let a = scale * cos(angle), b = scale * sin(angle)
          var ink = context
          ink.opacity = 1 - weight
          // Combine rotation and scale about the glyph centre with its offset.
          ink.concatenate(CGAffineTransform(a: a, b: b, c: -b, d: a,
            tx: dx + (1 - a) * rect.midX + b * rect.midY,
            ty: dy + (1 - a) * rect.midY - b * rect.midX))
          ink.draw(slice, options: .disablesSubpixelQuantization)
        }
        if let start = stationary { context.draw(run[start..<run.endIndex]) }
      }
    }
  }

  private static let paths = (0..<256).map(path)
  private static func path(_ i: Int) -> (Double, Double) {
    (sin(Double(i) * 2.39996 + 0.65), 0.83 + 0.24 * cos(Double(i) * 1.61))
  }
}

// Drive glyphs from the modifier so that changing the underlying string
// mid-transition never leaves a new Text with the outgoing renderer's phase.
private struct TranslationEffect: ViewModifier, Animatable {
  var progress: Double
  let arriving: Bool
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  @Environment(\.accessibilityReduceMotion) var reduce
  func body(content: Content) -> some View {
    if #available(iOS 18.0, macCatalyst 18.0, *), !reduce {
      // Retain the same renderer as the text leaves and returns. Swapping
      // view identity here can strand the outgoing renderer at progress 1.
      content.contentTransition(.identity)
        .textRenderer(LetterMotion(progress: progress, arriving: arriving))
        .transition(.identity)
    } else {
      content.opacity(1 - progress)
    }
  }
}
extension View {
  func translating(_ phase: Double) -> some View {
    modifier(TranslationEffect(progress: abs(phase), arriving: phase >= 0))
  }
}

struct ChoiceRail: View {
  let labels: [String]
  let selected: Int
  let phase: Double
  var labelInset: CGFloat = 0
  let select: (Int) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    HStack(spacing: 0) {
      ForEach(labels.indices, id: \.self) { i in
        Button {
          if i != selected { select(i) }
        } label: {
          Text(labels[i]).translating(phase).font(.subheadline.weight(.medium))
            .lineLimit(1).minimumScaleFactor(0.65).padding(.horizontal, labelInset)
            .frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
          .accessibilityAddTraits(i == selected ? .isSelected : [])
      }
    }
    .background {
      GeometryReader { geo in
        let width = geo.size.width / CGFloat(max(1, labels.count))
        Capsule().fill(Tone.paper).shadow(color: .black.opacity(0.12), radius: 2, y: 1)
          .frame(width: width)
          .offset(x: CGFloat(selected) * width)
          .animation(reduce ? nil : .spring(duration: 0.39, bounce: 0.16), value: selected)
      }.allowsHitTesting(false)
    }
    .padding(3).background(Tone.ink.opacity(0.085), in: Capsule())
    .accessibilityElement(children: .contain)
  }
}

private struct WelcomeSettings: View {
  @AppStorage(PlantArrangement.coverKey) private var cover = ""
  @EnvironmentObject private var studio: Studio
  @State private var draft = ""
  @State private var editing = false
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    let copy = studio.menuCopy
    let edit = copy.wording("编辑欢迎语", "Edit greeting", "Modifica saluto")
    VStack(alignment: .leading, spacing: 6) {
      ExhibitionOption("展览欢迎页", "Welcome screen", "Schermata di benvenuto",
                       isOn: $studio.exhibitOptions.welcome)
      if !cover.isEmpty {
        Button {
          cover = ""
        } label: {
          HStack {
            Image(systemName: "arrow.counterclockwise")
            Text(copy.wording("恢复默认封面","Restore original cover","Ripristina copertina"))
              .translating(studio.homeLetterPhase)
          }.frame(minHeight: 44)
        }
      }
      Group {
        Button {
          draft = studio.exhibitOptions.greeting ?? ""
          editing = true
        } label: {
          HStack {
            Text(edit).translating(studio.homeLetterPhase)
            Spacer()
            Text("5 s").monospacedDigit()
            Image(systemName: "pencil")
          }.frame(minHeight: 40).padding(.horizontal, 12)
            .background(Tone.ink.opacity(0.065), in: Capsule())
        }
        .disabled(!studio.exhibitOptions.welcome)
        .opacity(studio.exhibitOptions.welcome ? 1 : 0.46)
      }
      ExhibitionOption("展前播放工作室影集", "Open with studio album", "Apri con l’album dello studio",
                       isOn: $studio.exhibitOptions.studioOpening)
      Button { studio.previewingStudio = true } label: {
        HStack {
          Image(systemName: "play.circle")
          Text(copy.wording("预览影集", "Preview album", "Anteprima album"))
            .translating(studio.homeLetterPhase).lineLimit(1).minimumScaleFactor(0.7)
          Spacer()
          Text(verbatim: String(Int(StudioMoment.seconds) * StudioMoment.allCases.count) + " s").monospacedDigit()
        }.frame(minHeight: 44).padding(.horizontal, 12)
          .background(Tone.ink.opacity(0.065), in: Capsule())
      }
      ExhibitionOption("展前播放光影序章", "Open with light", "Preludio di luce",
                       isOn: $studio.exhibitOptions.lightOpening)
      Button { studio.previewingLight = true } label: {
        HStack {
          Image(systemName: "sun.horizon")
          Text(copy.wording("预览光影序章", "Preview opening in light", "Anteprima del preludio"))
            .translating(studio.homeLetterPhase).lineLimit(1).minimumScaleFactor(0.68)
          Spacer(minLength: 2)
          Text(verbatim: String(Int(LightPrelude.seconds)) + " s").monospacedDigit()
        }.frame(minHeight: 44).padding(.horizontal, 12)
          .background(Tone.ink.opacity(0.065), in: Capsule())
      }.disabled(studio.exhibitionOrder.isEmpty)
    }.font(.subheadline)
      .animation(reduce ? nil : .smooth(duration: 0.32), value: studio.exhibitOptions.welcome)
      .alert(edit, isPresented: $editing) {
        TextField(copy.wording("欢迎来到 Tatata", "Welcome to Tatata", "Benvenuti da Tatata"), text: $draft)
        Button(copy.wording("取消", "Cancel", "Annulla"), role: .cancel) {}
        Button(copy.wording("保存", "Save", "Salva")) {
          studio.exhibitOptions.greeting = String(draft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48))
        }
      } message: {
        Text(copy.wording("最多 48 字。留空使用默认欢迎语。", "Up to 48 characters. Leave blank for the default greeting.",
                          "Fino a 48 caratteri. Lascia vuoto per il saluto predefinito."))
      }
  }
}

private struct ExhibitionWelcome: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @AppStorage(PlantArrangement.coverKey) private var cover = ""
  @AppStorage("tatata.arrangements") private var data = Data()
  @State private var visible = false
  var body: some View {
    let greeting = studio.exhibitOptions.greeting ?? ""
    let title = studio.exhibitFrom.theme.map { studio.text($0.exhibitionTitle) }
    let order = studio.exhibitionOrder
    GeometryReader { geo in
      let span = min(geo.size.width, geo.size.height)
      ZStack {
        Tone.paper.ignoresSafeArea()
        let featured = PlantArrangement.saved(data, plants: studio.plants).first { $0.id == cover }
        let wide = geo.size.width > geo.size.height
        if featured == nil {
          ForEach(0..<2, id: \.self) { i in
            let plant = studio.plants[order.dropFirst(i).first ?? order.first ?? studio.index]
            Shot("leaf-" + plant.sku + ".png", size: 960, fill: false)
              .frame(width: span * 0.48, height: span * 0.54)
              .rotationEffect(.degrees(i == 0 ? -42 : 138))
              .shadow(color: .black.opacity(0.14), radius: 9, y: 8)
              .position(x: geo.size.width * (i == 0 ? 0.06 : 0.94), y: geo.size.height * (i == 0 ? 0.09 : 0.91))
              .scaleEffect(visible || reduce ? 1 : 1.24)
              .animation(reduce ? nil : .smooth(duration: 1.35), value: visible)
              .accessibilityHidden(true)
          }
        }
        let layout = wide ? AnyLayout(HStackLayout(spacing: span * 0.08)) : AnyLayout(VStackLayout(spacing: span * 0.07))
        layout {
          if let featured {
            ArrangementArt(design: featured, branded: false)
              .clipShape(RoundedRectangle(cornerRadius: span * 0.035))
              .shadow(color: Tone.ink.opacity(0.18), radius: span * 0.025, y: span * 0.02)
              .frame(height: geo.size.height * (wide ? 0.73 : 0.43))
              .offset(y: visible || reduce ? 0 : 25)
              .opacity(visible ? 1 : 0)
              .animation(.smooth(duration: reduce ? 0.16 : 0.78), value: visible)
          }
          VStack(spacing: span * 0.05) {
            StoryMark().frame(width: min(250, span * 0.4), height: min(60, span * 0.1))
            if let title, !greeting.isEmpty {
              Text(verbatim: title).font(.headline).translating(studio.homeLetterPhase)
                .lineLimit(1).minimumScaleFactor(0.68)
            } else {
              Capsule().fill(Tone.gold).frame(width: 38, height: 4)
            }
            Text(greeting.isEmpty ? (title ?? studio.wording("欢迎来到植物图鉴", "Welcome to the Botanical Library", "Benvenuti nella biblioteca botanica")) : greeting)
              .font(Tone.title(min(46, span * 0.077))).multilineTextAlignment(.center)
              .lineLimit(4).minimumScaleFactor(0.55).translating(studio.homeLetterPhase)
            Label(studio.wording("轻触浏览", "Tap to explore", "Tocca per esplorare"), systemImage: "hand.tap")
              .font(.subheadline).translating(studio.homeLetterPhase)
          }.frame(width: geo.size.width * (wide && featured != nil ? 0.40 : 0.72))
            .opacity(visible ? 1 : 0).offset(y: visible || reduce ? 0 : 20)
            .animation(.smooth(duration: reduce ? 0.16 : 0.72), value: visible)
        }
      }.foregroundStyle(Tone.ink).contentShape(Rectangle())
        .onTapGesture { studio.enterFromWelcome() }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityAction { studio.enterFromWelcome() }
    }.onAppear { visible = true }
  }
}

// Keep edits local until Apply. The sheet lives above the hosted phone rows
// so refreshing a menu group cannot discard its selection or scroll position.
private struct ShowEditor: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.verticalSizeClass) private var vertical
  @State private var draft: ExhibitionList
  @State private var sorting = false
  init(initial: ExhibitionList) { _draft = State(initialValue: initial) }
  private var motion: Animation { reduce ? .linear(duration: 0.15) : .spring(duration: 0.42, bounce: 0.1) }
  private func text(_ zh: String, _ en: String, _ it: String) -> some View {
    Text(studio.wording(zh,en,it)).translating(studio.letterPhase)
      .lineLimit(1).minimumScaleFactor(0.65)
  }
  private func shift(_ id: String, _ step: Int) -> some View {
    let up = step < 0
    return Button {
      withAnimation(motion) { draft.shift(id, by: step) }
    } label: {
      Image(systemName: up ? "arrow.up" : "arrow.down")
        .frame(width: 40, height: 46).contentShape(Rectangle())
    }
    .disabled(id == (up ? draft.ids.first : draft.ids.last))
    .opacity(id == (up ? draft.ids.first : draft.ids.last) ? 0.22 : 1)
    .accessibilityLabel(up ? studio.wording("上移","Move up","Sposta su") : studio.wording("下移","Move down","Sposta giù"))
  }
  private func row(_ plant: Plant) -> some View {
    let rank = draft.ids.firstIndex(of: plant.id)
    return HStack(spacing: 0) {
      Button {
        withAnimation(motion) { draft.toggle(plant.id) }
      } label: {
        HStack(spacing: 10) {
          Shot(plant.preview(studio.leaves), size: 180)
            .frame(width: 44, height: 58).clipShape(RoundedRectangle(cornerRadius: 8))
          VStack(alignment: .leading, spacing: 3) {
            Text(plant.sku).font(.caption.monospaced()).tracking(1).opacity(0.65)
            Text(plant.copy(studio.lang).name).font(Tone.title(17))
              .translating(studio.letterPhase).multilineTextAlignment(.leading)
              .lineLimit(2).minimumScaleFactor(0.65)
          }
          Spacer(minLength: 0)
          ZStack {
            Circle().fill(rank == nil ? Tone.ink.opacity(0.06) : Tone.gold)
            if let rank {
              Text("\(rank + 1)").font(.subheadline.monospacedDigit().weight(.semibold))
                .contentTransition(.numericText())
            } else { Image(systemName: "plus").font(.footnote) }
          }.frame(width: 32, height: 32)
        }.frame(height: 68).contentShape(Rectangle())
      }.accessibilityAddTraits(rank == nil ? [] : .isSelected)
        .accessibilityHint(rank == nil ? studio.wording("加入清单","Add to playlist","Aggiungi alla scaletta")
                           : studio.wording("移出清单","Remove from playlist","Rimuovi dalla scaletta"))
      if sorting { shift(plant.id,-1); shift(plant.id,1) }
    }.padding(.horizontal, 8)
      .background(rank == nil ? Color.clear : Tone.ink.opacity(0.044), in: RoundedRectangle(cornerRadius: 13))
  }
  var body: some View {
    let ids = studio.plants.map(\.id)
    let works = sorting ? draft.ids.compactMap { id in studio.plants.first { $0.id == id } } : studio.plants
    let compact = vertical == .compact
    VStack(spacing: compact ? 2 : 12) {
      HStack {
        LanguageStrip()
        Spacer()
        Button { studio.editingShow = false } label: {
          Image(systemName: "xmark").frame(width: 44, height: 44)
        }.accessibilityLabel(studio.t("close"))
      }
      if !compact {
        HStack {
          text("展览播放清单","Exhibition playlist","Scaletta della mostra").font(Tone.title(26))
          Spacer()
          Text("\(draft.ids.count) / \(ids.count)").font(.subheadline.monospacedDigit()).contentTransition(.numericText())
        }
      }
      ChoiceRail(labels: [studio.wording("选作品","Select works","Scegli opere"), studio.wording("排顺序","Set order","Ordina")],
                 selected: sorting ? 1 : 0, phase: studio.letterPhase) { index in
        withAnimation(motion) { sorting = index == 1 }
      }
      HStack {
        if sorting {
          if studio.exhibitOptions.shuffled {
            text("随机播放已开启，顺序播放时使用此排列","This order applies when shuffle is off","Ordine usato con riproduzione casuale disattivata")
          } else {
            text("点箭头排序，点作品移除","Use arrows to reorder, tap to remove","Usa le frecce per ordinare, tocca per rimuovere")
          }
        } else {
          text("按选择顺序加入","Added in selection order","In ordine di selezione")
          Spacer()
          Button {
            withAnimation(motion) {
              draft = ExhibitionList(draft.ids.count == ids.count ? [] : draft.ids + ids, available: ids)
            }
          } label: {
            if draft.ids.count == ids.count { text("清空","Clear","Svuota") }
            else { text("全选","Select all","Tutte") }
          }.frame(minHeight: 44)
        }
      }.font(.subheadline).frame(height: 44)
      PageScroll(indicators: true) {
        VStack(spacing: 5) {
          ForEach(works) { plant in row(plant) }
        }
      }.id(sorting).transition(.opacity)
        .overlay {
          if works.isEmpty {
            Button { withAnimation(motion) { sorting = false } } label: {
              text("选择第一款作品","Choose the first work","Scegli la prima opera").padding()
            }
          }
        }
      Button { studio.applyShow(draft) } label: {
        text("保存并使用","Save and use","Salva e usa").font(.headline)
          .frame(maxWidth: .infinity, minHeight: 50).background(Tone.gold, in: Capsule())
      }.disabled(draft.ids.isEmpty).opacity(draft.ids.isEmpty ? 0.45 : 1)
    }.frame(maxWidth: 740).padding(.horizontal, 18).padding(.vertical, compact ? 4 : 16)
      .frame(maxWidth: .infinity)
      .background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).buttonStyle(TouchStyle())
  }
}

private struct ExhibitionCodes: View, Equatable {
  let codes: [ExhibitionOptions.Channel]
  let lang: String
  let phase: Double
  private func wording(_ zh: String, _ en: String, _ it: String) -> String { lang == "zh" ? zh : lang == "it" ? it : en }
  let size: CGSize
  let margin, footer: CGFloat
  private typealias Channel = ExhibitionOptions.Channel
  private func title(_ channel: Channel) -> String {
    switch channel {
    case .website: return wording("官网", "Website", "Sito web")
    case .instagram: return "Instagram"
    case .wechat: return wording("微信", "WeChat", "WeChat")
    case .rednote: return wording("小红书", "REDnote", "REDnote")
    }
  }
  private func tile(_ channel: Channel, side: CGFloat) -> some View {
    let placeholder = channel == .wechat || channel == .rednote
    return VStack(spacing: 0) {
      ZStack {
        if placeholder {
          // Decorative sample only. No encoded data or QR finder patterns.
          Canvas { ctx, bounds in
            let unit = bounds.width / 21
            for y in 0..<21 {
              for x in 0..<21 where (x*29+y*17+x*y*7+x*x*3+y*y)%13 < 7 {
                let r = CGRect(x: CGFloat(x)*unit, y: CGFloat(y)*unit, width: unit*0.88, height: unit*0.88)
                ctx.fill(Path(r), with: .color(Tone.ink.opacity(0.52)))
              }
            }
          }.frame(width: side*0.76, height: side*0.76)
          Text(wording("示意","Demo","Demo")).translating(phase)
            .font(.system(size: side*0.135, weight: .semibold)).padding(3).background(Tone.paper)
        } else if let code = StudioCode.image(.flat, instagram: channel == .instagram) {
          Image(uiImage: code).renderingMode(.template).resizable().interpolation(.none)
        }
      }.frame(width: side, height: side)
      Text(title(channel)).translating(phase)
        .font(.system(size: min(14, max(10,side*0.15)),weight: .medium))
        .lineLimit(1).minimumScaleFactor(0.72).frame(width:side,height:17)
    }.foregroundStyle(Tone.ink)
      .background(Tone.paper, in: RoundedRectangle(cornerRadius: 9))
  }
  var body: some View {
    let wide = size.width >= 780 && size.height >= 620
    let gap: CGFloat = wide ? 14 : 4
    let available = (size.width - 2*margin - 16) / 2
    let side = min(wide ? min(104,size.width*0.105) : footer-20,
                   codes.count == 4 ? (available-gap)/2 : available)
    HStack(spacing: gap) {
      ForEach(codes.indices, id: \.self) { i in
        if i == codes.count / 2 { Spacer(minLength: 0) }
        tile(codes[i], side: max(30,side))
      }
    }.padding(.horizontal,margin).padding(.bottom,wide ? 30 : 3)
  }
}
