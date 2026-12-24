// Appended only to the isolated UI test build. Check the rendered switches,
// since their drawing bounds can extend beyond SwiftUI's alignment rectangle.
@MainActor private func checkSwitchLayout(_ book: Catalog) async {
  func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
  await wait(550)
  guard let window = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.windows.first(where: { $0.isKeyWindow }),
        let parent = window.rootViewController else { exit(61) }
  UIApplication.shared.isIdleTimerDisabled = true
  let studio = Studio(book)
  studio.interval = 30
  studio.leafGradient = false
  studio.exhibitOptions.focus = true
  studio.exhibitOptions.webPair = true
  studio.exhibitOptions.messagingPair = true
  studio.exhibitOptions.alternate = true
  studio.exhibitOptions.welcome = true
  studio.menu(true)
  var failures = 0

  func switches(_ view: UIView) -> [UISwitch] {
    if let control = view as? UISwitch { return [control] }
    return view.subviews.flatMap { switches($0) }
  }

  // Inspect the last visible ink of the rounded end, including any ancestor
  // clips. Measuring just the UISwitch frame misses a truncated right edge.
  func edges(_ view: UIView, _ frames: [CGRect]) -> [CGFloat] {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 2
    let size = CGSize(width: view.bounds.width, height: ceil(frames.last!.maxY + 5))
    let shot = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
    }
    guard let image = shot.cgImage else { exit(62) }
    let stride = image.width * 4
    var buffer = [UInt8](repeating: 255, count: stride * image.height)
    buffer.withUnsafeMutableBytes { pixels in
      let bitmap = CGContext(data: pixels.baseAddress, width: image.width, height: image.height,
                             bitsPerComponent: 8, bytesPerRow: stride, space: CGColorSpaceCreateDeviceRGB(),
                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      bitmap.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return frames.map { rect in
      let x = min(image.width - 1, Int(rect.maxX * 2) + 6)
      let y = Int(rect.midY * 2)
      guard y > 5, y + 5 < image.height else { return -1 }
      for i in Swift.stride(from: x, through: max(0, x - 30), by: -1) {
        if (y-5...y+5).contains(where: { buffer[$0 * stride + i * 4] < 145 }) { return CGFloat(i+1) / 2 }
      }
      return -1
    }
  }

  for (width, type) in [(350, DynamicTypeSize.large), (285, .large), (245, .xxxLarge), (200, .large)] {
    let host = UIHostingController(rootView: SettingsPanel().environmentObject(studio)
      .environment(\.dynamicTypeSize, type).frame(width: CGFloat(width))
      .frame(width: CGFloat(width), height: 1280, alignment: .top))
    host.safeAreaRegions = []
    host.overrideUserInterfaceStyle = .light
    parent.addChild(host)
    parent.view.addSubview(host.view)
    host.view.frame = CGRect(x: 0, y: 0, width: width, height: 1280)
    host.didMove(toParent: parent)
    for lang in ["zh", "en", "it"] {
      if lang == "it" {
        studio.translate(to: "zh", reduce: false)
        await wait(65)
        studio.translate(to: "it", reduce: false)
        await wait(1130)
        if studio.lang != "it" || studio.letterPhase != 0 { failures += 1 }
      } else {
        studio.lang = lang
        await wait(420)
      }
      if lang == "it" {
        studio.exhibitOptions.focus = false
        await wait(120)
        studio.exhibitOptions.focus = true
        await wait(550)
      }
      let rects = switches(host.view).map { $0.convert($0.bounds, to: host.view) }
        .filter { $0.width > 0 && $0.minY > 0 }.sorted { $0.minY < $1.minY }
      // Exhibition mode, alternate, immersive, two QR choices, welcome.
      guard rects.count >= 6 else { print("Missing switches", rects); fflush(stdout); exit(63) }
      let column = Array(rects.prefix(6))
      let positions = column.map(\.maxX)
      let ink = edges(host.view, column)
      let aligned = positions.max()! - positions.min()! <= 0.6
      let complete = ink.min()! > 0 && ink.max()! - ink.min()! <= 0.6 && positions.max()! - ink.min()! < 1.5
      let inside = column.allSatisfy { $0.maxX <= CGFloat(width) - 8 && $0.minX >= 0 }
      let separate = zip(column, column.dropFirst()).allSatisfy { $0.maxY < $1.minY }
      print("SwitchLayout", width, lang, positions, ink, aligned, complete, inside, separate)
      fflush(stdout)
      if !(aligned && complete && inside && separate) { failures += 1 }
    }
    host.willMove(toParent: nil)
    host.view.removeFromSuperview()
    host.removeFromParent()
  }
  print("SwitchLayout failures", failures)
  fflush(stdout)
  exit(failures == 0 ? 0 : 64)
}
