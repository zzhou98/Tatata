import QuartzCore
#if !targetEnvironment(macCatalyst)
  import CoreMotion
  import os.signpost
#endif
import SwiftUI
import UIKit

// Use the same anchor on the clipped photograph's sibling during a page transition.
private enum SealLayout {
  static let tilt: CGFloat = 0.21
  static func place(_ stamp: UIImageView, on rect: CGRect) {
    let side = rect.width * 0.28
    stamp.bounds = CGRect(x: 0, y: 0, width: side, height: side)
    stamp.center = CGPoint(x: rect.minX + rect.width * 0.96, y: rect.minY + rect.width * 0.065)
  }
  static func pose(_ stamp: UIImageView, amount: CGFloat) {
    let scale = 0.56 + 0.44 * amount
    stamp.alpha = amount
    stamp.transform = CGAffineTransform(rotationAngle: tilt - (1 - amount) * 0.48)
      .scaledBy(x: scale, y: scale)
  }
}

// The page, its tile and the moving photo share one field. Only photo
// surfaces use an alpha mask, switched in lockstep with the visible face.
struct CardWash: UIViewRepresentable {
  let plant: Plant
  let leaves: Bool?
  let variant: Int
  var interactive = false
  var paperOpacity: CGFloat = 0
  var animatePaper = false
  final class Surface: UIView {
    private let paint = CALayer()
    private let paper = CALayer()
    private let castShadow = CALayer()
    override init(frame: CGRect) {
      super.init(frame: frame)
      // Both layers sit inside the same silhouette. The photo underneath
      // never receives a cream tint, even at the slider's upper limit.
      paper.opacity = 0
      paper.backgroundColor = UIColor(Tone.paper).cgColor
      paint.addSublayer(paper)
      // Preserve the photographed floor shadow over both gradient and ivory.
      // The shared mask keeps the embroidery and the pot itself untouched.
      paint.addSublayer(castShadow)
      layer.addSublayer(paint)
    }
    func setPaper(_ opacity: CGFloat, animated: Bool = false) {
      guard paper.opacity != Float(opacity) else { return }
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      if animated && window != nil && !UIAccessibility.isReduceMotionEnabled {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = paper.presentation()?.opacity ?? paper.opacity
        fade.toValue = Float(opacity)
        fade.duration = 0.46
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        paper.add(fade, forKey: "wash")
      } else {
        paper.removeAnimation(forKey: "wash")
      }
      paper.opacity = Float(opacity)
      CATransaction.commit()
    }
    required init?(coder: NSCoder) { fatalError("Use init(frame:)") }
    private var sku = ""
    private var variant = -1
    private var face: Bool?
    private var interactive = false
    override func layoutSubviews() {
      super.layoutSubviews()
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      alignPaint()
      CATransaction.commit()
    }
    private func alignPaint() {
      // Overscan only the colour. Matching 492 x 656 masks have a 6 x 8
      // pixel margin so the subject stays aligned with the uncropped photo.
      paint.frame =
        face == nil ? bounds : bounds.insetBy(dx: -bounds.width / 80, dy: -bounds.height / 80)
      paper.frame = paint.bounds
      // Leaf maps span the photo. Pot maps start at row 304, plus 8 pixels of bleed.
      let unit = paint.bounds.height / 656
      let leaf = face == true
      castShadow.frame = CGRect(
        x: 0, y: (leaf ? 8 : 312) * unit, width: paint.bounds.width,
        height: (leaf ? 640 : 288) * unit)
      paint.mask?.frame = paint.bounds
    }
    func configure(_ plant: Plant, leaves: Bool?, variant: Int, interactive: Bool = false) {
      let tracking = self.interactive || interactive
      if interactive && !self.interactive { paint.removeAnimation(forKey: "field") }
      self.interactive = interactive
      let sameMask = sku == plant.sku && face == leaves
      guard !sameMask || self.variant != variant else { return }
      let fade = !sku.isEmpty && (sameMask || (face == nil && leaves == nil))
      let field = UIImage(
        named: "field-\(plant.sku)-\(variant)", in: Resources.bundle, compatibleWith: nil)
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      defer { CATransaction.commit() }
      if !sameMask {
        paint.removeAnimation(forKey: "field")
        castShadow.contents = nil
        if let leaves {
          let name = "mask-\(plant.sku)-" + (leaves ? "leaf" : "pot")
          guard let mask = UIImage(named: name, in: Resources.bundle, compatibleWith: nil)?.cgImage
          else {
            paint.contents = nil
            sku = ""
            return
          }
          let silhouette = paint.mask ?? CALayer()
          silhouette.frame = bounds
          silhouette.contents = mask
          paint.mask = silhouette
          let shadowName = "shadow-" + plant.sku + (leaves ? "-leaf" : "")
          castShadow.contents =
            UIImage(
              named: shadowName, in: Resources.bundle, compatibleWith: nil)?.cgImage
        } else {
          paint.mask = nil
        }
      }
      if fade, !tracking, window != nil, !UIAccessibility.isReduceMotionEnabled {
        let transition = CATransition()
        transition.type = .fade
        transition.duration = 0.58
        transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        paint.add(transition, forKey: "field")
      }
      paint.contents = field?.cgImage
      self.variant = variant
      sku = plant.sku
      face = leaves
      alignPaint()
    }
    static func attach(
      to image: UIImageView, plant: Plant, leaves: Bool, variant: Int, opacity: CGFloat,
      paperOpacity: CGFloat, prepare: Bool = false
    ) -> Surface {
      let wash = Surface(frame: image.bounds)
      if opacity > 0 || prepare { wash.configure(plant, leaves: leaves, variant: variant) }
      wash.setPaper(paperOpacity)
      wash.isUserInteractionEnabled = false
      wash.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      wash.alpha = opacity
      image.addSubview(wash)
      return wash
    }
  }
  func makeUIView(context: Context) -> Surface { Surface() }
  func updateUIView(_ view: Surface, context: Context) {
    view.setPaper(paperOpacity, animated: animatePaper)
    view.configure(plant, leaves: leaves, variant: variant, interactive: interactive)
  }
}

private enum CardShadow {
  static func apply(to layer: CALayer) {
    layer.shadowColor = UIColor.brown.cgColor
    layer.shadowOpacity = 0.18
    layer.shadowRadius = 12
    layer.shadowOffset = CGSize(width: 0, height: 9)
  }
}

#if !targetEnvironment(macCatalyst)
  // Core Motion can block while it tears down the device service. Confine
  // all manager access to this serial queue, including diagnostic reads.
  private final class MotionFeed: @unchecked Sendable {
    private let queue = DispatchQueue(label: "Tatata.Motion", qos: .userInitiated)
    private lazy var manager = CMMotionManager()

    func start(rate: Int, deliver: @escaping @MainActor @Sendable (CMDeviceMotion?) -> Void) {
      queue.async { [self] in
        guard manager.isDeviceMotionAvailable else {
          DispatchQueue.main.async { deliver(nil) }
          return
        }
        manager.deviceMotionUpdateInterval = 1 / Double(max(1, rate))
        manager.startDeviceMotionUpdates(to: .main) { sample, error in
          guard sample != nil || error != nil else { return }
          MainActor.assumeIsolated { deliver(sample) }
        }
      }
    }
    func stop() {
      queue.async { [self] in manager.stopDeviceMotionUpdates() }
    }
    func isRunning() async -> Bool {
      await withCheckedContinuation { result in
        queue.async { [self] in result.resume(returning: manager.isDeviceMotionActive) }
      }
    }
  }
#endif

