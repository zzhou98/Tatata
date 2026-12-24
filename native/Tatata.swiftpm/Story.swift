import SwiftUI
import UIKit

struct StoryMark: View {
  private static let image = Resources.image("tatata.png", 760)
  var body: some View {
    Image(uiImage: Self.image).renderingMode(.template).resizable().scaledToFit()
      .accessibilityHidden(true)
  }
}

// Use UIKit's native top-left coordinates throughout. Only the paper's
// underside reflects the capture. No per-frame image filters or GPU readback.
@MainActor private final class CalendarSheet: UIView {
  private let front = CALayer()
  private let fold = CALayer()
  private let paper = CALayer()
  private let imprint = UIView()
  private let light = CAGradientLayer()
  private let width: CGFloat
  init?(window: UIWindow) {
    let size = window.bounds.size
    guard size.width > 0, size.height > 0 else { return nil }
    width = hypot(size.width, size.height) + 2
    // Keep the system snapshot in the compositor. Reading pixels into a
    // bitmap on tap was blocking the first display link on large iPads.
    guard let face = window.snapshotView(afterScreenUpdates: false) else { return nil }
    let underside = window.snapshotView(afterScreenUpdates: false)
    super.init(frame: window.bounds)
    isUserInteractionEnabled = false
    accessibilityElementsHidden = true
    clipsToBounds = true
    face.frame = bounds
    addSubview(face)
    front.backgroundColor = UIColor.black.cgColor
    layer.mask = front
    layer.addSublayer(fold)
    fold.masksToBounds = true
    paper.bounds = bounds
    paper.backgroundColor = UIColor(red: 0.992, green: 0.977, blue: 0.94, alpha: 1).cgColor
    paper.shadowPath = UIBezierPath(rect: bounds).cgPath
    paper.shadowColor = UIColor(white: 0.08, alpha: 1).cgColor
    imprint.frame = bounds
    paper.addSublayer(imprint.layer)
    fold.addSublayer(paper)
    light.colors = [0.19, 0.072, 0.012, 0.0].map { UIColor(white: 0.12, alpha: $0).cgColor }
    light.locations = [0, 0.19, 0.62, 1]
    imprint.layer.masksToBounds = true
    imprint.layer.backgroundColor = paper.backgroundColor
    if let underside {
      underside.frame = bounds
      underside.alpha = 0.085
      imprint.addSubview(underside)
    }
    imprint.layer.addSublayer(light)
    for l in [front, fold, light] { l.anchorPoint = CGPoint(x: 0.5, y: 0) }
  }
  required init?(coder: NSCoder) { nil }
  func drawTurn(_ p: Double) -> Bool {
    let a = StudioPose.angle(p)
    let nx = cos(a), ny = sin(a)
    let reach = bounds.width * nx + bounds.height * ny
    let d = p * reach
    let lift = sin(.pi * p)
    let bend = min(bounds.width, bounds.height) * (0.045 + 0.12 * lift)
    let origin = CGPoint(x: nx * d, y: ny * d)
    let rotation = CGAffineTransform(rotationAngle: a - .pi / 2)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    layer.mask = p <= 0 ? nil : front
    layer.opacity = p >= 1 ? 0 : 1
    fold.isHidden = p <= 0
    // Intersect the actual reflected page with the half-plane below the crease.
    // The free edges follow the page corners instead of a parallel strip.
    for l in [front, fold] {
      l.setAffineTransform(rotation)
      l.position = origin
      l.bounds = CGRect(x: 0, y: 0, width: width * 2, height: width)
    }
    paper.position = CGPoint(x: width + bounds.midX * ny - bounds.midY * nx,
                             y: d - bounds.midX * nx - bounds.midY * ny)
    paper.setAffineTransform(CGAffineTransform(a: ny, b: -nx, c: -nx, d: -ny, tx: 0, ty: 0))
    paper.shadowRadius = 10
    paper.shadowOpacity = Float(0.13 + 0.17 * lift)
    paper.shadowOffset = CGSize(width: -nx * bend * 0.09, height: -ny * bend * 0.09)
    light.bounds = CGRect(x: 0, y: 0, width: width * 2, height: bend)
    light.position = origin
    light.setAffineTransform(CGAffineTransform(rotationAngle: a + .pi / 2))
    // Clip only the printing and crease, preserving the free edge's shadow.
    paper.masksToBounds = false
    return true
  }
}

