"""Run the real menu in a separate Catalyst app and verify its presentation layers."""
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile

native = Path(__file__).resolve().parents[1]
os.environ.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")
probe = r"""
@MainActor private struct MenuSample: UIViewRepresentable {
  static var views = [PanelStage: UIView]()
  static weak var paper: CALayer?
  static weak var indicator: UIView?
  static var titleProgress: Double?
  static func trackTitle(_ progress: Double, _ tracked: Bool) {
    if tracked { titleProgress = progress }
  }
  var stage: PanelStage? = nil
  func makeUIView(context: Context) -> UIView {
    let v = UIView()
    v.isUserInteractionEnabled = false
    if let stage { Self.views[stage] = v } else { Self.indicator = v }
    return v
  }
  func updateUIView(_ uiView: UIView, context: Context) {}
}

@MainActor private final class MenuMonitor: NSObject {
  var indicatorFade = [Float]()
  var openingOnly = false
  var samples = [PanelStage: [(CGFloat, CGFloat)]]()
  var paperFrames = [(CGFloat,CGFloat,CGFloat)]()
  var windowTops = [CGFloat]()
  var footerGaps = [CGFloat]()
  @objc func tick(_ link: CADisplayLink) {
    if let layer = MenuSample.paper?.presentation(), let host = layer.superlayer {
      let rect = layer.convert(layer.bounds, to: host)
      paperFrames.append((rect.minY, rect.height, CGFloat(layer.opacity)))
      // The paper is a plain sublayer. Its parent belongs to the persistent
      // panel view, even when SwiftUI has detached a hidden row marker.
      if let root = MenuSample.paper?.superlayer?.delegate as? UIView {
        recordTop(layer, in: root.window)
      } else if let window = MenuSample.views[.appearance]?.window {
        recordTop(layer, in: window)
      }
    }
    // A just-mounted SwiftUI background marker has identity coordinates
    // until the presentation tree commits. In the opening test the paper
    // leads every row, so sample from its first visible frame.
    if openingOnly && (paperFrames.last?.2 ?? 0) <= 0 { return }
    if var layer = MenuSample.indicator?.layer.presentation() {
      var alpha = layer.opacity
      while let parent = layer.superlayer {
        alpha *= parent.opacity
        layer = parent
      }
      indicatorFade.append(alpha)
    }
    for (stage, view) in MenuSample.views {
      guard let layer = view.layer.presentation(),
            let window = view.window?.layer.presentation() else { continue }
      let rect = layer.convert(layer.bounds, to: window)
      var alpha: CGFloat = 1
      var ancestor: CALayer? = layer
      // SwiftUI can detach a marker while rebuilding a hidden subtree.
      // Coordinate conversion is valid only within one presentation tree.
      while let current = ancestor, current.model() !== window.model() {
        if current.isHidden { alpha = 0 }
        alpha *= CGFloat(current.opacity)
        ancestor = current.superlayer
      }
      guard ancestor != nil, !layer.bounds.isEmpty else { continue }
      if stage == .footer && alpha > 0.99, let paper = MenuSample.paper?.presentation() {
        let back = paper.convert(paper.bounds, to: window)
        footerGaps.append(back.maxY - rect.maxY)
      }
      samples[stage, default: []].append((rect.minY, alpha))
    }
  }
  private func recordTop(_ layer: CALayer, in window: UIWindow?) {
    guard let root = window?.layer.presentation() else { return }
    var parent: CALayer? = layer
    while let node = parent, node.model() !== root.model() { parent = node.superlayer }
    guard parent != nil else { return }
    windowTops.append(layer.convert(layer.bounds, to: root).minY)
  }
  func check() {
    var passed = true
    guard let last = paperFrames.last, last.1 > 0 else { exit(2) }
    let top = paperFrames.map { abs($0.0) }.max() ?? .infinity
    let moving = paperFrames.filter { $0.2 > 0.03 && $0.2 < 0.97 }
    let scaleError = moving.map { abs($0.1 / last.1 - (0.46 + 0.54 * $0.2)) }.max() ?? .infinity
    print("Fixed top", top, "moving frames", moving.count, "scale error", scaleError)
    let drift = (windowTops.max() ?? .infinity) - (windowTops.min() ?? 0)
    print("Window top drift", drift, "connected samples", windowTops.count, "of", paperFrames.count)
    if drift > 0.5 || windowTops.count < paperFrames.count - 5 { passed = false }
    if top > 0.01 || moving.count < 4 || scaleError > 0.01 { passed = false }
    var direction = 0
    var turns = 0
    for (a, b) in zip(paperFrames, paperFrames.dropFirst()) where abs(b.1 - a.1) > 0.01 {
      let next = b.1 > a.1 ? 1 : -1
      if next != direction { turns += 1 }
      direction = next
    }
    print("Expected five strokes, observed", turns)
    if turns != 5 { passed = false }
    for stage: PanelStage in [.title, .exhibition, .gradient, .appearance, .footer] {
      let frames = samples[stage] ?? []
      guard let last = frames.last, last.1 > 0.99 else {
        print("Missing settled frame", stage)
        passed = false
        continue
      }
      let moving = frames.filter { $0.1 > 0.03 && $0.1 < 0.97 }
      // A delayed fade must never run with the offset already at its endpoint.
      let error = moving.map { abs($0.0 - last.0 + (1 - $0.1) * stage.travel) }.max() ?? .infinity
      print(stage, moving.count, "samples, maximum position error in points", error)
      if moving.count < 4 || error > 1 { passed = false }
    }
    fflush(stdout)
    exit(passed ? 0 : 1)
  }
}

@MainActor private func checkStory(_ studio: Studio) async {
  let index = studio.index
  let visit = studio.detailVisit
  let leaves = studio.leaves
  studio.openStory()
  try? await Task.sleep(for: .milliseconds(330))
  let p = studio.story.progress
  studio.closeStory()
  try? await Task.sleep(for: .milliseconds(95))
  let closed = studio.screen == .home || (studio.story.closing && studio.story.progress < p)
  guard p > 0.1, p < 0.65, closed else { exit(44) }
  try? await Task.sleep(for: .milliseconds(680))
  guard studio.screen == .home, studio.story.progress == 0 else { exit(45) }
  studio.openStory()
  try? await Task.sleep(for: .milliseconds(3340))
  guard studio.screen == .story, studio.story.progress == 1 else { exit(46) }
  studio.closeStory()
  try? await Task.sleep(for: .milliseconds(1590))
  guard studio.screen == .home, studio.index == index, studio.leaves == leaves,
        studio.detailVisit == visit, !studio.flying else { exit(47) }
  print("Brand story interrupted",p,closed,"and restored original card")
  fflush(stdout)
}

@MainActor private func checkCardChange(_ studio: Studio) async {
  guard studio.bridge.flow != nil else { exit(40) }
  let original = studio.index
  let visit = studio.detailVisit
  let count = studio.plants.count
  for (slot, pause) in [0, 60, 85].enumerated() {
    let next = wrap(studio.index + (slot == 2 ? -2 : 1), count)
    let path = studio.plants[next].photo(studio.leaves)
    Resources.cache.removeObject(forKey: "\(path)-1920" as NSString)
    studio.choose(next)
    if pause > 0 { try? await Task.sleep(for: .milliseconds(pause)) }
    let start = CACurrentMediaTime()
    studio.navigate(.detail)
    while studio.screen == .home && CACurrentMediaTime() - start < 1 {
      try? await Task.sleep(for: .milliseconds(5))
    }
    let delay = CACurrentMediaTime() - start
    let flying = studio.flying
    let full = studio.bridge.usesFullSizePhoto(path)
    print("Explore during selection", pause, "ms", delay, "flight", flying, "full", full, "correct", studio.index == next)
    fflush(stdout)
    try? await Task.sleep(for: .milliseconds(125))
    studio.navigate(.home)
    let returning = studio.flying
    while (studio.flying || studio.returningFrom != nil) && CACurrentMediaTime() - start < 2 {
      try? await Task.sleep(for: .milliseconds(8))
    }
    print("Return after selection", returning, studio.screen == .home, studio.detailVisit - visit)
    fflush(stdout)
    guard flying, full, returning, delay < 0.42, studio.index == next,
          studio.screen == .home, !studio.flying, studio.returningFrom == nil,
          studio.detailVisit == visit &+ UInt64(slot + 1) else { exit(41) }
  }
  guard studio.index == original else { exit(42) }
  studio.choose(original + 1)
  studio.navigate(.detail)
  studio.menu(true)
  try? await Task.sleep(for: .milliseconds(760))
  print("Settings after selection", studio.settings, studio.screen == .home)
  fflush(stdout)
  guard studio.settings, studio.screen == .home, studio.detailVisit == visit &+ 3,
        !studio.flying else { exit(43) }
  studio.menu(false)
  studio.choose(original)
  try? await Task.sleep(for: .milliseconds(760))
}

@MainActor private func checkRapidNavigation(_ studio: Studio) async {
  guard let deck = studio.bridge.flow else { exit(34) }
  let originalMode = studio.leaves
  let openingVisit = studio.detailVisit
  studio.navigate(.detail)
  try? await Task.sleep(for: .milliseconds(95))
  guard studio.flying else { exit(35) }
  let reverse = CACurrentMediaTime()
  studio.navigate(.home)
  while (studio.flying || studio.returningFrom != nil) && CACurrentMediaTime() - reverse < 1 {
    try? await Task.sleep(for: .milliseconds(8))
  }
  let elapsed = CACurrentMediaTime() - reverse
  print("Interrupted after 95 ms, return seconds", elapsed)
  fflush(stdout)
  try? await Task.sleep(for: .milliseconds(620))
  let photo = studio.plant.photo(!originalMode)
  Resources.cache.removeObject(forKey: "\(photo)-1920" as NSString)
  studio.leaves.toggle()
  try? await Task.sleep(for: .milliseconds(140))
  let duringTurn = CACurrentMediaTime()
  deck.openCard(studio.index)
  while studio.screen == .home && CACurrentMediaTime() - duringTurn < 1 {
    try? await Task.sleep(for: .milliseconds(8))
  }
  let flying = studio.flying
  let untilFlight = CACurrentMediaTime() - duringTurn
  let fullSize = studio.bridge.usesFullSizePhoto(photo)
  print("Mid-flip launch", flying, untilFlight, studio.detailVisit - openingVisit, "full size", fullSize)
  fflush(stdout)
  try? await Task.sleep(for: .milliseconds(840))
  guard studio.screen == .detail, studio.detailVisit == openingVisit &+ 2,
        !studio.flying, studio.leaves != originalMode else { exit(36) }
  studio.navigate(.home)
  try? await Task.sleep(for: .milliseconds(860))
  studio.leaves = originalMode
  try? await Task.sleep(for: .milliseconds(110))
  deck.openCard(studio.index)
  studio.menu(true)
  try? await Task.sleep(for: .milliseconds(850))
  print("Menu overtook flip", studio.screen == .home && studio.settings)
  fflush(stdout)
  guard studio.screen == .home, studio.settings, !studio.flying,
        studio.detailVisit == openingVisit &+ 2 else { exit(37) }
  studio.menu(false)
  try? await Task.sleep(for: .milliseconds(390))
  studio.leaves.toggle()
  try? await Task.sleep(for: .milliseconds(120))
  deck.openCard(studio.index)
  studio.leaves = originalMode
  try? await Task.sleep(for: .milliseconds(800))
  guard studio.screen == .home, studio.detailVisit == openingVisit &+ 2,
        !studio.flying, flying, fullSize, elapsed < 0.54, untilFlight < 0.45 else { exit(38) }
  print("Reversed turn cancelled pending detail")
  fflush(stdout)
  // Choosing another card before the face is ready must not reopen the old one.
  let index = studio.index
  studio.leaves.toggle()
  deck.openCard(index)
  studio.choose(index + 1)
  try? await Task.sleep(for: .milliseconds(1200))
  guard studio.screen == .home, !studio.flying, studio.detailVisit == openingVisit &+ 2,
        studio.index == wrap(index + 1, studio.plants.count) else { exit(39) }
  studio.leaves = originalMode
  studio.choose(index)
  try? await Task.sleep(for: .milliseconds(1400))
  print("Changing cards cancelled pending detail")
  fflush(stdout)
}

@MainActor private func checkMenu(_ studio: Studio) async {
  studio.interval = 0
  studio.leafGradient = false
  studio.lang = "zh"
  try? await Task.sleep(for: .seconds(2))
  studio.interval = 30
  studio.exhibitOptions.focus = false
  studio.exhibitOptions.webPair = true
  studio.exhibitOptions.messagingPair = true
  studio.menu(true)
  try? await Task.sleep(for: .seconds(1))
  for lang in ["zh", "en", "it"] {
    studio.translate(to: lang, reduce: false)
    try? await Task.sleep(for: .milliseconds(1120))
    let small = studio.scheduleHeight
    studio.exhibitOptions.focus = true
    try? await Task.sleep(for: .milliseconds(600))
    let large = studio.scheduleHeight
    guard studio.exhibitOptions.exhibitionCodes.count == 4 else { exit(51) }
    studio.exhibitOptions.focus = false
    try? await Task.sleep(for: .milliseconds(110))
    studio.exhibitOptions.focus = true
    try? await Task.sleep(for: .milliseconds(90))
    studio.exhibitOptions.focus = false
    try? await Task.sleep(for: .milliseconds(600))
    print("QR disclosure", lang, small, large, studio.scheduleHeight)
    fflush(stdout)
    guard large - small >= 93, abs(studio.scheduleHeight-small) < 2,
          studio.exhibitOptions.exhibitionCodes.isEmpty else { exit(52) }
  }
  studio.menu(false)
  studio.interval = 0
  if ProcessInfo.processInfo.environment["TATATA_QR_CHECK"] == "1" { exit(0) }
  studio.lang = "zh"
  await checkStory(studio)
  await checkRapidNavigation(studio)
  await checkCardChange(studio)
  // Cover a same-turn menu tap, a retarget mid-exit, and an opening
  // immediately before the home strings change. Sample the live layers
  // across that commit so a second layout jump cannot pass a state check.
  for (language, delay) in [("it", 0), ("en", 55), ("zh", 235)] {
    if language == "en" {
      studio.translate(to: "zh", reduce: false)
      try? await Task.sleep(for: .milliseconds(35))
    }
    MenuSample.titleProgress = nil
    studio.translate(to: language, reduce: false)
    if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
    let transition = MenuMonitor()
    transition.openingOnly = true
    let link = CADisplayLink(target: transition, selector: #selector(MenuMonitor.tick(_:)))
    link.add(to: .main, forMode: .common)
    studio.menu(true)
    guard studio.menuCopy.lang == language && studio.selectedLanguage == language else { exit(3) }
    try? await Task.sleep(for: .milliseconds(860))
    link.invalidate()
    guard studio.lang == language && studio.letterPhase == 0 else { exit(4) }
    // Check the actual animatable modifier. The model alone can be zero
    // while the outgoing title is still being drawn fully transparent.
    try? await Task.sleep(for: .milliseconds(390))
    guard let progress = MenuSample.titleProgress, progress <= 0.0001 else {
      print("Missing translated home text", language, MenuSample.titleProgress as Any)
      fflush(stdout)
      exit(33)
    }
    for stage: PanelStage in [.title, .exhibition, .gradient, .appearance, .footer] {
      guard let frames = transition.samples[stage], let last = frames.last, last.1 > 0.99 else { exit(5) }
      let visible = frames.filter { $0.1 > 0.1 }
      let error = visible.map { abs($0.0 - last.0 + (1 - $0.1) * stage.travel) }.max() ?? .infinity
      if error > 1 { print("Unexpected language offset", language, stage, error); fflush(stdout); exit(6) }
    }
    if language == "it" {
      let stages: [PanelStage] = checkPhone
        ? [.title, .fullscreen, .exhibition, .gradient, .appearance, .parallax, .awake, .footer]
        : [.title, .exhibition, .gradient, .appearance, .awake, .footer]
      var previous = -1
      for stage in stages {
        guard let frames = transition.samples[stage],
              let middle = frames.firstIndex(where: { $0.1 >= 0.5 }),
              middle > previous else { print("Unexpected cascade order", stage); fflush(stdout); exit(34) }
        print("Cascade", stage, "half visible at sample", middle)
        previous = middle
      }
    }
    print("Menu language and position verified", language, delay)
    studio.menu(false)
    try? await Task.sleep(for: .milliseconds(430))
  }
  if UIDevice.current.userInterfaceIdiom == .phone || checkPhone {
    studio.parallax = true
    studio.menu(true)
    try? await Task.sleep(for: .milliseconds(810))
    let fixed = MenuMonitor()
    let link = CADisplayLink(target: fixed, selector: #selector(MenuMonitor.tick(_:)))
    link.add(to: .main, forMode: .common)
    try? await Task.sleep(for: .milliseconds(110))
    for delay in [490, 490, 80, 60, 490] {
      studio.parallax.toggle()
      try? await Task.sleep(for: .milliseconds(delay))
    }
    link.invalidate()
    let fade = zip(fixed.indicatorFade, fixed.indicatorFade.dropFirst())
    let rising = fade.filter { $1 > $0 && $1 < 0.99 }.count
    let falling = fade.filter { $1 < $0 && $1 > 0.01 }.count
    print("Indicator intermediate frames", rising, falling)
    fflush(stdout)
    if rising < 3 || falling < 3 { exit(11) }
    for stage: PanelStage in [.title, .gradient, .appearance, .awake, .footer] {
      guard let frames = fixed.samples[stage], frames.count > 30, let y = frames.first?.0,
            let end = frames.last?.0 else { exit(7) }
      let travel: CGFloat = stage == .awake || stage == .footer ? 60 : 0
      let deviation = frames.map { max(0, $0.0 - y, y - travel - $0.0) }.max() ?? .infinity
      let step = zip(frames, frames.dropFirst()).map { abs($1.0 - $0.0) }.max() ?? .infinity
      print("Parallax", stage, "range error", deviation, "largest step", step, "travel", y - end)
      fflush(stdout)
      if deviation > 1 || abs(y - end - travel) > 1 || step > 18 { exit(8) }
    }
    studio.menu(false)
    try? await Task.sleep(for: .milliseconds(450))
  }
  // Check rows above each disclosure, including rapid reversals. The
  // following row must travel smoothly and return to its original position.
  studio.gradientCards = false
  studio.menu(true)
  try? await Task.sleep(for: .milliseconds(810))
  func disclosure(_ stage: PanelStage, following: PanelStage, change: (Bool) -> Void) async {
    let motion = MenuMonitor()
    let clock = CADisplayLink(target: motion, selector: #selector(MenuMonitor.tick(_:)))
    clock.add(to: .main, forMode: .common)
    try? await Task.sleep(for: .milliseconds(95))
    for (enabled, delay) in [(true, 520), (false, 520), (true, 90), (false, 65), (true, 510), (false, 540)] {
      change(enabled)
      try? await Task.sleep(for: .milliseconds(delay))
    }
    clock.invalidate()
    if !checkPhone, UIDevice.current.userInterfaceIdiom != .phone {
      // The footer is fully in view in this wide test window. Its margin
      // must survive both a complete collapse and the two rapid reversals.
      let heights = motion.paperFrames.map { $0.1 }
      let step = zip(heights, heights.dropFirst()).map { abs($1 - $0) }.max() ?? .infinity
      let span = (heights.max() ?? 0) - (heights.min() ?? 0)
      let low = motion.footerGaps.min() ?? -.infinity
      let high = motion.footerGaps.max() ?? .infinity
      print("Paper and footer", stage, "margin", low, high, "step", step, "range", span)
      fflush(stdout)
      guard motion.footerGaps.count > 30, low > 0, high - low <= 2,
            span > 60, step < 0.30 * span else { exit(35) }
    }
    for item in [PanelStage.title, stage, following] {
      guard let frames = motion.samples[item], frames.count > 30,
            let base = frames.first?.0, let end = frames.last?.0 else { exit(9) }
      let travel = frames.map { $0.0 - base }
      let low = travel.min()!, high = travel.max()!
      let step = zip(travel, travel.dropFirst()).map { abs($1 - $0) }.max()!
      print("Disclosure", stage, item, "range", low, high, "largest step", step)
      fflush(stdout)
      let moves = item == following
      if low < -1 || abs(end - base) > 1 || (moves ? high < 65 || step > high * 0.30 : high > 1) {
        exit(10)
      }
    }
  }
  await disclosure(.exhibition, following: .gradient) { studio.interval = $0 ? 30 : 0 }
  await disclosure(.gradient, following: .appearance) { studio.leafGradient = $0 }
  studio.leafGradient = true
  try? await Task.sleep(for: .milliseconds(520))
  await disclosure(.colors, following: .appearance) { studio.gradientCards = $0 }
  // Reverse the nested card switch, close the panel mid-stroke and
  // immediately re-open it. Verify the actual rendered masks as well as state.
  let baseline = MenuSample.views[.appearance]?.window.map {
    MenuSample.views[.appearance]!.convert(.zero as CGPoint, to: $0).y
  }
  studio.gradientCards = true
  try? await Task.sleep(for: .milliseconds(90))
  studio.leafGradient = false
  try? await Task.sleep(for: .milliseconds(55))
  studio.menu(false)
  try? await Task.sleep(for: .milliseconds(80))
  studio.menu(true)
  try? await Task.sleep(for: .milliseconds(820))
  guard let flow = studio.bridge.flow, flow.visibleWashesMatch(false),
        studio.travel.values.allSatisfy({ $0.fraction == nil }) else { exit(12) }
  studio.leafGradient = true
  try? await Task.sleep(for: .milliseconds(560))
  guard flow.visibleWashesMatch(true) else { exit(13) }
  studio.gradientCards = false
  try? await Task.sleep(for: .milliseconds(520))
  guard flow.visibleWashesMatch(false), let base = baseline,
        let marker = MenuSample.views[.appearance], let window = marker.window,
        abs(marker.convert(.zero as CGPoint, to: window).y - base) < 1 else { exit(14) }
  print("Interrupted nested gradient, panel reversal and visible card masks verified")
  fflush(stdout)
  studio.leafGradient = false
  try? await Task.sleep(for: .milliseconds(520))
  // Check real presentation coordinates, including a reversal before
  // fullscreen settles, then leave the menu and open the photo mid-zoom.
  guard let title = studio.titleMarker, let host = flow.window else { exit(15) }
  func geometry() -> (CGFloat, CGFloat) {
    guard let header = title.layer.presentation(), let deck = flow.layer.presentation(),
          let root = host.layer.presentation() else { exit(16) }
    return (header.convert(header.bounds, to: root).minY, deck.convert(deck.bounds, to: root).height)
  }
  let original = geometry()
  studio.immersive = true
  try? await Task.sleep(for: .milliseconds(130))
  let moving = geometry()
  studio.immersive = false
  try? await Task.sleep(for: .milliseconds(65))
  studio.immersive = true
  try? await Task.sleep(for: .milliseconds(600))
  let full = geometry()
  print("Fullscreen title and deck", original, moving, full)
  fflush(stdout)
  guard full.0 > original.0, moving.0 > original.0, moving.0 < full.0,
        moving.1 > original.1, moving.1 < full.1, abs(full.1 / original.1 - 1.035) < 0.003 else { exit(17) }
  studio.immersive = false
  try? await Task.sleep(for: .milliseconds(35))
  studio.menu(false)
  try? await Task.sleep(for: .milliseconds(65))
  guard let start = flow.currentCardRect(in: host) else { exit(18) }
  let source = flow.displayedFrame(studio.index, in: host)
  guard abs(start.height - source.height) < 1, abs(start.midY - source.midY) < 1 else { exit(19) }
  studio.navigate(.detail)
  guard studio.screen == .detail, !studio.settings, studio.flying else { exit(20) }
  try? await Task.sleep(for: .milliseconds(750))
  studio.navigate(.home)
  try? await Task.sleep(for: .milliseconds(820))
  let back = geometry()
  guard studio.screen == .home, !studio.flying, studio.returningFrom == nil,
        abs(back.0 - original.0) < 1, abs(back.1 - original.1) < 1 else { exit(21) }
  print("Fullscreen reversal, menu close, mid-scale detail and return verified")
  fflush(stdout)
  do {
    try? await Task.sleep(for: .milliseconds(520))
    let originalIndex = studio.index
    let firstVisit = studio.detailVisit
    guard let next = studio.bridge.upcoming, next.visit == firstVisit &+ 1,
          next.path == studio.plant.photo(studio.leaves), next.window === host else { exit(22) }
    studio.navigate(.detail)
    guard studio.bridge.usedPreparedTarget, studio.flying,
          studio.detailVisit == firstVisit &+ 1 else { exit(23) }
    try? await Task.sleep(for: .milliseconds(100))
    studio.navigate(.home)
    try? await Task.sleep(for: .milliseconds(770))
    guard !studio.flying, studio.returningFrom == nil else { exit(24) }
    studio.choose(originalIndex + 1)
    try? await Task.sleep(for: .milliseconds(1450))
    guard let other = studio.bridge.upcoming, other !== next, other.window === host,
          other.path == studio.plant.photo(studio.leaves),
          other.visit == studio.detailVisit &+ 1 else { exit(25) }
    studio.navigate(.detail)
    try? await Task.sleep(for: .milliseconds(750))
    guard !studio.flying, studio.bridge.usedPreparedTarget,
          studio.bridge.articleMarker?.visit == studio.detailVisit else { exit(26) }
    studio.navigate(.home)
    try? await Task.sleep(for: .milliseconds(820))
    studio.choose(originalIndex)
    try? await Task.sleep(for: .milliseconds(1300))
    print("Prepared visit, early return and new card verified")
    fflush(stdout)
  }
  studio.menu(false)
  try? await Task.sleep(for: .milliseconds(430))
  let monitor = MenuMonitor()
  let clock = CADisplayLink(target: monitor, selector: #selector(MenuMonitor.tick(_:)))
  clock.add(to: .main, forMode: .common)
  for _ in 0..<2 {
    studio.menu(true)
    try? await Task.sleep(for: .milliseconds(810))
    studio.menu(false)
    try? await Task.sleep(for: .milliseconds(480))
  }
  studio.menu(true)
  try? await Task.sleep(for: .milliseconds(810))
  clock.invalidate()
  monitor.check()
}
"""
with tempfile.TemporaryDirectory(prefix="tatata-menu-") as temp:
    root = Path(temp)
    for name in ("Tatata.swiftpm", "Tatata.xcodeproj", "MacMark.icon"):
        shutil.copytree(native / name, root / name,
                        ignore=shutil.ignore_patterns(".build", "xcuserdata", "project.xcworkspace"))
    switches = "--switch-layout" in sys.argv
    if switches:
        file = root / "Tatata.swiftpm/Tatata.swift"
        hook = "        LibraryRoot(catalog)"
        code = file.read_text()
        if code.count(hook) != 1:
            raise RuntimeError("Update the switch test hook")
        file.write_text(code.replace(hook, "        Color.white.task { await checkSwitchLayout(catalog) }")
                        + (native / "checks/switch-layout.swift").read_text())
    else:
        flow = root / "Tatata.swiftpm/Flow.swift"
        flow.write_text(flow.read_text() + """
extension PhotoBridge {
  func usesFullSizePhoto(_ path: String) -> Bool {
    guard let image = moving?.image else { return false }
    return image === Resources.cached(path, 1920)
  }
}
extension FlowView {
  func currentCardRect(in host: UIWindow) -> CGRect? {
    guard let frame = cards[studio.index].layer.presentation(),
          let root = host.layer.presentation() else { return nil }
    return frame.convert(frame.bounds, to: root)
  }
  func visibleWashesMatch(_ enabled: Bool) -> Bool {
    let visible = planes.indices.filter { !planes[$0].isHidden }
    return !visible.isEmpty && washesEnabled == enabled && visible.allSatisfy {
      guard let layer = washes[$0].layer.presentation() else { return false }
      return abs(layer.opacity - (enabled ? 1 : 0)) < 0.01 &&
        (!enabled || washes[$0].layer.sublayers?.first?.mask?.contents != nil)
    }
  }
}
""")
        file = root / "Tatata.swiftpm/Tatata.swift"
        code = file.read_text()
        # Instrument the home action only, without changing its layout or timing.
        title = 'Text(studio.t("view")).translating(studio.homeLetterPhase)'
        assert code.count(title) == 1
        code = code.replace(title, 'Text(studio.t("view")).translating(studio.homeLetterPhase, tracked: true)')
        code = code.replace('func translating(_ phase: Double)', 'func translating(_ phase: Double, tracked: Bool = false)')
        code = code.replace('TranslationEffect(progress: abs(phase), arriving: phase >= 0)',
                            'TranslationEffect(progress: abs(phase), arriving: phase >= 0, tracked: tracked)')
        a = code.index('private struct TranslationEffect:')
        b = code.index('  var animatableData:', a)
        code = code[:b] + '  let tracked: Bool\n' + code[b:]
        b = code.index('    if #available', b)
        code = code[:b] + '    let _ = MenuSample.trackTitle(progress, tracked)\n' + code[b:]
        hook = ".onDisappear { finishPage(false); studio.setActive(false) }"
        code = code.replace("layer.addSublayer(paper)", "layer.addSublayer(paper); MenuSample.paper = paper")
        start = code.index("private struct PanelReveal:")
        insertion = code.index("    content\n", start) + len("    content")
        code = code[:insertion] + ".background { MenuSample(stage: stage) }" + code[insertion:]
        phone = os.getenv("TATATA_CHECK_PHONE") == "1"
        probe = "private let checkPhone = " + ("true" if phone else "false") + "\n" + probe
        if phone:
            placement = code.index("private enum FullscreenPlacement")
            end = code.index("struct Home: View", placement)
            code = code[:placement] + code[placement:end].replace("return false", "return true") + code[end:]
            start = code.index("private struct SettingsPanel: View")
            stop = code.index("private var exhibition:", start)
            controls = code[start:stop].replace(".modifier(TiltPreviewReveal(",
                ".background { MenuSample() }.modifier(TiltPreviewReveal(")
            assert controls.count("#if !targetEnvironment(macCatalyst)") == 2
            code = code[:start] + controls.replace("#if !targetEnvironment(macCatalyst)", "#if true") + code[stop:]
            code = code.replace("if UIDevice.current.userInterfaceIdiom == .phone {\n      PhoneMenuGroup",
                                "if true {\n      PhoneMenuGroup")
            code = code.replace("controller.setVisible(open, reduce: reduce, stage: stage)",
                                "MenuSample.views[stage] = controller.host.view\n    controller.setVisible(open, reduce: reduce, stage: stage)")
        if code.count(hook) != 1:
            raise RuntimeError("Update the LibraryRoot test hook")
        # Test footer geometry in a viewport tall enough to actually contain
        # the expanded content. Shorter windows intentionally scroll instead.
        if not phone:
            code = code.replace("        LibraryRoot(catalog)", "        LibraryRoot(catalog).frame(minHeight: 1210, alignment: .top)")
        file.write_text(code.replace(hook, hook + ".task { await checkMenu(studio) }") + probe)
    name = "switch" if switches else "menu"
    build = Path(os.environ.get("TATATA_MENU_DERIVED_DATA", "/private/tmp/tatata/native")) / (name + "-check")
    subprocess.run(["xcodebuild", "-quiet", "-project", str(root / "Tatata.xcodeproj"),
                    "-scheme", "Tatata", "-configuration", "Release", "-destination",
                    "platform=macOS,variant=Mac Catalyst", "-derivedDataPath", str(build),
                    "ONLY_ACTIVE_ARCH=YES", "ARCHS=" + platform.machine(), "CODE_SIGNING_ALLOWED=NO",
                    "PRODUCT_BUNDLE_IDENTIFIER=com.tatatastudio.localchecks." + name, "build"], check=True)
    app = build / "Build/Products/Release-maccatalyst/Tatata.app"
    subprocess.run(["codesign", "--force", "--sign", "-", str(app)], check=True)
    env = dict(os.environ, TATATA_MENU_LOG="1", TATATA_MENU_SEQUENCE="0")
    result = subprocess.run([str(app / "Contents/MacOS/Tatata"), "-tatata.leafGradient", "NO"],
                            env=env, check=True, timeout=85, text=True,
                            stdout=subprocess.PIPE if switches else None)
    if switches:
        print(result.stdout)
        if "SwitchLayout failures 0" not in result.stdout.splitlines():
            raise RuntimeError("The switch layout probe did not complete")