// Keep the spring destination independent of the card passing through the centre.
@MainActor final class FlowView: UIView, UIGestureRecognizerDelegate {
  // Only a card's contents turn in 3D. Sibling planes retain their 2D
  // stacking order, including their seals, corners and shadows.
  private let deck = UIView()
  private var deckOffset = CGPoint.zero
  #if !targetEnvironment(macCatalyst)
    private let motion = MotionFeed()
    private var sampling = false
    private var motionGeneration: UInt64 = 0
    private var reference: CMAttitude?
    private var lastOrientation = UIInterfaceOrientation.unknown
    private var tilt = TiltFilter()
    private var tiltTarget = CGPoint.zero
    private var tiltClock: CADisplayLink?
    private var lastMotion = 0.0
    private var lastReadout = 0.0
    private let tiltLog = OSLog(subsystem: "com.tatatastudio.botanical.library",
                                category: .pointsOfInterest)
    private var previousReport = 0.0
  #endif
  private var pressPoint = CGPoint.zero
  private let selection = UISelectionFeedbackGenerator()
  private var lastTick = 0.0
  private var planes: [UIView] = []
  private var cards: [UIView] = []
  private var pictures: [UIImageView] = []
  private var sideTints: [CALayer] = []
  private var washes: [CardWash.Surface] = []
  private var washesEnabled = false
  private var seals: [UIImageView] = []
  private var sealPhase: Double
  private var sealTarget: Double { studio.showSeal ? 1 : 0 }
  var sealImage: UIImage? { seals.first?.image }
  private let studio: Studio
  private var flickSamples: [(Double,Double,Double,Double)]?
  private var glide = Glide()
  private var link: CADisplayLink?
  private var dragMap = CoverDrag(position: 0, width: 1)
  private var lastMove = 0.0
  private var caught = false
  private let brake = UILongPressGestureRecognizer()
  private var lastTime = 0.0
  private var current: Int
  private var cardWidth = 1.0
  private var dragging = false
  private var sharp: Int?
  private var concealed = false
  private var settledPlane: Int?
  private var previews = [UIImage]()
  private var turns = [CardTurn]()
  private var visibleLeaves = [Bool]()
  private var ready = [Bool]()
  private var turnSlots = [Int]()
  private var turning = false
  private var fingerDown = false
  private var pressure: CGFloat = 1
  private let hold = UILongPressGestureRecognizer()
  private var lastBounds = CGRect.zero
  private var request: Task<Void, Never>?
  private var arrival: Double = 0
  private var holdingArrival = false
  private var sharedCentre = false
  private var fixedCentre = false
  private var sealRelease: Double?
  private var waiting = true
  private var leafMode: Bool
  private var preload: Task<Void, Never>?
  private var generation = 0
  private let pan = UIPanGestureRecognizer()
  private let tap = UITapGestureRecognizer()
  init(_ model: Studio) {
    studio = model
    leafMode = model.leaves
    current = model.index
    sealPhase = model.showSeal ? 1 : 0
    super.init(frame: .zero)
    // The overlapping side cards must fade as one composed carousel.
    layer.allowsGroupOpacity = true
    deck.isUserInteractionEnabled = false
    addSubview(deck)
    glide.position = Double(current)
    glide.target = glide.position
    isAccessibilityElement = true
    accessibilityTraits = [.adjustable, .button]
    let seal = Resources.image("seal.png", 384)
    washesEnabled = model.usesCardField
    for (i, plant) in model.plants.enumerated() {
      let card = UIView()
      let picture = UIImageView()
      let stamp = UIImageView(image: seal)
      // Clip once. Two separately antialiased rounded surfaces expose
      // the paper backing along the outside edge of dark photographs.
      let tint = CALayer()
      tint.backgroundColor =
        washesEnabled
        ? UIColor(white: 0.12, alpha: 0.34).cgColor
        : UIColor(Tone.paper).cgColor
      tint.opacity = 0
      card.layer.cornerCurve = .continuous
      CardShadow.apply(to: card.layer)
      picture.contentMode = .scaleAspectFill
      picture.clipsToBounds = true
      picture.layer.cornerCurve = .continuous
      washes.append(
        CardWash.Surface.attach(
          to: picture, plant: plant, leaves: model.leaves, variant: model.layouts[i],
          opacity: washesEnabled ? 1 : 0, paperOpacity: model.cardPaperOpacity))
      picture.layer.addSublayer(tint)
      sideTints.append(tint)
      card.addSubview(picture)
      card.addSubview(stamp)
      let plane = UIView()
      plane.addSubview(card)
      deck.addSubview(plane)
      planes.append(plane)
      cards.append(card)
      pictures.append(picture)
      seals.append(stamp)
    }
    // A finger can catch a coasting cover before UIKit's pan threshold.
    brake.minimumPressDuration = 0
    brake.cancelsTouchesInView = false
    brake.delegate = self
    brake.addTarget(self, action: #selector(catchGlide(_:)))
    addGestureRecognizer(brake)
    pan.maximumNumberOfTouches = 1
    pan.addTarget(self, action: #selector(drag(_:)))
    tap.addTarget(self, action: #selector(pressed(_:)))
    tap.delegate = self
    pan.delegate = self
    addGestureRecognizer(pan)
    addGestureRecognizer(tap)
    previews = Array(repeating: UIImage(), count: pictures.count)
    turns = Array(repeating: CardTurn(leaves: leafMode), count: pictures.count)
    visibleLeaves = Array(repeating: leafMode, count: pictures.count)
    turnSlots = Array(repeating: 0, count: pictures.count)
    loadSet(animated: false)
    model.bridge.flow = self
    hold.minimumPressDuration = 0.075
    hold.allowableMovement = 12
    hold.cancelsTouchesInView = false
    hold.delegate = self
    hold.addTarget(self, action: #selector(highlight(_:)))
    addGestureRecognizer(hold)
  }
  func gestureRecognizer(
    _ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
  ) -> Bool {
    g === hold || other === hold || g === brake || other === brake
  }
  private var canCatch: Bool {
    studio.tracking.sample != nil && !dragging
      && (abs(glide.velocity) > 0.32 || abs(glide.target - glide.position) > 0.035)
  }
  @objc private func catchGlide(_ gesture: UILongPressGestureRecognizer) {
    switch gesture.state {
    case .began:
      guard canCatch else { return }
      handlePan(.began, translation: 0, velocity: 0)
      caught = true
    case .ended, .failed, .cancelled:
      guard caught else { return }
      handlePan(.cancelled, translation: 0, velocity: 0)
    default: break
    }
  }
  @objc private func highlight(_ g: UILongPressGestureRecognizer) {
    let point = g.location(in: planes[current])
    let rect = planes[current].bounds
    fingerDown = (g.state == .began || (g.state == .changed && fingerDown))
      && !UIAccessibility.isReduceMotionEnabled && !concealed && !dragging
      && !turning && abs(delta(current)) < 0.08 && rect.contains(point)
    if fingerDown {
      pressPoint = CGPoint(
        x: (point.x - rect.midX) / max(1, rect.midX),
        y: (point.y - rect.midY) / max(1, rect.midY))
    }
    if fingerDown || pressure != 1 { startClock() }
  }
  // Apply motion to the deck and individual depth planes only. The original
  // card transforms continue to own pressure, the flip and photo transitions.
  func syncDepth() {
    #if !targetEnvironment(macCatalyst)
      guard window != nil, studio.active, !studio.showingBrand,
            !UIAccessibility.isReduceMotionEnabled else { stopTilt(); return }
      // Keep the photographic source and its neighbours in the same pose
      // throughout the flight, including an early reversal.
      if studio.screen != .home {
        stopTilt(hold: studio.screen == .detail)
        return
      }
      guard studio.parallax else {
        if sampling || (deckOffset != .zero && tiltClock == nil) {
          stopTilt(hold: true)
          requestTilt()
        }
        return
      }
      guard !sampling else { return }
      sampling = true
      motionGeneration &+= 1
      let generation = motionGeneration
      motion.start(rate: window?.windowScene?.screen.maximumFramesPerSecond ?? 60) { [weak self] sample in
        // Samples already enqueued before a stop cannot move the deck or
        // establish the reference for a later enable, even on rapid taps.
        guard let self, self.sampling, self.motionGeneration == generation else { return }
        guard let sample else {
          self.studio.tiltReadout.unavailable = true
          return
        }
        self.followTilt(sample)
      }
    #endif
  }
  func recenterTilt() {
    #if !targetEnvironment(macCatalyst)
      reference = nil
      studio.tiltReadout.point = .zero
    #endif
  }
  private func stopTilt(hold: Bool = false) {
    #if !targetEnvironment(macCatalyst)
      if sampling {
        sampling = false
        motion.stop()
      }
      stopTiltClock()
      tiltTarget = .zero
      reference = nil
      guard !hold else { return }
      tilt = TiltFilter()
      if deckOffset != .zero { applyTilt(.zero) }
    #endif
  }
  #if !targetEnvironment(macCatalyst)
    private var countingMotion = false
    private var motionSamples = 0
    // Console-only exercise. Use the same drag and photo handlers as a
    // real touch, without manufacturing touch events or saving motion data.
    func measureFlicks() async throws {
      guard !UIAccessibility.isReduceMotionEnabled, !studio.settings else { return }
      let original = studio.index
      let span = max(1, cardWidth * CoverDrag.pitch)
      // Exercise cold reverse motion before either direction has been touched.
      for speed in [-2.0, 2, -8, 8, 12, -12] {
        guard studio.active, studio.screen == .home, !dragging else { return }
        let x = -0.18 * span * (speed > 0 ? 1 : -1)
        handlePan(.began, translation:0, velocity:0)
        handlePan(.changed, translation:x, velocity:-speed * span)
        flickSamples = []
        flickSamples?.reserveCapacity(260)
        let began = CACurrentMediaTime()
        handlePan(.ended, translation:x, velocity:-speed * span)
        let origin = glide.position
        let goal = glide.target
        let duration = glide.coast
        try await Task.sleep(for:.seconds(Glide.flickDuration + 0.35))
        let samples = flickSamples ?? []
        flickSamples = nil
        let fast = abs(speed) >= 4
        guard samples.count > 5, glide.position == goal, glide.velocity == 0,
              goal == origin.rounded() + (speed > 0 ? 1 : -1) * (fast ? 2 : 1),
              let end = samples.first(where: { $0.1 == 0 }),
              let mid = samples.first(where: { $0.2 >= began + 1 }) ?? (fast ? nil : samples.last),
              let tail = samples.first(where: { $0.2 >= began + 1.5 }) ?? (fast ? nil : samples.last),
              !fast || zip(samples,samples.dropFirst()).allSatisfy({ $0.1 >= $1.1 && ($1.0 - $0.0)*speed >= 0 })
        else {
          let reversal = zip(samples,samples.dropFirst()).first { $0.1 < $1.1 || ($1.0 - $0.0)*speed < 0 }
          print("Flick failed", speed, origin, goal, glide.position, glide.velocity, samples.count,
                CACurrentMediaTime() - began, String(describing: reversal))
          fflush(stdout)
          return
        }
        let gaps = zip(samples,samples.dropFirst()).map { ($1.3 - $0.3) * 1000 }
        let worst = gaps.indices.max(by: { gaps[$0] < gaps[$1] }) ?? 0
        print("Crossing",speed, samples.first(where: { $0.0.rounded() != origin.rounded() }).map { $0.2 - began } ?? -1, origin, goal)
        print("CoverFrames", speed, gaps.count, gaps.filter { $0 > 12.5 }.count,
              gaps.filter { $0 > 20 }.count, gaps[worst], samples[worst].2 - began,
              (samples[0].2 - began) * 1000)
        let checkpoints = [0.1, 0.3, 0.5, 1.0, 1.5, 1.8].compactMap { time in
          samples.first(where: { $0.2 >= began + time }).map { abs(goal - $0.0) }
        }
        if let closing = samples.last(where: { $0.2 <= end.2 - 0.05 }) {
          print("CoverStop", speed, end.2 - closing.2, abs(goal - closing.0), closing.1)
        }
        print("CoverTravel", speed, checkpoints)
        print("FlickTiming", speed, end.2 - began, abs(goal - mid.0), abs(goal - tail.0))
        print("Flick",speed,goal-origin,duration,samples.count,samples.map { String(format:"%.3f", $0.1) }.joined(separator:","))
        fflush(stdout)
      }
      if studio.index == original { print("Flick complete"); fflush(stdout) }
    }
    func measureHandoffs() async throws {
      guard !UIAccessibility.isReduceMotionEnabled, !studio.settings else { return }
      let original = studio.index
      motionSamples = 0
      countingMotion = true
      defer { countingMotion = false }
      for round in 1...3 {
        guard studio.active, studio.screen == .home, !studio.flying else { return }
        let span = max(1, cardWidth * CoverDrag.pitch)
        handlePan(.began, translation: 0, velocity: 0)
        handlePan(.changed, translation: -0.29 * span, velocity: 0)
        handlePan(.ended, translation: -0.29 * span, velocity: 0)
        try await Task.sleep(for: .milliseconds(35 * round))
        let position = glide.position
        handlePan(.began, translation: 0, velocity: 0)
        let jump = abs(glide.position - position) * span
        handlePan(.changed, translation: 0.30 * span, velocity: 0)
        // The last measured speed still points the previous way.
        handlePan(.ended, translation: 0.30 * span, velocity: -3 * span)
        try await Task.sleep(for: .milliseconds(800))
        guard studio.index == original, studio.tracking.sample == nil, !dragging,
          studio.active, studio.screen == .home else { return }
        studio.navigate(.detail)
        try await Task.sleep(for: .milliseconds(70 + 25 * round))
        let interrupted = studio.flying
        studio.navigate(.home)
        let reversed = studio.flying
        try await Task.sleep(for: .milliseconds(780))
        guard studio.active, studio.screen == .home, studio.returningFrom == nil,
          !studio.flying, !concealed, studio.index == original else { return }
        print("TatataHandoff", round, jump, interrupted, reversed, "home")
        fflush(stdout)
      }
      // Verify both the final switch value and the live sensor lifecycle.
      for enabled in [false, true, false] {
        guard studio.active, studio.screen == .home else { return }
        studio.parallax = enabled
        try await Task.sleep(for: .milliseconds(65))
      }
      try await Task.sleep(for: .milliseconds(500))
      let running = await motion.isRunning()
      let stopped = !running && !sampling && tiltClock == nil && deckOffset == .zero
      let previous = motionSamples
      studio.parallax = true
      try await Task.sleep(for: .milliseconds(560))
      print("TatataMotionRestart", stopped, await motion.isRunning(), motionSamples - previous)
      print("TatataMotionSamples", motionSamples)
      fflush(stdout)
    }
    private func followTilt(_ sample: CMDeviceMotion) {
      guard let scene = window?.windowScene, studio.active, studio.screen == .home,
            studio.parallax, !UIAccessibility.isReduceMotionEnabled else {
        syncDepth()
        return
      }
      if countingMotion { motionSamples += 1 }
      if studio.tiltReadout.unavailable { studio.tiltReadout.unavailable = false }
      let orientation: UIInterfaceOrientation
      if #available(iOS 26, *) { orientation = scene.effectiveGeometry.interfaceOrientation }
      else { orientation = scene.interfaceOrientation }
      if reference == nil || orientation != lastOrientation {
        reference = sample.attitude.copy() as? CMAttitude
        lastOrientation = orientation
        tilt.resume(from: deckOffset)
        tiltTarget = .zero
      }
      guard let reference, let delta = sample.attitude.copy() as? CMAttitude else { return }
      delta.multiply(byInverseOf: reference)
      let q = delta.quaternion
      let sign = q.w < 0 ? -2.0 : 2.0
      let axis: TiltFilter.Orientation
      switch orientation {
      case .landscapeLeft: axis = .left
      case .landscapeRight: axis = .right
      case .portraitUpsideDown: axis = .upsideDown
      default: axis = .portrait
      }
      let travel = studio.tiltStrength.travel(tablet: UIDevice.current.userInterfaceIdiom == .pad)
      // Coalesce sensor callbacks. Only the display clock moves the artwork.
      tiltTarget = TiltFilter.target(x: q.x * sign, y: q.y * sign, z: q.z * sign,
                                     orientation: axis, travel: travel)
      requestTilt()
    }
    private func requestTilt() {
      guard let scene = window?.windowScene, !concealed, !studio.flying else { return }
      if studio.parallax && (dragging || fingerDown) { return }
      let distance = hypot(tiltTarget.x - tilt.offset.x, tiltTarget.y - tilt.offset.y)
      if distance > 0.25 { lastMotion = CACurrentMediaTime() }
      guard tiltClock == nil else { return }
      // The deck may have settled while the menu was still unfolding.
      guard distance > 0.25 else {
        updateTiltIndicator(at: CACurrentMediaTime())
        return
      }
      let clock = CADisplayLink(target: self, selector: #selector(advanceTilt(_:)))
      let cap = Float(scene.screen.maximumFramesPerSecond)
      clock.preferredFrameRateRange = CAFrameRateRange(minimum: min(80, cap), maximum: cap, preferred: cap)
      clock.add(to: .main, forMode: .common)
      tiltClock = clock
    }
    private func updateTiltIndicator(at time: Double) {
      guard studio.settings, time >= studio.menuMotionUntil, time - lastReadout >= 1.0 / 30,
            studio.tiltReadout.point != deckOffset else { return }
      studio.tiltReadout.point = deckOffset
      lastReadout = time
    }
    private func stopTiltClock() {
      tiltClock?.invalidate()
      tiltClock = nil
      tilt.resume(from: deckOffset)
    }
    @objc private func advanceTilt(_ clock: CADisplayLink) {
      guard (!studio.parallax || (!dragging && !fingerDown)), !concealed, !studio.flying, window != nil,
            studio.active, studio.screen == .home else { stopTiltClock(); return }
      let time = clock.targetTimestamp
      let point = tilt.advance(to: tiltTarget, time: time)
      let scale = max(1, traitCollection.displayScale)
      let aligned = CGPoint(x: TiltFilter.aligned(point.x, scale: scale),
                            y: TiltFilter.aligned(point.y, scale: scale))
      if aligned != deckOffset { applyTilt(aligned) }
      updateTiltIndicator(at: time)
      if time - previousReport > 0.12 {
        previousReport = time
        os_signpost(.event, log: tiltLog, name: "CardOffset",
                    "x=%{public}.2f y=%{public}.2f", deck.center.x - bounds.midX,
                    deck.center.y - bounds.midY)
      }
      if (!studio.parallax && aligned == .zero) || time - lastMotion > 0.40 {
        if !studio.parallax && deckOffset != .zero { applyTilt(.zero) }
        stopTiltClock()
      }
    }
  #endif
  private func applyTilt(_ point: CGPoint) {
    deckOffset = point
    UIView.performWithoutAnimation {
      deck.center = CGPoint(x: bounds.midX + point.x, y: bounds.midY + point.y)
      for i in planes.indices where !planes[i].isHidden { adjustDepth(i, delta(i)) }
    }
  }
  private func adjustDepth(_ i: Int, _ distance: Double) {
    let factor = TiltFilter.depth(distance) - 1
    let scale = max(1, traitCollection.displayScale)
    let shift = CGAffineTransform(
      translationX: TiltFilter.aligned(deckOffset.x * factor, scale: scale),
      y: TiltFilter.aligned(deckOffset.y * factor, scale: scale))
    if planes[i].transform != shift { planes[i].transform = shift }
  }
  private func track(_ position: Double) {
    let previous = studio.index
    studio.followCover(position)
    #if !targetEnvironment(macCatalyst)
      if previous != studio.index, UIDevice.current.userInterfaceIdiom == .phone,
        CACurrentMediaTime() - lastTick > 0.085 {
        lastTick = CACurrentMediaTime()
        selection.selectionChanged()
        selection.prepare()
      }
    #endif
  }
  // Retarget an interrupted pan without jumping from the presentation
  // position to a resting slot while the home page is still visible.
  func interruptPan(at index: Int) {
    caught = false
    let velocity = dragging ? 0 : glide.velocity
    dragging = false
    fingerDown = false
    start(glide.position + delta(index), velocity: velocity)
  }
  private var hasActiveMotion: Bool {
    turning || arrival < Arrival.duration || fingerDown || pressure != 1 || sealPhase != sealTarget
  }
  func focusFrame(in window: UIWindow) -> CGRect {
    let w = deck.bounds.height * 0.75
    return deck.convert(
      CGRect(x: deck.bounds.midX - w / 2, y: 0, width: w, height: deck.bounds.height), to: window)
  }
  func displayedFrame(_ index: Int, in window: UIWindow) -> CGRect {
    let card = cards[index]
    // A fullscreen zoom can still be moving when the next tap opens
    // the photo. Start with the visible card, including ancestor transforms.
    if let live = card.layer.presentation(), let root = window.layer.presentation(),
       live.superlayer != nil, !live.isHidden, live.opacity > 0 {
      let rect = live.convert(live.bounds, to: root)
      if !rect.isEmpty, rect.intersects(window.bounds) { return rect }
    }
    return card.convert(card.bounds, to: window)
  }
  func focusedPhoto(_ index: Int, openingDetail: Bool = false) -> UIImage? {
    // A flat moving copy cannot represent an edge-on card. Keep the real
    // carousel running under the page dissolve if the source is in flight.
    guard !dragging, ready[index], leafMode == studio.leaves, sealPhase == sealTarget,
      !turns[index].active, turns[index].showsLeaves == leafMode,
      arrival >= 0.82, abs(delta(index)) < (openingDetail ? 0.5 : 0.012)
    else { return nil }
    fingerDown = false
    // The flight has already captured the pressed size. Settle the concealed
    // original so it is at its resting size when the user comes back.
    pressure = 1
    current = index
    // A side tap can start the flight during the final part of the glide.
    // Let the neighbouring cards finish moving while the deck fades. Snapping
    // the whole deck to its target here displaces the background in one frame.
    if openingDetail && delta(index) != 0 {
      glide.retarget(glide.position + delta(index), speed: glide.velocity, automatic: false, release: false)
      startClock()
    } else {
      glide = Glide(position: Double(index), target: Double(index))
      if hasActiveMotion { startClock() } else { stop() }
    }
    // The bridge hides the source in this same transaction. Render the
    // settled pose once in hideFocus, without exposing a full-size frame.
    // The full-size copy can already be warm even before upgrade() has
    // swapped the 880 px carousel preview. Never decode on the tap path.
    if openingDetail, sharp != index,
       let image = Resources.cached(studio.plants[index].photo(leafMode), 1920) {
      return image
    }
    return pictures[index].image
  }
  func hideFocus(_ hide: Bool) {
    if !hide && fixedCentre && sharedCentre { sealRelease = arrival }
    concealed = hide
    // The bridge already captured the photo. A stationary carousel only
    // needs to hide its centre plane. A press, glide or turn still needs
    // the full layout pass to settle the source behind the flight.
    if hide, settledPlane == current, !hasActiveMotion, delta(current) == 0 {
      UIView.performWithoutAnimation { planes[current].alpha = 0 }
      return
    }
    if !hide && sharp != current { upgrade() }
    render()
  }
  required init?(coder: NSCoder) { fatalError("Use init(_:)") }
  override func didMoveToWindow() {
    super.didMoveToWindow()
    syncDepth()
    if window == nil {
      stop()
      request?.cancel()
    } else if !waiting && (hasActiveMotion || glide.position != glide.target) {
      startClock()
    }
  }
  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch)
    -> Bool
  {
    guard studio.screen == .home, !studio.flying else { return false }
    if gestureRecognizer === brake { return canCatch }
    if gestureRecognizer === tap && (canCatch || caught) { return false }
    if gestureRecognizer === pan { studio.resetIdle() }
    return true
  }
  // Keep the live carousel and its gesture state when rotating the phone.
  // Fade the last side card before the adjacent text column.
  var horizontal = false {
    didSet {
      guard horizontal != oldValue else { return }
      lastBounds = .zero
      setNeedsLayout()
    }
  }
  override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.height > 1, bounds != lastBounds else { return }
    if horizontal {
      let edge = CAGradientLayer()
      edge.frame = bounds.insetBy(dx: 0, dy: -22)
      edge.colors = [UIColor.black.cgColor, UIColor.clear.cgColor]
      edge.startPoint = CGPoint(x: 0.82, y: 0.5)
      edge.endPoint = CGPoint(x: 1, y: 0.5)
      layer.mask = edge
    } else {
      layer.mask = nil
    }
    lastBounds = bounds
    deck.frame = bounds.offsetBy(dx: deckOffset.x, dy: deckOffset.y)
    cardWidth = Double(bounds.height) * 0.75
    let width = CGFloat(cardWidth)
    let radius = min(width * 0.06, 20)
    let rect = CGRect(x: 0, y: 0, width: width, height: bounds.height)
    let path = UIBezierPath(roundedRect: rect, cornerRadius: radius).cgPath
    for i in cards.indices {
      planes[i].bounds = rect
      cards[i].bounds = rect
      cards[i].center = CGPoint(x: rect.midX, y: rect.midY)
      cards[i].layer.cornerRadius = radius
      cards[i].layer.shadowPath = path
      pictures[i].frame = rect
      sideTints[i].frame = rect
      pictures[i].layer.cornerRadius = radius
      SealLayout.place(seals[i], on: rect)
    }
    render()
  }
  private func delta(_ i: Int) -> Double {
    let count = Double(cards.count)
    let d = Double(i) - glide.position
    return d - (d / count).rounded() * count
  }
  private func render() {
    settledPlane = !hasActiveMotion && delta(current) == 0 ? current : nil
    let visibility = sealPhase * sealPhase * (3 - 2 * sealPhase)
    let spread = max(0.44, min(0.56, Double(bounds.width) / cardWidth * 0.125))
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for i in cards.indices {
      let d = delta(i)
      let a = abs(d)
      let card = cards[i]
      let plane = planes[i]
      if a > 4.5 {
        if !plane.isHidden { plane.isHidden = true }
        continue
      }
      if plane.isHidden {
        if washesEnabled { paintCard(i) }
        plane.isHidden = false
        if deckOffset == .zero { plane.transform = .identity }
      }
      if deckOffset != .zero { adjustDepth(i, d) }
      let pose = CoverPose(distance: d, spread: spread)
      let intro = arrival < Arrival.duration ? Arrival(arrival, d, fixedCentre: fixedCentre) : nil
      let openingSpread = intro?.spread ?? 1
      let turn = turns[i]
      let projection =
        turn.active
        ? CardTurn.projection(at: turn.progress, tilt: pose.angle, side: Double(turnSlots[i]))
        : TurnProjection(width: cos(pose.angle), depth: sin(pose.angle), scale: 1, face: 1)
      plane.center = CGPoint(
        x: Double(bounds.midX) + cardWidth * pose.shift * openingSpread,
        y: Double(bounds.midY) + Double(bounds.height) * (intro?.rise ?? 0))
      plane.layer.zPosition = CGFloat(10 - a)
      let reveal = sharedCentre && i == current ? 1 : (intro?.opacity ?? 1)
      plane.alpha = concealed && i == current ? 0 : CGFloat(pose.opacity * reveal)
      let scale =
        CGFloat(pose.scale * (intro?.scale ?? 1) * projection.scale)
        * (i == current ? pressure : 1)
      var transform = CATransform3DIdentity
      transform.m11 = scale * CGFloat(projection.width)
      transform.m22 = scale
      transform.m14 =
        scale * CGFloat(projection.depth / (cardWidth * TurnProjection.cameraDistance))
      if i == current && pressure != 1 && !turn.active {
        let pose = PressPose(x: pressPoint.x, y: pressPoint.y, amount: (1 - pressure) / 0.015)
        var tilt = CATransform3DIdentity
        tilt.m34 = -1 / (3 * cardWidth)
        tilt = CATransform3DRotate(tilt, pose.pitch, 1, 0, 0)
        tilt = CATransform3DRotate(tilt, pose.yaw, 0, 1, 0)
        transform = CATransform3DConcat(transform, tilt)
        card.layer.shadowOffset = CGSize(width: -pose.yaw * 74, height: 9 + pose.pitch * 74)
      } else if card.layer.shadowOffset != CGSize(width: 0, height: 9) {
        card.layer.shadowOffset = CGSize(width: 0, height: 9)
      }
      card.layer.transform = transform
      let arc = 1 - projection.face
      sideTints[i].opacity = Float(0.055 * min(a, 1) + 0.13 * max(0, a - 1) + 0.11 * arc)
      let stamp = seals[i]
      let stampEntry = i == current ? sealRelease.map { Arrival(arrival - $0 + 0.197,0).seal } ?? intro?.seal ?? 1 : intro?.seal ?? 1
      let amount = pose.seal * stampEntry * min(1, projection.face * 3) * visibility
      if stamp.alpha != CGFloat(amount) { stamp.alpha = CGFloat(amount) }
      if amount > 0 {
        let scale = CGFloat(
          (0.78 + 0.22 * pose.seal) * (0.56 + 0.44 * visibility * stampEntry))
        let tilt =
          SealLayout.tilt + CGFloat(d * 0.45 - (1 - visibility * stampEntry) * 0.48)
        stamp.transform = CGAffineTransform(rotationAngle: tilt).scaledBy(x: scale, y: scale)
      }
    }
    CATransaction.commit()
  }
  var arrivalFinished: Bool { !holdingArrival && arrival >= Arrival.duration && !concealed && planes[current].alpha > 0.99 }
  func stageReturn(dismissGrid: Bool, shared: Bool) {
    guard !UIAccessibility.isReduceMotionEnabled, window != nil else { return }
    let settledPhoto = shared && !dismissGrid && concealed && !dragging
      && settledPlane == current && !hasActiveMotion
    waiting = false
    holdingArrival = false
    fixedCentre = !dismissGrid
    sealRelease = nil
    sharedCentre = shared
    arrival = dismissGrid ? -GridLayer.duration * 0.43 :
      (shared ? Arrival.photoStart(flight:studio.bridge.returnDuration) : 0.02)
    lastTime = 0
    // A settled card is already hidden behind the travelling photo.
    // The display link poses the deck on the first frame of the fade.
    // Keep an immediate pose for grid, interrupted and moving returns.
    if !settledPhoto { render() }
    startClock()
  }
  func scrubReturn(_ progress: Double) {
    guard !UIAccessibility.isReduceMotionEnabled else { return }
    sharedCentre = false
    fixedCentre = studio.screen == .detail
    sealRelease = nil
    holdingArrival = true
    arrival = Arrival.scrub(progress)
    render()
  }
  func resumeReturn(cancelled: Bool = false) {
    guard holdingArrival else { return }
    holdingArrival = false
    lastTime = 0
    if cancelled || UIAccessibility.isReduceMotionEnabled {
      sharedCentre = false
      completeArrival()
    } else {
      startClock()
    }
  }
  func replayArrival() {
    guard window != nil, !UIAccessibility.isReduceMotionEnabled, !dragging, !concealed else { return }
    waiting = false
    holdingArrival = false
    sharedCentre = false
    fixedCentre = false
    sealRelease = nil
    arrival = 0
    lastTime = 0
    render()
    startClock()
  }
  private func completeArrival() {
    guard arrival < Arrival.duration else { return }
    waiting = false
    arrival = Arrival.duration
    render()
  }
  private func settleTurns() {
    guard turning else { return }
    turning = false
    for i in turns.indices {
      turns[i] = CardTurn(leaves: leafMode)
      if ready[i], i != sharp { setPreview(i) }
    }
    render()
  }
  private func advanceTurns(_ dt: Double) {
    guard turning else { return }
    if UIAccessibility.isReduceMotionEnabled {
      settleTurns()
      return
    }
    turning = false
    for i in turns.indices where turns[i].active {
      let oldFace = turns[i].showsLeaves
      // Only the tapped face needs to finish early. Keep the surrounding
      // cards on their staggered timeline while this one hands off.
      turns[i].advance(dt, ready: ready[i], opening: pendingDetail?.index == i)
      if turns[i].showsLeaves != oldFace { setPreview(i) }
      if turns[i].active { turning = true }
    }
  }
  // The comparison sheet covers the carousel, but its UIImageViews
  // otherwise retain every decoded face even after the NSCache is trimmed.
  private var parkedPreviews = Set<Int>()
  private var refill: Task<Void, Never>?

  func parkHiddenPreviews() -> Int {
    guard !dragging, !hasActiveMotion, glide.position == glide.target,
          ready.allSatisfy({ $0 }), parkedPreviews.isEmpty else { return 0 }
    for i in cards.indices where planes[i].isHidden && i != current && i != sharp {
      parkedPreviews.insert(i)
      pictures[i].image = nil
      previews[i] = UIImage()
      ready[i] = false
      Resources.discardPreview(studio.plants[i].preview(leafMode), 880)
    }
    return parkedPreviews.count
  }

  func restoreHiddenPreviews() {
    guard !parkedPreviews.isEmpty, refill == nil else { return }
    let token = generation
    refill = Task { [weak self] in
      defer { if self?.generation == token { self?.refill = nil } }
      while let self, self.generation == token, !Task.isCancelled,
            let i = self.parkedPreviews.min(by: { abs(self.delta($0)) < abs(self.delta($1)) }) {
        let path = self.studio.plants[i].preview(self.leafMode)
        guard let photo = await Resources.load(path, 880), self.generation == token,
              !Task.isCancelled else { return }
        self.previews[i] = photo
        self.ready[i] = true
        self.parkedPreviews.remove(i)
        if self.sharp != i { self.setPreview(i) }
        if i == self.current { self.upgrade() }
      }
      if ProcessInfo.processInfo.environment["TATATA_GALLERY_REPLAY"] == "1", let self {
        print("PosterRestored", self.parkedPreviews.count, self.ready.allSatisfy { $0 })
      }
    }
  }

  private func loadSet(animated: Bool) {
    refill?.cancel()
    refill = nil
    parkedPreviews.removeAll()
    request?.cancel()
    preload?.cancel()
    generation += 1
    let token = generation
    let mode = leafMode
    let order = cards.indices.sorted { abs(delta($0)) < abs(delta($1)) }
    sharp = nil
    ready = Array(repeating: false, count: cards.count)
    let flip = animated && !UIAccessibility.isReduceMotionEnabled
    turning = false
    let center = Int(glide.position.rounded())
    for i in cards.indices {
      let slot = wrap(i - center + cards.count / 2, cards.count) - cards.count / 2
      if flip, abs(slot) <= 4 || turns[i].active, pictures[i].image != nil {
        if !turns[i].active { turnSlots[i] = slot }
        turns[i].turn(to: mode, slot: slot)
        if turns[i].active { turning = true }
      } else {
        turns[i] = CardTurn(leaves: mode)
      }
    }
    if turning { startClock() }
    preload = Task { [weak self] in
      for i in order {
        guard let self, !Task.isCancelled else { return }
        let source = self.studio.plants[i].preview(mode)
        guard let photo = await Resources.load(source, 880), !Task.isCancelled,
          self.generation == token
        else { return }
        self.previews[i] = photo
        self.ready[i] = true
        if self.sharp != i && self.turns[i].showsLeaves == mode {
          self.setPreview(i)
          if i == self.current && !self.turning { self.upgrade() }
        }
        // A cold preview may finish after the carousel clock has gone idle.
        if self.pendingDetail?.index == i, self.window != nil { self.startClock() }
      }
      if let self, !self.turning, self.sharp != self.current { self.upgrade() }
      // Warm only the visible opposite faces; the bounded cache can evict them.
      for i in order.prefix(9) {
        guard let self, !Task.isCancelled, self.generation == token else { return }
        _ = await Resources.load(self.studio.plants[i].preview(!mode), 880)
      }
    }
  }
  private func upgrade() {
    guard !turns[current].active, ready[current], visibleLeaves[current] == leafMode else { return }
    request?.cancel()
    let i = current
    let src = studio.plants[i].photo(leafMode)
    request = Task { [weak self] in
      guard let photo = await Resources.load(src, 1920), !Task.isCancelled,
        let self, self.current == i
      else { return }
      if let old = self.sharp, old != i {
        self.pictures[old].image = self.previews[old]
      }
      self.sharp = i
      self.pictures[i].image = photo
    }
  }
  private func setPreview(_ i: Int) {
    pictures[i].image = previews[i]
    visibleLeaves[i] = turns[i].showsLeaves
    if washesEnabled && !planes[i].isHidden { paintCard(i) }
  }
  func refreshVariant(_ i: Int) {
    guard washesEnabled, !planes[i].isHidden else { return }
    paintCard(i)
  }
  private func paintCard(_ i: Int) {
    washes[i].setPaper(studio.cardPaperOpacity)
    washes[i].configure(
      studio.plants[i], leaves: visibleLeaves[i], variant: studio.layouts[i],
      interactive: studio.tracking.sample != nil)
  }
  // Prepare one visible mask at a time after the menu has settled. A
  // tap, a close or a change of scene ends this optional preparation.
  private var prepareWashes: Task<Void, Never>?
  func prepareMenuWashes(open: Bool) {
    prepareWashes?.cancel()
    guard open, !washesEnabled, studio.gradientCards else { return }
    prepareWashes = Task { [weak self] in
      try? await Task.sleep(for: .seconds(PanelStage.opening + 0.05))
      guard let count = self?.washes.count else { return }
      for i in 0..<count {
        // Another setting may have started moving just as the menu settled.
        // Resume after that stroke instead of abandoning every remaining mask.
        while let until = self?.studio.menuMotionUntil, until > CACurrentMediaTime() {
          do { try await Task.sleep(for: .seconds(max(0.01, until - CACurrentMediaTime()))) }
          catch { return }
        }
        guard !Task.isCancelled, let self, self.studio.active, self.studio.settings,
          !self.washesEnabled else { return }
        guard !self.planes[i].isHidden, self.washes[i].alpha == 0 else { continue }
        self.paintCard(i)
        try? await Task.sleep(for: .milliseconds(16))
      }
    }
  }
  private func syncWashes() {
    let enabled = studio.usesCardField
    // A hidden face can wait until it re-enters the deck. Avoid loading
    // all seventeen gradient masks and shadows during a single switch tap.
    if enabled {
      for i in washes.indices where !planes[i].isHidden { paintCard(i) }
    }
    guard enabled != washesEnabled else { return }
    washesEnabled = enabled
    let colour = enabled ? UIColor(white: 0.12, alpha: 0.34).cgColor : UIColor(Tone.paper).cgColor
    let animated = !UIAccessibility.isReduceMotionEnabled
    let visible = washes.indices.filter { !planes[$0].isHidden }
    // Hidden planes can take their final value immediately. Give the
    // visible edge tints the same reversible fade as the masked photos.
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for i in washes.indices {
      let tint = sideTints[i]
      let from = tint.presentation()?.backgroundColor ?? tint.backgroundColor
      tint.removeAnimation(forKey: "washTint")
      tint.backgroundColor = colour
      if planes[i].isHidden {
        washes[i].layer.removeAnimation(forKey: "opacity")
        washes[i].alpha = enabled ? 1 : 0
      } else if animated, let from {
        let fade = CABasicAnimation(keyPath: "backgroundColor")
        fade.fromValue = from
        fade.toValue = colour
        fade.duration = 0.42
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        tint.add(fade, forKey: "washTint")
      }
    }
    CATransaction.commit()
    let update = { for i in visible { self.washes[i].alpha = enabled ? 1 : 0 } }
    if animated {
      UIView.animate(
        withDuration: 0.42, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction],
        animations: update)
    } else {
      UIView.performWithoutAnimation(update)
    }
  }
  func syncSeal() {
    if sealPhase != sealTarget {
      if UIAccessibility.isReduceMotionEnabled {
        sealPhase = sealTarget
        render()
      } else {
        startClock()
      }
    }
  }
  func sync(_ index: Int) {
    syncDepth()
    syncWashes()
    syncSeal()
    if waiting && !studio.showingBrand {
      waiting = false
      if UIAccessibility.isReduceMotionEnabled { completeArrival() } else { startClock() }
    }
    if let pendingDetail, studio.screen != .home || studio.settings
        || studio.leaves != pendingDetail.leaves || index != pendingDetail.index {
      cancelPendingOpen()
    }
    if studio.leaves != leafMode {
      leafMode = studio.leaves
      // The tap and a navigation command may arrive in the same SwiftUI
      // update. Remember where the switch was tapped, not the next screen.
      loadSet(animated: studio.turnFromHome || turning)
    }
    // A screen change only fades the live carousel. Its clock still owns
    // the intro, pressure and flip until the last visible card has settled.
    accessibilityLabel = studio.plants[index].copy(studio.lang).name
    accessibilityValue = "\(index + 1) / \(cards.count)"
    accessibilityHint = studio.t("view")
    guard current != index, !dragging, studio.tracking.sample == nil else { return }
    if studio.screen != .home || concealed {
      if hasActiveMotion { startClock() } else { stop() }
      current = index
      glide = Glide(position: Double(index), target: Double(index))
      render()
      upgrade()
      return
    }
    let distance = delta(index)
    if studio.automatic && abs(distance) > 1.01 && !UIAccessibility.isReduceMotionEnabled {
      // A curated pair can sit eight slots apart. Dissolve directly between the
      // two deck poses instead of sweeping unrelated plants through the centre.
      request?.cancel()
      cancelPendingOpen()
      current = index
      glide = Glide(position: Double(index), target: Double(index))
      if !hasActiveMotion { stop() }
      let fade = CATransition()
      fade.type = .fade
      fade.duration = 0.42
      fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      CATransaction.begin()
      CATransaction.setCompletionBlock { [weak self] in
        Task { @MainActor in
          guard let self, self.current == index else { return }
          self.studio.settled(index)
        }
      }
      deck.layer.add(fade, forKey: "exhibition")
      render()
      CATransaction.commit()
      upgrade()
      return
    }
    start(glide.position + distance, velocity: glide.velocity, auto: studio.automatic)
  }
  private func start(_ goal: Double, velocity: Double, auto: Bool = false, release: Bool = false, sideTap: Bool = false) {
    request?.cancel()
    current = wrap(Int(goal.rounded()), cards.count)
    cancelPendingOpen()
    glide.retarget(goal, speed: velocity, automatic: auto, release: release, sideTap: sideTap,
                   decayPerMillisecond: Double(UIScrollView.DecelerationRate.normal.rawValue))
    if release { lastTime = 0 }
    if UIAccessibility.isReduceMotionEnabled {
      completeArrival()
      settleTurns()
      stop()
      glide = Glide(position: glide.target, target: glide.target)
      render()
      upgrade()
      // sync() also runs inside updateUIView. Never publish another model
      // change during that pass when animations are disabled.
      if auto {
        Task { [weak self] in
          guard let self, self.current == self.studio.index else { return }
          self.studio.settled(self.current)
        }
      }
      return
    }
    startClock()
  }
  private func startClock() {
    if link != nil { return }
    let clock = CADisplayLink(target: self, selector: #selector(step(_:)))
    let maximum = Float(window?.windowScene?.screen.maximumFramesPerSecond ?? 60)
    clock.preferredFrameRateRange = CAFrameRateRange(
      minimum: min(80, maximum), maximum: maximum, preferred: maximum)
    lastTime = 0
    clock.add(to: .main, forMode: .common)
    link = clock
  }
  private func stop() {
    link?.invalidate()
    link = nil
    lastTime = 0
  }
  func dispose() {
    cancelPendingOpen()
    prepareWashes?.cancel()
    stopTilt()
    stop()
    request?.cancel()
    preload?.cancel()
  }
  @objc private func step(_ clock: CADisplayLink) {
    if dragging && !hasActiveMotion { lastTime = clock.targetTimestamp; return }
    let elapsed =
      lastTime > 0 ? max(0, clock.targetTimestamp - lastTime) : clock.targetTimestamp - clock.timestamp
    if !waiting && !holdingArrival {
      arrival = min(Arrival.duration, arrival + max(0, elapsed))
      if !concealed && arrival >= 0.46 { sharedCentre = false }
      if arrival >= Arrival.duration { fixedCentre = false; sealRelease = nil }
    }
    lastTime = clock.targetTimestamp
    let goal: CGFloat = fingerDown ? 0.985 : 1
    pressure += (goal - pressure) * CGFloat(1 - exp(-elapsed * 29))
    if abs(goal - pressure) < 0.0003 { pressure = goal }
    let landed = !dragging && glide.advance(elapsed)
    flickSamples?.append((glide.position, abs(glide.velocity), CACurrentMediaTime(), clock.timestamp))
    // Reverse from the current phase, including during a card turn.
    let step = max(0, elapsed) / 0.30
    sealPhase += min(step, max(-step, sealTarget - sealPhase))
    let done = landed && pressure == goal && sealPhase == sealTarget
    if !dragging && studio.tracking.sample != nil {
      track(glide.position)
      if landed { studio.finishTracking() }
    }
    advanceTurns(min(0.06, max(0, elapsed)))
    render()

    if done && !turning && arrival >= Arrival.duration {
      stop()
      if !fingerDown && sharp != current { upgrade() }
      if glide.automatic { studio.settled(current) }
    }
    if let pending = pendingDetail, !dragging, !fingerDown, canHandOffPhoto,
       leafMode == pending.leaves {
      cancelPendingOpen()
      guard studio.index == pending.index, current == pending.index, studio.active,
            studio.leaves == pending.leaves, !studio.settings, studio.screen == .home,
            !studio.flying, studio.returningFrom == nil else { return }
      if sharp != current && (!done || turning) { upgrade() }
      studio.navigate(.detail)
    }
  }
  // Between two automatic slides the centre point can fall in the gap.
  // During a flip even a centred card can be nearly edge-on.
  private var exhibitionTarget: Int?
  func resumeAfterExhibition() {
    sync(studio.index)
    exhibitionTarget = studio.index
  }
  private var pendingDetail: (index: Int, leaves: Bool)?
  private var pendingPhoto: Task<Void, Never>?
  private func queueDetail(_ index: Int) {
    let leaves = studio.leaves
    guard pendingDetail?.index != index || pendingDetail?.leaves != leaves else { return }
    cancelPendingOpen()
    pendingDetail = (index, leaves)
    let path = studio.plants[index].photo(leaves)
    pendingPhoto = Task { _ = await Resources.load(path, 1920) }
  }
  func cancelPendingOpen() {
    exhibitionTarget = nil
    pendingDetail = nil
    pendingPhoto?.cancel()
    pendingPhoto = nil
  }
  // The title can already describe the next plant while its card is at the
  // side. Hand off once the seal is fully visible, before the spring's tail.
  private var canHandOffPhoto: Bool {
    current == studio.index && abs(delta(current)) <= 0.06 &&
      leafMode == studio.leaves && ready[current] && !turns[current].active &&
      visibleLeaves[current] == leafMode && sealPhase == sealTarget && arrival >= 0.82
  }
  func waitForSelectedFace() -> Bool {
    if exhibitionTarget == studio.index { return false }
    guard !UIAccessibility.isReduceMotionEnabled, !waiting, !dragging, !concealed,
          studio.active, window != nil else { return false }
    // Two actions may arrive before updateUIView has applied the selection.
    // Retarget first so that start() doesn't cancel the new request.
    if current != studio.index || leafMode != studio.leaves { sync(studio.index) }
    guard !canHandOffPhoto else { return false }
    queueDetail(current)
    startClock()
    return true
  }
  private var padGain = 1.0
  func scrollCovers(_ state: UIGestureRecognizer.State, x: Double, velocity: Double) {
    if state == .began {
      let span = Trackpad.span(.openGrid, width: cardWidth)
      padGain = cardWidth * CoverDrag.pitch / span
    }
    // A trackpad can report a high accelerated lift speed. Keep the
    // distance continuous but bound the inertial extension to one slot.
    let limit = dragMap.span * 5.8
    handlePan(state, translation: x * padGain,
              velocity: min(limit, max(-limit, velocity * padGain)))
  }
  @objc private func drag(_ g: UIPanGestureRecognizer) {
    handlePan(
      g.state, translation: Double(g.translation(in: self).x),
      velocity: Double(g.velocity(in: self).x))
  }
  private func handlePan(_ state: UIGestureRecognizer.State, translation: Double, velocity: Double)
  {
    let now = CACurrentMediaTime()
    switch state {
    case .began:
      guard studio.screen == .home else { return }
      cancelPendingOpen()
      studio.pause()
      request?.cancel()
      fingerDown = false
      caught = false
      glide.velocity = 0
      #if !targetEnvironment(macCatalyst)
        if studio.parallax { stopTiltClock() }
      #endif
      dragMap = CoverDrag(position: glide.position, width: cardWidth)
      lastMove = now
      if UIDevice.current.userInterfaceIdiom == .phone { selection.prepare() }
      dragging = true
      // Keep the display link primed between touch-down and release.
      // Touch handlers submit the transforms directly while dragging.
      startClock()
      fallthrough
    case .changed:
      guard dragging, studio.screen == .home else { return }
      dragMap.observe(translation)
      let next = dragMap.position(translation)
      if next == glide.position {
        if state == .began { track(next) }
        return
      }
      if next != glide.position { lastMove = now }
      glide.position = next
      // Commit the layer transforms in the touch event itself. Waiting
      // for the display link can put the cards one frame behind the text.
      render()
      track(next)
    case .ended, .cancelled, .failed:
      guard dragging else { return }
      dragging = false
      caught = false
      if state == .ended { dragMap.observe(translation) }
      let v = state == .ended ? dragMap.speed(velocity, pause: now - lastMove) : 0
      let lastDrawn = glide.position
      if state == .ended { glide.position = dragMap.position(translation) }
      let goal = Glide.landing(position: glide.position, velocity: v)
      start(goal, velocity: v, release: true)
      if lastDrawn != glide.position || hasActiveMotion { render() }
      track(glide.position)
      if UIAccessibility.isReduceMotionEnabled { studio.finishTracking() }
    default: break
    }
  }
  // Hit-test the actual projected artwork, including the visible slices
  // of side cards. Never turn a pull on the page margins into a selection.
  func card(at point: CGPoint, in view: UIView) -> Int? {
    guard !dragging, !concealed, studio.screen == .home, !studio.settings,
      bounds.contains(convert(point, from: view)) else { return nil }
    return cards.indices.filter { i in
      let card = cards[i]
      guard !planes[i].isHidden, planes[i].alpha > 0.1, abs(card.layer.transform.m11) > 0.01
      else { return false }
      let local = card.convert(point, from: view)
      return card.bounds.contains(local)
        && UIBezierPath(roundedRect: card.bounds, cornerRadius: card.layer.cornerRadius).contains(local)
    }.min { abs(delta($0)) < abs(delta($1)) }
  }
  func openCard(_ i: Int) {
    guard studio.screen == .home, !studio.settings, !studio.flying,
      studio.returningFrom == nil, !dragging else { return }
    studio.choose(i)
    if abs(delta(i)) < 0.08 || UIAccessibility.isReduceMotionEnabled {
      studio.navigate(.detail)
    } else {
      start(glide.position + delta(i), velocity: 0)
      queueDetail(i)
    }
  }
  @objc private func pressed(_ g: UITapGestureRecognizer) {
    pressCard(at: g.location(in: self))
  }
  func pressCard(at point: CGPoint) {
    guard studio.screen == .home, !studio.settings, !studio.flying,
          !dragging, !concealed, studio.returningFrom == nil else { return }
    let fromShow = exhibitionTarget == studio.index
    fingerDown = false
    studio.resetIdle()
    if fromShow, let window, focusFrame(in: window).contains(convert(point, to: window)) {
      // Preserve the featured work, even if its geometry changes between
      // touch-down and release. While it turns, use the normal page dissolve
      // if there is no visible front face for the shared-photo transition.
      studio.navigate(.detail)
      return
    }
    cancelPendingOpen()
    guard let i = card(at: point, in: self) else { return }
    if abs(delta(i)) < 0.5 {
      studio.choose(i)
      studio.navigate(.detail)
    } else {
      start(glide.position + delta(i), velocity: glide.velocity, sideTap: true)
      studio.choose(i)
    }
  }
  override func accessibilityIncrement() { studio.choose(current + 1) }
  override func accessibilityDecrement() { studio.choose(current - 1) }
  override func accessibilityActivate() -> Bool {
    studio.navigate(.detail)
    return true
  }
}
struct Flow: UIViewRepresentable {
  @ObservedObject var studio: Studio
  let page: Studio.Screen
  let horizontal: Bool
  // Make the colour input explicit for UIViewRepresentable, including on iOS 17.
  let cardField: CGFloat?
  func makeUIView(context: Context) -> FlowView { FlowView(studio) }
  func updateUIView(_ uiView: FlowView, context: Context) {
    uiView.horizontal = horizontal
    uiView.sync(studio.index)
  }
  static func dismantleUIView(_ uiView: FlowView, coordinator: ()) { uiView.dispose() }
}

// The menu clock stops before the photograph lands. Keep the display-rate
// preference for the flight only. UIKit still owns every interpolated pose.
@MainActor private final class PhotoClock: NSObject {
  private static let trace = ProcessInfo.processInfo.environment["TATATA_SCREEN_SEQUENCE"] == "1"
  private var link: CADisplayLink?
  private weak var photo: UIImageView?
  private var start = 0.0
  private var opening = false
  private var samples: [(Double, CGFloat, CGFloat)] = []
  private var requestTime = 0.0
  private var scheduled = 0.0
  private var origin = CGRect.zero
  func submitted() {
    if Self.trace { scheduled = (CACurrentMediaTime() - requestTime) * 1000 }
  }
  func begin(_ image: UIImageView, opening: Bool, requested: Double) {
    guard let screen = image.window?.windowScene?.screen else { return }
    let cap = Float(screen.maximumFramesPerSecond)
    guard cap > 60 || Self.trace else { return }
    photo = image
    self.opening = opening
    if Self.trace {
      requestTime = requested
      origin = image.frame
      samples.reserveCapacity(84)
    }
    let clock = CADisplayLink(target: self, selector: #selector(step(_:)))
    clock.preferredFrameRateRange = CAFrameRateRange(minimum: cap, maximum: cap, preferred: cap)
    start = CACurrentMediaTime()
    link = clock
    clock.add(to: .main, forMode: .common)
  }
  @objc private func step(_ clock: CADisplayLink) {
    guard let photo, photo.window != nil, CACurrentMediaTime() - start < 1 else {
      stop(cancelled: true)
      return
    }
    guard Self.trace, let layer = photo.layer.presentation() else { return }
    let rect = layer.frame
    samples.append(((CACurrentMediaTime() - start) * 1000, rect.midY, rect.width))
  }
  func stop(cancelled: Bool) {
    link?.invalidate()
    link = nil
    photo = nil
    guard !samples.isEmpty else { return }
    let setup = (start - requestTime) * 1000
    DispatchQueue.global(qos: .utility).async { [samples, opening, setup, scheduled, origin] in
      let locale = Locale(identifier: "en_US_POSIX")
      let values = samples.map { String(format: "%.3f:%.3f:%.3f", locale: locale, $0.0, $0.1, $0.2) }
      if !cancelled, let first = samples.first(where: {
        abs($0.1 - origin.midY) > 0.005 || abs($0.2 - origin.width) > 0.005
      }) {
        print("TatataPhotoStart", opening ? "enter" : "return", setup, scheduled, setup + first.0)
      }
      print("TatataPhoto", opening ? "enter" : "return", cancelled ? "cancelled" : "complete",
            values.joined(separator: " "))
      fflush(stdout)
    }
    samples = []
  }
}

// The original carousel stays mounted under the detail. A temporary photograph
// moves between actual UIKit coordinates, including in Split View.
@MainActor final class PhotoBridge {
  private let photoClock = PhotoClock()
  weak var flow: FlowView?
  private weak var destination: PhotoTarget.Marker?
  // A prepared marker never participates in gestures until its visit starts.
  private(set) weak var upcoming: PhotoTarget.Marker?
  // Synchronous input lock, independent of SwiftUI observation until the
  // destination page is published. UIKit already hides the original card.
  var launchingPhoto: Bool { opening && moving != nil && usedPreparedTarget }
  var returningPhoto: Bool { !opening && moving != nil }
  private(set) var usedPreparedTarget = false
  weak var articleMarker: DetailScrollTarget.Marker?
  private weak var fadingImage: UIImageView?
  private var moving: UIImageView?
  private var movingShadow: UIView?
  private var movingSeal: UIImageView?
  private(set) var returnDuration = PhotoTravel.returnDuration
  private var travelling = false
  private var requested = 0.0
  private var opening = false
  private var pending: Task<Void, Never>?

  let tiles = NSMapTable<NSNumber, TileTarget.Marker>.strongToWeakObjects()

  func overGallery(_ point: CGPoint, in window: UIWindow) -> Bool {
    guard let destination, destination.window === window else { return false }
    let frame = destination.convert(destination.bounds, to: window)
    return frame.contains(point)
  }
  func hasLeftGallery(in window: UIWindow) -> Bool {
    guard let destination, destination.window === window else { return false }
    return destination.convert(destination.bounds, to: window).midX < window.bounds.midX - 20
  }

  func scrollForReplay() {
    var node = articleMarker?.superview
    while let view = node {
      if let scroll = view as? UIScrollView {
        scroll.setContentOffset(CGPoint(x:0,y:max(0,scroll.contentSize.height-scroll.bounds.height)),animated:false)
        return
      }
      node = view.superview
    }
  }
  func selectTile(_ index: Int, _ studio: Studio) {
    guard !studio.flying, studio.screen == .grid else { return }
    studio.choose(index)
    defer { studio.navigate(.home, selectedTile:true) }
    guard !UIAccessibility.isReduceMotionEnabled, let flow, let window = flow.window,
      let source = tiles.object(forKey: NSNumber(value: index)), source.window == window,
      source.canTravel, source.leaves == studio.leaves, source.bounds.width > 0
    else { return }
    requested = CACurrentMediaTime()
    let start = source.convert(source.bounds, to: window)
    let home = flow.convert(flow.bounds, to: window)
    flow.sync(index)
    guard let photo = flow.focusedPhoto(index), home.height > 0 else { return }
    let image = UIImageView(image: photo)
    image.frame = start
    image.clipsToBounds = true
    image.contentMode = .scaleAspectFill
    image.layer.cornerRadius = 14
    image.layer.cornerCurve = .continuous
    image.isUserInteractionEnabled = false
    image.accessibilityElementsHidden = true
    opening = false
    mount(image, in: window, studio: studio)
    returnDuration = PhotoTravel.returnDuration
    travel(flow.focusFrame(in: window), studio)
    studio.flying = moving != nil
  }

  func begin(_ studio: Studio, opening: Bool, requested: Double) {
    self.requested = requested
    returnDuration = PhotoTravel.returnDuration
    if !opening { articleMarker?.stop(visit: studio.detailVisit) }
    usedPreparedTarget = false
    let target = opening ? nil : destination
    articleMarker = nil
    destination = nil
    fadingImage?.removeFromSuperview()
    fadingImage = nil
    let sourceLayer = moving?.layer.presentation()
    let interrupted = sourceLayer?.frame ?? moving?.frame
    let previousDestination = moving?.frame
    let visibleRadius = sourceLayer.map {
      $0.cornerRadius * $0.frame.width / max(1, $0.bounds.width)
    }
    let prior = movingSeal?.layer.presentation()
    let shadowAlpha = movingShadow?.layer.presentation()?.opacity
    let tintAlpha = (moving?.subviews.last as? CardWash.Surface)?.layer.presentation()?.opacity
    finish(studio, immediately: true)
    self.opening = opening
    guard !UIAccessibility.isReduceMotionEnabled, let flow, let window = flow.window else { return }
    let source = target?.returnSource(in: window, visit: studio.detailVisit)
    // Keep the original carousel, seal, colour and shadow together when
    // there's no shared photo. Do not mount a temporary card over the text.
    guard opening || interrupted != nil || source != nil else { return }
    let pressedFrame = opening ? flow.displayedFrame(studio.index, in: window) : .zero
    guard let photo = flow.focusedPhoto(studio.index, openingDetail: opening) else { return }
    let home = flow.convert(flow.bounds, to: window)
    let w = home.height * 0.75
    guard w > 0 else { return }
    let center = flow.focusFrame(in: window)
    if !opening, let interrupted, let previousDestination {
      returnDuration = PhotoTravel.reversedDuration(
        home: center, visible: interrupted, destination: previousDestination)
    }
    let image = UIImageView(image: photo)
    let start = opening && !pressedFrame.isEmpty ? pressedFrame : center
    image.frame = interrupted ?? source?.frame ?? start
    if interrupted == nil, let source, source.clip != source.frame {
      // Only expose pixels that were visible under the fixed detail header.
      let crop = UIView(frame: source.clip.offsetBy(dx: -source.frame.minX, dy: -source.frame.minY))
      crop.backgroundColor = .black
      crop.layer.cornerCurve = .continuous
      image.mask = crop
    }
    image.clipsToBounds = true
    image.contentMode = .scaleAspectFill
    image.layer.cornerCurve = .continuous
    image.layer.cornerRadius = visibleRadius ?? (opening ? min(w * 0.06, 20) : 22)
    image.isUserInteractionEnabled = false
    image.accessibilityElementsHidden = true
    if !opening, let target, target.visit == studio.detailVisit,
      target.macro || target.path != studio.plant.photo(studio.leaves),
      let selected = Resources.cached(target.path, 1920)
    {
      let top = UIImageView(image: selected)
      top.contentMode = .scaleAspectFill
      top.frame = image.bounds
      top.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      if target.macro {
        top.layer.anchorPoint = CGPoint(x: 0.5, y: 0.34)
        top.layer.position = CGPoint(x: image.bounds.midX, y: image.bounds.height * 0.34)
        top.transform = CGAffineTransform(scaleX: 2.35, y: 2.35)
      }
      image.addSubview(top)
    }
    mount(image, in: window, studio: studio)
    // On return the navigation transaction will publish ownership together
    // with the destination. Changing it here first forces an extra layout of
    // the outgoing album. Cold opens still need to hide the pager immediately.
    defer {
      if opening {
        #if targetEnvironment(macCatalyst)
        studio.flying = moving != nil
        #else
        if !launchingPhoto { studio.flying = moving != nil }
        #endif
      }
    }
    if interrupted != nil {
      if let shadowAlpha { movingShadow?.alpha = CGFloat(shadowAlpha) }
      if let tintAlpha { (image.subviews.last as? CardWash.Surface)?.alpha = CGFloat(tintAlpha) }
      if let prior {
        movingSeal?.alpha = CGFloat(prior.opacity)
        movingSeal?.transform = prior.affineTransform()
      }
    }
    if opening {
      // Read the live layout, never a saved rectangle from a previous
      // orientation. If the page is not ready, placed() handles it normally.
      let nextVisit = studio.detailVisit &+ 1
      if let upcoming, upcoming.window === window, upcoming.visit == nextVisit,
         upcoming.path == studio.plant.photo(studio.leaves), !upcoming.macro,
         upcoming.viewport == window.bounds.size, upcoming.superview != nil,
         let rect = upcoming.visibleFrame(in: window, visit: nextVisit) {
        destination = upcoming
        self.upcoming = nil
        usedPreparedTarget = true
        travel(rect, studio)
        return
      }
      pending = Task { [weak self, weak studio] in
        try? await Task.sleep(for: .milliseconds(180))
        guard !Task.isCancelled, let self, let studio, !self.travelling else { return }
        self.finish(studio)
      }
    } else {
      travel(center, studio)
    }
  }
  private func mount(_ image: UIImageView, in window: UIWindow, studio: Studio) {
    moving = image
    if studio.usesCardField {
      let fromCard = opening || studio.screen == .grid
      _ = CardWash.Surface.attach(
        to: image, plant: studio.plant, leaves: studio.leaves,
        variant: studio.layouts[studio.index],
        opacity: fromCard ? 1 : 0, paperOpacity: studio.cardPaperOpacity, prepare: true)
    }
    // Keep the shadow outside the clipped photo, on the same timeline as its frame.
    let shadow = UIView(frame: image.frame)
    shadow.isUserInteractionEnabled = false
    shadow.accessibilityElementsHidden = true
    shadow.layer.shadowPath =
      UIBezierPath(roundedRect: image.bounds, cornerRadius: image.layer.cornerRadius).cgPath
    shadow.layer.cornerCurve = .continuous
    shadow.layer.cornerRadius = image.layer.cornerRadius
    CardShadow.apply(to: shadow.layer)
    shadow.alpha = opening ? 1 : 0
    movingShadow = shadow
    window.addSubview(shadow)
    window.addSubview(image)
    if studio.showSeal {
      let stamp = UIImageView(image: flow?.sealImage)
      stamp.isAccessibilityElement = false
      stamp.isUserInteractionEnabled = false
      SealLayout.place(stamp, on: image.frame)
      SealLayout.pose(stamp, amount: opening ? 1 : 0)
      movingSeal = stamp
      window.addSubview(stamp)
    }
    flow?.hideFocus(true)
  }
  func placed(_ view: PhotoTarget.Marker, _ studio: Studio) {
    if studio.screen == .home, view.visit == studio.detailVisit &+ 1,
       view.window != nil, view.window === flow?.window {
      upcoming = view
      return
    }
    guard studio.screen == .detail, view.visit == studio.detailVisit,
      let window = view.window, window == flow?.window
    else { return }
    destination = view
    if opening, usedPreparedTarget, let image = moving, let rect = view.visibleFrame(in:window,visit:studio.detailVisit),
       ProcessInfo.processInfo.environment["TATATA_RETURN_REPLAY"] == "1" {
      print("GuideDelta",abs(image.frame.midX-rect.midX),abs(image.frame.midY-rect.midY),abs(image.frame.width-rect.width))
    }
    guard opening, let image = moving, window == image.window, !travelling,
      let rect = view.visibleFrame(in: window, visit: studio.detailVisit)
    else { return }
    travel(rect, studio)
  }
  private func travel(_ rect: CGRect, _ studio: Studio) {
    guard let image = moving else { return }
    pending?.cancel()
    let open = opening
    let stamp = movingSeal
    let shadow = movingShadow
    // Scale the complete composited photo. Resizing bounds would make
    // the mask jump to its end size a frame before the picture moves.
    let scale = CGAffineTransform(
      scaleX: rect.width / image.bounds.width,
      y: rect.height / image.bounds.height)
    let targetRadius = open ? 22 : min(rect.width * 0.06, 20)
    let cropped = image.mask != nil
    // Submit positions, clipping and corner radii as one layer transaction.
    // Avoid a synchronous UIKit layout pass over the window at touch time.
    let path = open ? PhotoTravel.enter : PhotoTravel.leave
    let duration = open ? path.duration : returnDuration
    let curve = CAMediaTimingFunction(controlPoints: Float(path.x1), Float(path.y1), Float(path.x2), 1)
    let cap = Float(image.window?.windowScene?.screen.maximumFramesPerSecond ?? 60)
    travelling = true
    photoClock.begin(image, opening: open, requested: requested)
    let epoch = CACurrentMediaTime()
    func animate(_ view: UIView, _ keys: [String], length: Double? = nil, delay: Double = 0,
                 timing: CAMediaTimingFunction? = nil, name: String = "flight", update: () -> Void) {
      let length = length ?? duration
      let layer = view.layer
      let changes = keys.map { key -> CABasicAnimation in
        let track = CABasicAnimation(keyPath: key)
        track.fromValue = layer.value(forKey: key)
        return track
      }
      update()
      for (key, track) in zip(keys, changes) {
        track.toValue = layer.value(forKey: key)
        track.duration = length
      }
      let group = CAAnimationGroup()
      group.animations = changes
      group.beginTime = layer.convertTime(epoch + delay, from: nil)
      group.fillMode = .backwards
      group.duration = length
      group.timingFunction = timing ?? curve
      group.preferredFrameRateRange = CAFrameRateRange(minimum: min(80, cap), maximum: cap, preferred: cap)
      layer.add(group, forKey: name)
    }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    CATransaction.setCompletionBlock { [weak self, weak studio, weak image] in
      MainActor.assumeIsolated {
        guard let self, let studio, let image, self.moving === image else { return }
        self.finish(studio)
      }
    }
    animate(image, ["position", "transform", "cornerRadius"]) {
      image.center = CGPoint(x: rect.midX, y: rect.midY)
      image.transform = scale
      image.layer.cornerRadius = targetRadius / scale.a
    }
    if let shadow {
      animate(shadow, cropped ? ["position", "transform"] : ["position", "transform", "opacity"]) {
        shadow.center = image.center
        shadow.transform = scale
        if !cropped { shadow.alpha = open ? 0 : 1 }
      }
    }
    if let stamp {
      animate(stamp, ["position", "bounds"]) { SealLayout.place(stamp, on: rect) }
    }
    if let crop = image.mask {
      animate(crop, ["position", "bounds", "cornerRadius"]) {
        crop.frame = image.bounds
        crop.layer.cornerRadius = targetRadius / scale.a
      }
    }
    // Keep shorter effects in the same commit, with independent curves.
    // Backwards fill keeps delayed effects at their captured starting pose.
    let fade = CAMediaTimingFunction(name: .easeInEaseOut)
    for overlay in image.subviews {
      animate(overlay, ["opacity"], length: DetailFade.duration(opening: open), timing: fade) {
        overlay.alpha = overlay is CardWash.Surface && !open && studio.usesCardField ? 1 : 0
      }
    }
    if cropped, let shadow {
      animate(shadow, ["opacity"], length: 0.22, delay: 0.16, timing: fade, name: "cropFade") {
        shadow.alpha = 1
      }
    }
    if let stamp {
      let delay = open || stamp.alpha > 0.01 ? 0 : (cropped ? 0.14 : 0.10)
      let turn = open ? CAMediaTimingFunction(name: .easeOut)
                      : CAMediaTimingFunction(controlPoints: 0.21, 0.88, 0.34, 1.17)
      animate(stamp, ["transform", "opacity"], length: open ? 0.24 : 0.32,
              delay: delay, timing: turn, name: "sealPose") {
        SealLayout.pose(stamp, amount: 0)
      }
    }
    CATransaction.commit()
    photoClock.submitted()
  }
  #if !targetEnvironment(macCatalyst)
    // Called only by the opt-in handoff run. Sample the live window while
    // the partially clipped photograph is returning to its card.
    func measureClippedReturn(_ studio: Studio) async throws {
      guard studio.active, studio.screen == .home, !studio.flying,
            UIDevice.current.userInterfaceIdiom == .phone else { return }
      studio.navigate(.detail)
      try await Task.sleep(for: .milliseconds(810))
      guard studio.active, studio.screen == .detail, !studio.flying else { return }
      var ancestor = articleMarker?.superview
      while let view = ancestor {
        if let scroll = view as? UIScrollView {
          scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x,
                                          y: 112 - scroll.adjustedContentInset.top), animated: false)
          break
        }
        ancestor = view.superview
      }
      try await Task.sleep(for: .milliseconds(220))
      guard studio.active, studio.screen == .detail else { return }
      studio.navigate(.home)
      var count = 0
      var maxError: CGFloat = 0
      for _ in 0..<12 {
        try await Task.sleep(for: .milliseconds(24))
        guard let image = moving, image.mask != nil, let frame = image.layer.presentation()?.frame,
              let shadow = movingShadow?.layer.presentation()?.frame else { continue }
        count += 1
        maxError = max(maxError, abs(frame.midX - shadow.midX), abs(frame.midY - shadow.midY),
                       abs(frame.width - shadow.width), abs(frame.height - shadow.height))
        if let seal = movingSeal?.layer.presentation() {
          maxError = max(maxError, abs(seal.position.x - (frame.minX + 0.96 * frame.width)),
                         abs(seal.position.y - (frame.minY + 0.065 * frame.width)))
        }
      }
      try await Task.sleep(for: .milliseconds(510))
      print("TatataClippedReturn", count, maxError,
            studio.screen == .home && !studio.flying && studio.returningFrom == nil)
      fflush(stdout)
    }
  #endif
  func finish(_ studio: Studio, immediately: Bool = false) {
    photoClock.stop(cancelled: immediately)
    pending?.cancel()
    pending = nil
    guard let image = moving else { return }
    travelling = false
    if immediately {
      image.layer.removeAnimation(forKey: "flight")
      image.mask?.layer.removeAnimation(forKey: "flight")
      movingSeal?.layer.removeAnimation(forKey: "flight")
      movingSeal?.layer.removeAnimation(forKey: "sealPose")
      movingShadow?.layer.removeAnimation(forKey: "flight")
      movingShadow?.layer.removeAnimation(forKey: "cropFade")
    }
    moving = nil
    // On return the original is already in UIKit. Reveal it in the same commit
    // that removes all three travelling layers. An image left above the seal
    // for a crossfade would mask the part of it inside the card.
    let fadeIntoDetail = opening && !immediately
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    flow?.hideFocus(false)
    if !opening { flow?.resumeReturn(cancelled:immediately) }

    movingSeal?.removeFromSuperview()
    movingSeal = nil
    movingShadow?.removeFromSuperview()
    movingShadow = nil
    if !fadeIntoDetail { image.removeFromSuperview() }
    CATransaction.commit()
    studio.flying = false
    guard fadeIntoDetail else { return }
    // The SwiftUI detail photograph becomes visible on the next layout pass.
    fadingImage = image
    UIView.animate(withDuration: 0.09, animations: { image.alpha = 0 }) { _ in
      image.removeFromSuperview()
    }
  }
}

// The photo may already have left the lazy stack. Keep a marker on the
// article itself so back can stop inertia before measuring any shared image.
struct DetailScrollTarget: UIViewRepresentable {
  let studio: Studio
  let visit: UInt64
  let active: Bool
  final class Marker: UIView {
    var visit: UInt64 = 0
    func stop(visit: UInt64) {
      guard self.visit == visit, window != nil else { return }
      var ancestor = superview
      while let view = ancestor {
        if let scroll = view as? UIScrollView {
          if #available(iOS 17.4, macCatalyst 17.4, *) {
            // Stopping a stationary article can force a synchronous layout.
            // Keep the stop for momentum and animated changes of offset.
            guard scroll.isTracking || scroll.isDragging || scroll.isDecelerating ||
                  scroll.isZooming || scroll.isZoomBouncing || scroll.isScrollAnimating ||
                  (scroll.layer.presentation()?.bounds.origin ?? scroll.contentOffset) != scroll.contentOffset
            else { return }
            scroll.stopScrollingAndZooming()
          } else {
            scroll.setContentOffset(scroll.contentOffset, animated: false)
          }
          return
        }
        ancestor = view.superview
      }
    }
  }
  func makeUIView(context: Context) -> Marker {
    let marker = Marker()
    marker.visit = visit
    marker.isUserInteractionEnabled = false
    return marker
  }
  func updateUIView(_ marker: Marker, context: Context) {
    guard active, studio.screen == .detail, studio.detailVisit == visit else { return }
    studio.bridge.articleMarker = marker
  }
}

struct PhotoTarget: UIViewRepresentable {
  let studio: Studio
  let visit: UInt64
  let active: Bool
  let path: String
  let macro: Bool
  final class Marker: UIView {
    weak var studio: Studio?
    var visit: UInt64 = 0
    var path = ""
    var macro = false
    var viewport: CGSize = .zero
    func visibleFrame(in window: UIWindow, visit: UInt64) -> CGRect? {
      guard let source = returnSource(in: window, visit: visit), source.frame == source.clip else {
        return nil
      }
      return source.frame
    }
    func returnSource(in window: UIWindow, visit: UInt64) -> (frame: CGRect, clip: CGRect)? {
      guard self.visit == visit, self.window === window else { return nil }
      let rect = convert(bounds, to: window)
      var viewport = window.bounds
      var ancestor = superview
      while let view = ancestor {
        if let scroll = view as? UIScrollView {
          viewport = viewport.intersection(scroll.convert(scroll.bounds, to: window))
        }
        ancestor = view.superview
      }
      guard let clip = PhotoTravel.source(rect, in: viewport) else { return nil }
      return (rect, clip)
    }
    override func layoutSubviews() {
      super.layoutSubviews()
      viewport = window?.bounds.size ?? .zero
      if let studio { studio.bridge.placed(self, studio) }
    }
    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window != nil { setNeedsLayout() }
    }
  }
  func makeUIView(context: Context) -> Marker {
    let v = Marker()
    v.isUserInteractionEnabled = false
    v.studio = studio
    v.visit = visit
    return v
  }
  func updateUIView(_ uiView: Marker, context: Context) {
    let changed = uiView.path != path || uiView.macro != macro
    uiView.path = path
    uiView.macro = macro
    if active || changed { uiView.setNeedsLayout() }
  }
}

struct TileTarget: UIViewRepresentable {
  let index: Int
  let studio: Studio
  @Environment(\.tileLeaves) private var leaves
  @Environment(\.tileTurning) private var turning
  final class Marker: UIView {
    var canTravel = false
    var leaves = false
  }
  func makeUIView(context: Context) -> Marker {
    let view = Marker()
    view.isUserInteractionEnabled = false
    return view
  }
  func updateUIView(_ uiView: Marker, context: Context) {
    uiView.canTravel = !turning
    uiView.leaves = leaves
    studio.bridge.tiles.setObject(uiView, forKey: NSNumber(value: index))
  }
}