@MainActor final class StoryClock: NSObject {
  private(set) var progress = 0.0
  private(set) var closing = false
  private var last: CFTimeInterval = 0
  private var link: CADisplayLink?
  private var sheet: CalendarSheet?
  private var completion: (() -> Void)?
  private weak var host: UIWindow?
  private var phase = 0.0
  private var reduced = false

  func open(in window: UIWindow?) {
    finish()
    closing = false
    phase = 0
    progress = 0
    host = window
    reduced = UIAccessibility.isReduceMotionEnabled
    if !reduced, let window, let page = CalendarSheet(window: window), page.drawTurn(0) {
      sheet = page
      window.addSubview(page)
    } else {
      reduced = true
    }
    start()
  }
  func close(completion: @escaping () -> Void) {
    closing = true
    self.completion = completion
    if let sheet, let host, sheet.bounds.size == host.bounds.size {
      if sheet.superview == nil { host.addSubview(sheet) }
    } else {
      reduced = true
    }
    if reduced { finish() } else { start() }
  }
  var usesFade: Bool { reduced }
  private func start() {
    guard link == nil else { return }
    last = 0
    let display = CADisplayLink(target: self, selector: #selector(step(_:)))
    let hz = Float(host?.screen.maximumFramesPerSecond ?? 60)
    display.preferredFrameRateRange = .init(minimum: min(60, hz), maximum: hz, preferred: hz)
    display.add(to: .main, forMode: .common)
    link = display
  }
  @objc private func step(_ display: CADisplayLink) {
    let now = display.targetTimestamp
    let dt = min(0.033, max(0, last == 0 ? display.duration : now - last))
    last = now
    let duration = reduced ? 0.2 : StudioPose.duration
    phase = min(1, max(0, phase + (closing ? -dt : dt) / duration))
    progress = StudioPose.ease(phase)
    if let sheet {
      guard sheet.bounds.size == host?.bounds.size, sheet.drawTurn(progress) else {
        sheet.removeFromSuperview()
        self.sheet = nil
        reduced = true
        finish()
        return
      }
    }
    if closing ? phase == 0 : phase == 1 { finish() }
  }
  func discardCapture() {
    sheet?.removeFromSuperview()
    sheet = nil
    reduced = true
    finish()
  }
  func finish() {
    link?.invalidate()
    link = nil
    phase = closing ? 0 : 1
    progress = phase
    let done = completion
    completion = nil
    done?()
    if closing {
      let old = sheet
      sheet = nil
      // Give SwiftUI a commit to restore the interactive page below the sheet.
      DispatchQueue.main.async { old?.removeFromSuperview() }
    } else {
      sheet?.removeFromSuperview()
    }
  }
}

struct StudioStory: View {
  let size: CGSize
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var album: Album?
  @State private var chapter = 0
  @Namespace private var underline
  @Namespace private var zoom
  private var labels: [String] {
    [studio.wording("故事", "Story", "Storia"),
     studio.wording("刺绣", "Embroidery", "Ricamo"),
     studio.wording("工作室", "Studio", "Studio")]
  }
  private var photos: [AlbumItem] {
    let captions = [
      studio.wording("针脚沿着叶缘转弯", "Stitches follow the edge", "I punti seguono il bordo"),
      studio.wording("窗边的一株绣叶", "A stitched plant by the window", "Una pianta ricamata alla finestra"),
      studio.wording("掌心里的绣叶", "Leaves in the palm of a hand", "Foglie sul palmo di una mano"),
      studio.wording("书架上的小花园", "A garden on a bookshelf", "Un giardino sulla libreria"),
      studio.wording("市集上的 Tatata", "Tatata at the market", "Tatata al mercato"),
    ]
    return StudioPose.photos.enumerated().map {
      AlbumItem(path: "studio-" + $0.element + ".webp", caption: captions[$0.offset])
    }
  }
  var body: some View {
    let compact = size.width < 630
    let short = size.height < 500
    let margin = min(66, max(22, size.width * (compact ? 0.068 : 0.055)))
    let top = PageHeader(size).top(studio.immersive, normal: short ? 3 : 12)
    let head: CGFloat = compact ? 60 : short ? 49 : 62
    ZStack(alignment: .top) {
      Tone.paper.ignoresSafeArea()
      VStack(spacing: 0) {
        HStack(spacing: 0) {
          Button { studio.closeStory() } label: {
            HStack(spacing: 9) {
              Image(systemName: "arrow.left").font(.title3)
              if size.width > 760 { Text(studio.t("back")).translating(studio.letterPhase).font(.subheadline.weight(.medium)) }
            }.frame(minWidth: 44, minHeight: 44)
          }.accessibilityLabel(studio.t("back")).keyboardShortcut(.cancelAction)
          Spacer(minLength: 0)
          LanguageStrip()
        }.padding(.horizontal, max(4, margin - 10))
          .frame(height: head, alignment: compact ? .top : .center)

        ScrollViewReader { reader in
          VStack(spacing: 0) {
            HStack(spacing: compact ? 20 : 32) {
              ForEach(labels.indices, id: \.self) { i in
                Button {
                  withAnimation(reduce ? nil : .smooth(duration: 0.54)) {
                    reader.scrollTo(i, anchor: .top)
                  }
                } label: {
                  Text(labels[i]).translating(studio.letterPhase).font(.subheadline.weight(.medium))
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .frame(width: compact ? min(104, (size.width - 64) / 3) : 122, height: compact ? 50 : 44)
                    .overlay(alignment: .bottom) {
                      if chapter == i {
                        Capsule().fill(Tone.gold).frame(height: 3)
                          .matchedGeometryEffect(id: "chapter", in: underline)
                      }
                    }
                }.accessibilityAddTraits(chapter == i ? .isSelected : [])
              }
            }.animation(reduce ? nil : .spring(duration: 0.40, bounce: 0.16), value: chapter)

            Divider()
            ScrollView {
              LazyVStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { i in
                  section(i, width: min(1110, size.width - 2 * margin))
                    .id(i)
                    .background {
                      GeometryReader { geo in
                        Color.clear.preference(key: StoryPosition.self,
                          value: [i: geo.frame(in: .named("storyScroll")).minY])
                      }
                    }
                }
                contact
              }.frame(maxWidth: 1110).padding(.horizontal, margin)
                .frame(maxWidth: .infinity)
            }
            .coordinateSpace(name: "storyScroll")
            .onChange(of: size.width - 2 * margin >= 655) { [chapter] _, _ in
              // A single-column article is much taller. Retain the reader's
              // chapter when a rotation or split view changes the columns.
              reader.scrollTo(chapter, anchor: .top)
            }
            .onPreferenceChange(StoryPosition.self) { positions in
              let visible = positions.filter { $0.value < max(24, size.height * 0.22) }
              chapter = visible.keys.max() ?? 0
            }

          }
        }
      }.padding(.top, top)
    }
    .frame(width: size.width, height: size.height)
    .accessibilityAction(.escape) { studio.closeStory() }
    .fullScreenCover(item: $album) { page in
      let reader = PhotoReader(page) { _ in }.environmentObject(studio)
      if #available(iOS 18.0, macCatalyst 18.0, *), !reduce {
        reader.navigationTransition(.zoom(sourceID: page.sourceID, in: zoom))
      } else {
        reader
      }
    }
  }
  private func text(_ zh: String, _ en: String, _ it: String) -> String {
    studio.wording(zh, en, it)
  }
  // The text region and the photos retain their positions throughout a language change.
  private func paragraph(_ i: Int, _ value: @escaping (Int, MenuCopy) -> String) -> some View {
    let ui = studio.catalog.ui
    return ZStack(alignment: .topLeading) {
      ForEach(["zh", "en", "it"], id: \.self) { lang in
        Text(value(i, MenuCopy(lang: lang, ui: ui))).hidden()
      }
    }.accessibilityHidden(true).overlay(alignment: .topLeading) {
      Text(value(i, MenuCopy(lang: studio.lang, ui: ui)))
        .translating(studio.letterPhase)
    }
  }
  private func section(_ i: Int, width: CGFloat) -> some View {
    let wide = width >= 655
    let gap: CGFloat = wide ? min(78, width * 0.065) : 22
    let picture = wide ? (width - gap) * 0.48 : width
    let space: CGFloat = wide ? 44 : 38
    let axis = wide ? AnyLayout(HStackLayout(spacing: gap)) : AnyLayout(VStackLayout(spacing: gap))
    return VStack(spacing: 0) {
      axis {
        if wide && i != 1 { photo(i == 0 ? 2 : 4, width: picture, tall: true) }
        VStack(alignment: .leading, spacing: wide ? 21 : 23) {
          HStack(spacing: 10) {
            Text("0\(i + 1)").monospacedDigit()
            Rectangle().frame(width: 26, height: 1)
            Text(["TATATA STUDIO", "MADE IN ITALY", "MILANO"][i]).tracking(2.2)
          }.font(.caption.weight(.semibold)).opacity(0.73)
          paragraph(i, heading).font(Tone.title(wide ? min(44, width * 0.044) : 32))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          if !wide { photo([2, 0, 4][i], width: picture, tall: i == 1) }
          paragraph(i, intro).font(.system(size: wide ? 19 : 18))
            .lineSpacing(wide ? 6 : 8).fixedSize(horizontal: false, vertical: true)
          paragraph(i, detail).font(.system(size: wide ? 17 : 16))
            .lineSpacing(wide ? 5 : 7).fixedSize(horizontal: false, vertical: true).opacity(0.82)
          if i == 0 {
            Text("Ta · ta · ta     Ta · ta · ta").italic().font(Tone.title(21))
              .padding(.leading, 14).overlay(alignment: .leading) {
                Capsule().fill(Tone.gold).frame(width: 3)
              }
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
        if wide && i == 1 { photo(0, width: picture, tall: true) }
      }.padding(.vertical, space)
      if i == 2 {
        let half = (width - 14) / 2
        HStack(spacing: 14) {
          photo(1, width: half, tall: false)
          photo(3, width: half, tall: false)
        }.padding(.bottom, space)
      }
      Divider()
    }
  }
  private func photo(_ index: Int, width: CGFloat, tall: Bool) -> some View {
    let item = photos[index]
    return Button {
      album = Album(items: photos, start: index)
    } label: {
      Shot(item.path, size: 1440)
        .frame(width: max(1, width), height: max(1, width * (index == 0 ? 1.10 : tall ? 1.18 : 1.04)))
        .clipShape(RoundedRectangle(cornerRadius: width > 240 ? 21 : 14, style: .continuous))
        .modifier(AlbumSource(path: item.path, namespace: zoom))
        .overlay(alignment: .topTrailing) {
          Image(systemName: "arrow.up.left.and.arrow.down.right").font(.subheadline.weight(.semibold))
            .foregroundStyle(.white).shadow(color: .black, radius: 3).padding(16)
        }
    }.buttonStyle(.plain).accessibilityLabel(item.caption)
  }
  private func heading(_ i: Int, _ words: MenuCopy) -> String {
    switch i {
    case 0: return words.wording("名字里的三拍", "Three beats in a name", "Tre battiti in un nome")
    case 1: return words.wording("顺着叶脉走针", "Following the veins", "Il filo segue le venature")
    default: return words.wording("米兰的工作室", "Our Milan studio", "Il nostro studio a Milano")
    }
  }
  private func intro(_ i: Int, _ words: MenuCopy) -> String {
    switch i {
    case 0: return words.wording(
      "哒、哒、哒。绣花机的针一上一下，工作室里响起熟悉的节奏。我们把这三拍写成了名字，Tatata。",
      "Ta, ta, ta. As the needle rises and falls, the embroidery machine fills our studio with a familiar rhythm. Those three beats gave us our name.",
      "Ta, ta, ta. L’ago sale e scende, e la macchina da ricamo riempie lo studio di un ritmo familiare. Da quei tre battiti è nato il nome Tatata.")
    case 1: return words.wording(
      "看一片花烛。叶心的几根浅色主脉向外分开，到了叶缘，细脉又彼此相连。我们沿着这些线条改变针脚的方向，让绣线随着光线显出深浅。",
      "Look at an anthurium. Pale veins fan out from the centre and join again near the edge. We turn the stitches along those lines so the thread catches the light at different angles.",
      "Guarda una foglia di Anthurium. Le venature chiare si aprono a ventaglio e si ricongiungono sul bordo. Seguendole, cambiamo la direzione dei punti perché il filo catturi la luce da angoli diversi.")
    default: return words.wording(
      "我们是两对设计师伴侣，分别毕业于伦敦艺术大学和米兰理工大学，专业横跨平面、纺织与景观设计。",
      "We’re two couples who graduated from University of the Arts London and Politecnico di Milano. Between us, we work in graphic, textile and landscape design.",
      "Siamo due coppie di designer. Ci siamo laureati alla University of the Arts London e al Politecnico di Milano, tra grafica, design tessile e progettazione del paesaggio.")
    }
  }
  private func detail(_ i: Int, _ words: MenuCopy) -> String {
    switch i {
    case 0: return words.wording(
      "我们喜欢热带植物的叶子，却常常摸不准它们各自需要多少光和水。于是，我们试着把最喜欢的几片叶子绣在布上，放进一只小花盆。光照最少的书架上，也能留住一抹绿。",
      "We love tropical leaves, but getting the light and watering right for each plant was a challenge. We stitched our favourites onto fabric and set them in little pots. Now even a shaded bookshelf has room for a garden.",
      "Amiamo le foglie tropicali, ma trovare la luce e la quantità d’acqua giuste per ogni pianta era difficile. Abbiamo ricamato le nostre preferite su tessuto e le abbiamo messe in piccoli vasi. Anche una libreria in ombra può ospitare un giardino.")
    case 1: return words.wording(
      "在米兰，每片叶子绣好后，我们再用手修整边缘、塑出弧度。轻轻一贴，叶片就吸在磁性花杆上。换一片叶，整盆植物的姿态也跟着变了。",
      "Here in Milan, we finish and shape each embroidered leaf by hand. A small magnet holds it to the stem. Swap a single leaf and the whole plant takes on a new silhouette.",
      "Qui a Milano rifiniamo e modelliamo a mano ogni foglia ricamata. Un piccolo magnete la unisce allo stelo. Basta cambiare una foglia per dare alla pianta un nuovo profilo.")
    default: return words.wording(
      "画面里的留白、绣线的走向、几片叶子之间的高低，都是我们在意的小事。把一盆 Tatata 放在窗边，再挪到书桌上，看看哪一面最合你的心意。",
      "We pay attention to the space around each shape, the direction of a thread and the height of one leaf beside another. Try a Tatata on the windowsill, then on your desk. Turn it until you find your favourite view.",
      "Ci interessa lo spazio tra le forme, la direzione di un filo e l’altezza di una foglia accanto all’altra. Prova a mettere una Tatata sul davanzale, poi sulla scrivania. Girala finché trovi il tuo punto di vista preferito.")
    }
  }
  private var contact: some View {
    VStack(spacing: 14) {
      Text(text("联系工作室", "Get in touch", "Contatta lo studio")).translating(studio.letterPhase).font(Tone.title(27)).lineLimit(1).minimumScaleFactor(0.7)
      if size.width >= 630 { HStack(spacing: 30) { links } }
      else { VStack(spacing: 2) { links } }
    }.padding(.vertical, 40)
  }
  @ViewBuilder private var links: some View {
    ForEach(["https://tatatastudio.com/", "https://instagram.com/tatatastudio",
             "https://tatatastudio.com/contact"], id: \.self) { path in
      if let url = URL(string: path) {
        Link(destination: url) {
          HStack(spacing: 7) {
            Text(path.hasSuffix("contact") ? text("留言", "Contact", "Scrivici") :
                   (path.contains("instagram") ? "Instagram" : "tatatastudio.com")).translating(studio.letterPhase)
            Image(systemName: "arrow.up.right").font(.caption.bold())
          }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
        }
      }
    }
  }
}
private struct StoryPosition: PreferenceKey {
  static let defaultValue: [Int: CGFloat] = [:]
  static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
    value.merge(nextValue(), uniquingKeysWith: { _, b in b })
  }
}
