import SwiftUI
import UniformTypeIdentifiers

enum MaterialPage: Int, CaseIterable, Identifiable {
  case colours, scale
  var id: Int { rawValue }
  var symbol: String { self == .colours ? "swatchpalette" : "ruler" }
  var label: Translation {
    switch self {
    case .colours: return ["zh":"绣线色彩图鉴", "en":"Thread colours", "it":"Colori dei fili"]
    case .scale: return ["zh":"实物尺寸与空间尺度", "en":"Dimensions & scale", "it":"Dimensioni e scala"]
    }
  }
}

private extension ThreadSample {
  var colour: Color { Color(uiColor: ThreadColor(rgb: site.rgb, name: site.name).uiColor) }
  var serial: String { String(format: "%02d", index+1) }
}

private extension LeafMeasure {
  func caption(_ lang: String) -> String {
    func cm(_ mm: CGFloat) -> String {
      let number = String(format: "%.1f", Double(mm / 10))
      return lang == "it" ? number.replacingOccurrences(of: ".", with: ",") : number
    }
    return "≈ \(cm(size.width)) × \(cm(size.height)) cm"
  }
  var serial: String { String(format: "%02d", photo) }
}

struct MaterialBook: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var page: MaterialPage
  @State private var sample: ThreadSample
  @State private var pair: [LeafMeasure]
  @State private var side = 0
  @State private var closer = false
  @State private var printing = false
  @State private var composing = false
  @State private var measuring = false
  @AppStorage("tatata.threadSamples.v1") private var saved = ""
  @State private var pointsPerMM: CGFloat?
  @State private var savedOnly = false

  init(plant: Plant, page: MaterialPage) {
    _page = State(initialValue: page)
    _sample = State(initialValue: ThreadSample.samples(plant.sku)[0])
    let other = plant.sku == "ANA17" ? "CAB01" : "ANA17"
    _pair = State(initialValue: [.largest(plant.sku), .largest(other)])
  }

  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.4) }
  private var phase: Double { studio.letterPhase }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(phase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private func note(_ value: String, rows: Int = 3) -> some View {
    Text(verbatim: value).translating(phase).font(.footnote).lineSpacing(3)
      .lineLimit(rows, reservesSpace: true).minimumScaleFactor(0.84)
      .fixedSize(horizontal: false, vertical: true).opacity(0.8)
  }
  private var current: String { page == .colours ? sample.sku : pair[side].sku }
  private func plant(_ sku: String) -> Plant { studio.plants.first { $0.sku == sku }! }
  private func name(_ sku: String) -> String { plant(sku).copy(studio.lang).name }
  private var favourites: [ThreadSample] {
    let ids = Set(saved.split(separator: ",").map(String.init))
    return ThreadSample.all.filter { ids.contains($0.id) }
  }
  private var collected: Bool { favourites.contains { $0.id == sample.id } }
  private func save() {
    var ids = Set(favourites.map(\.id))
    if !ids.insert(sample.id).inserted { ids.remove(sample.id) }
    withAnimation(motion) {
      saved = ids.sorted().joined(separator: ",")
      if ids.isEmpty { savedOnly = false }
    }
  }
  private func select(_ next: ThreadSample) {
    withAnimation(motion) { sample = next }
  }
  private func selectPlant(_ sku: String) {
    guard sku != current else { return }
    if page == .colours { select(ThreadSample.samples(sku)[0]) }
    else { withAnimation(motion) { pair[side] = .largest(sku) } }
  }
  private func show(_ next: MaterialPage) {
    guard page != next else { return }
    withAnimation(motion) {
      if next == .scale {
        if pair[side].sku != sample.sku {
          if let match = pair.firstIndex(where: { $0.sku == sample.sku }) { side = match }
          else { pair[side] = .largest(sample.sku) }
        }
      } else if sample.sku != current {
        sample = ThreadSample.samples(current)[0]
      }
      page = next
    }
  }
  private var heading: some View {
    HStack(spacing: 0) {
      Text("Tatata").font(Tone.title(26)).tracking(0.8).accessibilityHidden(true)
      Spacer(minLength: 4)
      LanguageStrip()
      Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
        .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.frame(height: 44)
  }
  private var works: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        line(page == .colours ? t("全部作品","All works","Tutte le opere") :
          (side == 0 ? t("替换左侧绣叶","Change the left leaf","Cambia la foglia a sinistra")
                     : t("替换右侧绣叶","Change the right leaf","Cambia la foglia a destra")))
          .font(.subheadline.weight(.semibold))
        Spacer(minLength: 4)
        Text("17").monospacedDigit().font(.caption).opacity(0.65)
      }
      ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 11) {
            ForEach(studio.plants) { p in
              let selected = p.sku == current
              Button { selectPlant(p.sku) } label: {
                VStack(spacing: 5) {
                  Shot(p.foliage, size: 200, fill: false).frame(width: 60, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 11).inset(by: -2)
                      .stroke(selected ? Tone.ink : Tone.ink.opacity(0.09), lineWidth: selected ? 1.5 : 1))
                  Text(p.sku).font(.caption2.weight(.medium))
                }
              }.id(p.sku).accessibilityLabel(name(p.sku))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
          }.padding(3)
        }.frame(height: 108)
          .task {
            await Task.yield()
            if !Task.isCancelled { reader.scrollTo(current, anchor: .center) }
          }
          .onChange(of: current) { _, sku in
            withAnimation(reduce ? nil : motion) { reader.scrollTo(sku, anchor: .center) }
          }
      }
    }
  }
  private func colourPlate(_ width: CGFloat) -> some View {
    let w = (width-12)/2, h = w/0.75
    let zoom: CGFloat = closer ? 10 : 5.8
    let shift = CGSize(width: (0.5-sample.centre.x)*w*zoom, height: (0.5-sample.centre.y)*h*zoom)
    return HStack(spacing: 12) {
      ZStack {
        Shot(sample.path, size: 880).id(sample.path).transition(.opacity)
        Circle().strokeBorder(.white, lineWidth: 2)
          .background(Circle().fill(sample.colour))
          .overlay(Circle().strokeBorder(Tone.ink.opacity(0.65), lineWidth: 0.7))
          .shadow(color: .black.opacity(0.23), radius: 2, y: 1)
          .frame(width: 15, height: 15).position(x: w*sample.centre.x, y: h*sample.centre.y)
      }.frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 14))
        .accessibilityLabel(name(sample.sku))
      Button { withAnimation(motion) { closer.toggle() } } label: {
        ZStack {
          ZStack {
            Shot(sample.path, size: 1440)
            MagnifiedDetail(path: sample.path, size: CGSize(width: w, height: h), zoom: zoom, shift: shift)
              .allowsHitTesting(false)
          }.frame(width: w, height: h).scaleEffect(zoom).offset(shift)
            .id(sample.id).transition(.opacity)
        }.frame(width: w, height: h).clipped()
          .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 5) {
              Image(systemName: closer ? "minus.magnifyingglass" : "plus.magnifyingglass")
              Text(closer ? "10×" : "5.8×")
            }.font(.caption.weight(.medium)).padding(.horizontal, 10).frame(height: 30)
              .background(Tone.paper.opacity(0.94), in: Capsule()).padding(8)
          }.clipShape(RoundedRectangle(cornerRadius: 14))
      }.buttonStyle(TouchStyle()).accessibilityLabel(t("放大针脚","Zoom stitches","Ingrandisci i punti"))
        .accessibilityValue(closer ? "10×" : "5.8×")
    }
  }
  private func swatch(_ item: ThreadSample) -> some View {
    let selected = item.id == sample.id
    return Button { select(item) } label: {
      VStack(spacing: 5) {
        RoundedRectangle(cornerRadius: 9).fill(item.colour)
          .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Tone.ink.opacity(0.1)))
          .overlay(RoundedRectangle(cornerRadius: 12).inset(by: -3)
            .strokeBorder(Tone.ink.opacity(selected ? 1 : 0), lineWidth: 1.5))
          .frame(height: 40)
        Text(item.serial).font(.caption2.weight(.semibold)).monospacedDigit()
          .opacity(selected ? 1 : 0.55)
      }.padding(.horizontal, 3).padding(.top, 3)
    }.accessibilityLabel(studio.text(item.site.name) + " " + item.hex)
      .accessibilityAddTraits(selected ? .isSelected : [])
  }
  private var neighbours: some View {
    VStack(spacing: 8) {
      HStack(spacing: 10) {
        line(savedOnly ? t("我的色样","Saved colours","Colori salvati") :
          t("别款近色","Closest colours","Colori più vicini")).font(.subheadline.weight(.semibold))
        Spacer(minLength: 0)
        if !favourites.isEmpty {
          Button { withAnimation(motion) { savedOnly.toggle() } } label: {
            HStack(spacing: 5) {
              Image(systemName: savedOnly ? "swatchpalette" : "heart")
              line(savedOnly ? t("近色","Closest","Simili") : t("我的色样","Saved","Preferiti"))
              if !savedOnly { Text("\(favourites.count)").monospacedDigit() }
            }.padding(.horizontal, 10).frame(minHeight: 36)
              .background(Tone.ink.opacity(0.07), in: Capsule())
          }.font(.caption.weight(.medium))
        }
      }.frame(height: 38)
      let items = savedOnly ? favourites : sample.nearest
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 10) {
          ForEach(items) { shade in
            Button { select(shade) } label: {
              VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                  Circle().fill(shade.colour).frame(width: 23, height: 23)
                  Text(shade.sku).font(.caption.bold())
                }
                line(studio.text(shade.site.name)).font(.caption)
              }.frame(width: 82, alignment: .leading).padding(10)
                .background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Tone.ink.opacity(shade.id == sample.id ? 1 : 0)))
            }.accessibilityLabel(name(shade.sku) + " · " + studio.text(shade.site.name))
          }
        }
      }.frame(height: 72)
    }
  }
  private var colourTools: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack(spacing: 5) { ForEach(ThreadSample.samples(sample.sku)) { swatch($0) } }
      HStack(spacing: 8) {
        Circle().fill(sample.colour).frame(width: 35, height: 35)
          .overlay(Circle().strokeBorder(Tone.ink.opacity(0.1)))
        VStack(alignment: .leading, spacing: 3) {
          line(studio.text(sample.site.name)).font(Tone.title(22))
          Text(sample.hex).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
        }
        Spacer(minLength: 0)
        Button { save() } label: {
          Image(systemName: collected ? "heart.fill" : "heart").frame(width: 44, height: 44)
        }.accessibilityLabel(collected ? t("取消收藏此色","Remove saved colour","Rimuovi colore")
                                      : t("收藏此色","Save colour","Salva colore"))
        Button { printing = true } label: {
          Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
        }.accessibilityLabel(t("分享配色卡","Share colour card","Condividi tavolozza"))
      }
      note(t("色样取自单叶照片。光线与走线会影响显色，sRGB 色值仅供参考。",
             "sRGB samples from the leaf photo. Colours vary with the light and direction of the stitches.",
             "Campioni sRGB dalla foto. Le tonalità variano con la luce e la direzione dei punti."))
      Divider()
      neighbours
      Button { composing = true } label: {
        HStack {
          Image(systemName: "leaf")
          line(t("用这片叶搭配","Arrange with this leaf","Componi con questa foglia"))
          Spacer(minLength: 4)
          Image(systemName: "arrow.up.right")
        }.font(.subheadline.weight(.semibold)).padding(.horizontal, 18).frame(height: 46)
          .background(Tone.ink, in: Capsule()).foregroundStyle(Tone.paper)
      }
    }
  }

  private func comparison(_ width: CGFloat) -> some View {
    let h = min(580, max(230, width*0.68))
    let w = (width-40)/2
    let scale = LeafMeasure.fit(pair, in: CGSize(width: w-10, height: h-16))
    return HStack(alignment: .top, spacing: 0) {
      Color.clear.frame(width: 32, height: h)
      ForEach(pair.indices, id: \.self) { i in
        let leaf = pair[i]
        Button { withAnimation(motion) { side = i } } label: {
          VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
              Shot(leaf.path, size: 1440, fill: false)
                .frame(width: leaf.drawing.width*scale, height: leaf.drawing.height*scale)
                .id(leaf.id).transition(.opacity)
            }.frame(width: w, height: h, alignment: .bottom)
            VStack(spacing: 3) {
              Text(verbatim: name(leaf.sku)).translating(phase)
                .font(.system(size: w < 160 ? 12 : 14, weight: .semibold))
                .lineLimit(w < 180 ? 3 : 2).minimumScaleFactor(0.76)
                .multilineTextAlignment(.center).padding(.horizontal, 3)
              line(leaf.caption(studio.lang)).font(.caption.monospacedDigit()).layoutPriority(1)
            }.frame(width: w-6, height: w < 180 ? 74 : 62).padding(.horizontal, 3)
              .foregroundStyle(side == i ? Tone.paper : Tone.ink)
              .background(side == i ? Tone.ink : Tone.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
          }.contentShape(Rectangle())
        }.accessibilityAddTraits(side == i ? .isSelected : [])
          .accessibilityLabel(name(leaf.sku)+" · "+leaf.caption(studio.lang))
        if i == 0 { Spacer().frame(width: 8) }
      }
    }.frame(width: width)
      .background(alignment: .topLeading) {
        ZStack(alignment: .bottomLeading) {
          ForEach(0...Int((h-23) / (50*scale)), id: \.self) { i in
            HStack(spacing: 5) {
              Text("\(i*5)").font(.caption2).monospacedDigit().frame(width: 24, alignment: .trailing)
              Rectangle().fill(Tone.ink.opacity(0.15)).frame(height: 1)
            }.offset(y: 7 - CGFloat(i)*50*scale)
          }
        }.frame(width: width, height: h, alignment: .bottom).allowsHitTesting(false)
          .overlay(alignment: .topLeading) { Text("cm").font(.caption).padding(.leading, 3) }
          .accessibilityHidden(true)
      }
  }
  private var sizeTools: some View {
    let leaf = pair[side]
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        line(t("平放宽 × 高","Flat width × height","Larghezza × altezza in piano"))
          .font(.subheadline.weight(.medium))
        Spacer(minLength: 3)
        line(leaf.caption(studio.lang)).font(.subheadline.monospacedDigit()).layoutPriority(1)
      }
      HStack(spacing: 10) {
        ForEach(LeafMeasure.leaves(leaf.sku)) { item in
          Button { withAnimation(motion) { pair[side] = item } } label: {
            HStack(spacing: 7) {
              Shot(item.path, size: 200, fill: false).frame(width: 32, height: 53)
              Text(item.serial).font(.caption.weight(.medium))
            }.frame(maxWidth: .infinity).frame(height: 70)
              .background(Tone.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
              .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Tone.ink.opacity(item == leaf ? 1 : 0)))
          }.accessibilityLabel(item.serial+" · "+item.caption(studio.lang))
            .accessibilityAddTraits(item == leaf ? .isSelected : [])
        }
      }
      Button { measuring = true } label: {
        HStack {
          Image(systemName: "ruler")
          line(t("校准与 1∶1 预览","Calibrate & view at 1:1","Calibra e guarda in scala 1:1"))
          Spacer(minLength: 2)
          Image(systemName: "arrow.up.right")
        }.padding(.horizontal, 15).frame(height: 46).font(.subheadline.weight(.medium))
          .foregroundStyle(Tone.paper).background(Tone.ink, in: Capsule())
      }
      note(t("点左图或右图，再选叶片或作品。两侧共用厘米刻度，图中尺寸按带尺实拍估算，平放时量取轮廓。",
             "Tap either side, then pick a leaf or work. Both share one scale. Flat outlines are estimated from photos with a ruler.",
             "Tocca un lato, poi scegli la foglia o l’opera. La scala è comune. Misure in piano stimate da foto con righello."), rows: 4)
      Divider()
      HStack {
        Image(systemName: "shippingbox")
        line(t("整盆 · 手册标注","Potted piece · booklet","Con vaso · catalogo"))
          .font(.subheadline.weight(.semibold))
      }
      line(plant(leaf.sku).hasManualSize ? studio.t("sizeCM") :
        t("此款手册未标注尺寸","No dimensions listed for this piece","Misure non indicate per quest’opera"))
        .font(.subheadline)
      note(t("装盆后的高度和展开宽度随花杆角度变化。单叶以铠甲中叶约 11.4 cm 为基准，火鹤后已还原斜摆与缩放。",
             "Stem angles affect the final spread. Scale uses Armor’s centre leaf (≈ 11.4 cm), correcting the rotation and scaling of ANA17.",
             "Gli steli cambiano l’ingombro. Usiamo la foglia centrale CAB01 (≈ 11,4 cm). Per ANA17 correggiamo angolo e scala."), rows: 4)
    }
  }
  private func plate(width: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 6) {
        Text(verbatim: name(current)).translating(phase).font(Tone.title(width < 330 ? 20 : 24))
          .lineLimit(width < 285 ? 3 : 2, reservesSpace: true).minimumScaleFactor(0.74)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 2)
        Text(current + "  /  " + (page == .colours ? String(format: "%02d",sample.photo) : pair[side].serial))
          .font(.caption.weight(.medium)).monospacedDigit().opacity(0.72).fixedSize()
      }
      if page == .colours { colourPlate(width).transition(.opacity) }
      else { comparison(width).transition(.opacity) }
    }.frame(width: width)
  }
  private var controls: some View {
    VStack(spacing: 18) {
      if page == .colours { colourTools.transition(.opacity) }
      else { sizeTools.transition(.opacity) }
      Divider()
      works
    }
  }
  var body: some View {
    GeometryReader { geo in
      let width = min(PageHeader(geo.size).spread(1100, upTo: 1420),
                      max(1, geo.size.width - (geo.size.width < 600 ? 36 : 76)))
      let wide = width >= 680
      let left = wide ? min(max(width*0.55, width-520), width-326) : width
      VStack(spacing: geo.size.height < 500 ? 3 : 10) {
        heading
        ChoiceRail(labels: MaterialPage.allCases.map { studio.text($0.label) },
                   selected: page.rawValue, phase: phase, labelInset: 5) { show(MaterialPage.allCases[$0]) }
        PageScroll {
          if wide {
            HStack(alignment: .top, spacing: 26) {
              plate(width: left)
              controls.frame(width: width-left-26)
            }.padding(.vertical, 15)
              .padding(.top, min(80, max(0, (geo.size.height - 900) * 0.16)))
          } else {
            VStack(spacing: 15) {
              plate(width: left)
              controls
            }.padding(.vertical, 10)
          }
        }.scrollBounceBehavior(.basedOnSize)
      }.frame(width: width).padding(.top, 6).padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
    .background(Tone.paper.ignoresSafeArea()).pageOrigin(studio.immersive)
    .statusBarHidden(studio.immersive)
    .persistentSystemOverlays(studio.immersive ? .hidden : .automatic)
    .accessibilityAction(.escape) { dismiss() }
    .task {
      if PageSample.tracingEntry && ProcessInfo.processInfo.environment["TATATA_MATERIAL_REPLAY"] == "1" {
        try? await replayMaterials()
      }
    }
    .fullScreenCover(isPresented: $measuring) {
      LifeSize(leaf: pair[side], calibration: $pointsPerMM).environmentObject(studio)
    }
    .fullScreenCover(isPresented: $composing) {
      ArrangementEditor(plant: plant(sample.sku)).environmentObject(studio)
    }
    .sheet(isPresented: $printing) {
      ColourProof(plant: plant(sample.sku), sample: sample).environmentObject(studio)
    }
  }
}

// Explicit device replay only. Never change the visitor’s saved colours or initiate sharing.
extension MaterialBook {
  @MainActor private func replayMaterials() async throws {
    func wait(_ ms: Int) async throws { try await Task.sleep(for: .milliseconds(ms)) }
    try await wait(760)
    let original = saved
    for p in studio.plants {
      selectPlant(p.sku)
      let picks = ThreadSample.samples(p.sku)
      select(picks[1])
      select(picks[4])
      try await wait(135)
      guard sample.id == picks[4].id, let image = await Resources.load(sample.path, 1440),
            image.size.height > 100 else { return }
    }
    print("MaterialReplay photos 17 rapid picks"); fflush(stdout)
    select(sample.nearest[0])
    closer = true
    let selected = sample
    for lang in ["zh", "en", "it"] {
      studio.translate(to: lang, reduce: reduce)
      try await wait(900)
      guard studio.lang == lang, sample.id == selected.id, closer,
            let card = await ColourCard.render(plant(current), sample, lang: lang),
            card.cgImage?.width == 1440, card.cgImage?.height == 1800,
            let png = await card.cardPNG(), png.count > 10_000 else { return }
      print("MaterialReplay card", lang, sample.id, png.count); fflush(stdout)
    }
    show(.scale)
    side = 0
    selectPlant("CAB01")
    side = 1
    selectPlant("ANA17")
    pair[1] = .largest("ANA17")
    try await wait(820)
    for leaf in pair {
      guard let result = await Resources.load(leaf.path, 1440), result.size.height > 500 else { return }
    }
    guard pair[0].sku == "CAB01", pair[1].size.height > 200 else { return }
    pair[1] = LeafMeasure(sku: "ANA17", photo: 2)
    studio.translate(to: "en", reduce: reduce)
    try await wait(50)
    studio.translate(to: "zh", reduce: reduce)
    try await wait(970)
    guard studio.lang == "zh", pair[1].photo == 2, saved == original else { return }
    show(.colours)
    try await wait(570)
    guard current == "ANA17" else { return }
    print("MaterialReplay CAB01 ANA17 both lengths rapid-zh saved unchanged"); fflush(stdout)
    dismiss()
  }
}

private struct LifeSize: View {
  let leaf: LeafMeasure
  @Binding var calibration: CGFloat?
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var tuning = true
  @State private var width: CGFloat = 135
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.62)
  }
  private func tune(_ editing: Bool) {
    if !editing { calibration = width / 30 }
    withAnimation(reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.36)) { tuning = editing }
  }
  private var ruler: some View {
    Canvas { context, size in
      var path = Path()
      for i in 0...30 {
        let x = size.width * CGFloat(i)/30
        path.move(to: CGPoint(x: x, y: 1))
        path.addLine(to: CGPoint(x: x, y: i%10 == 0 ? 23 : i%5 == 0 ? 16 : 9))
      }
      path.move(to: CGPoint(x: 0, y: 1))
      path.addLine(to: CGPoint(x: size.width, y: 1))
      context.stroke(path, with: .color(Tone.ink), lineWidth: 1)
    }.frame(width: width, height: 25)
  }
  private var calibrationPanel: some View {
    VStack(spacing: 18) {
      Image(systemName: "ruler").font(.title)
      line(t("校准这块屏幕","Calibrate this display","Calibra lo schermo")).font(Tone.title(25))
      Text(t("将实体尺贴近屏幕，调节下方线段，让两端长刻度之间正好是 3 厘米。仅本次查看有效，换屏请重新校准。",
             "Hold a ruler to the screen. Adjust the line so its ends are 3 cm apart. Applies to this visit only. Recalibrate on a different display.",
             "Appoggia un righello allo schermo. Regola la distanza tra gli estremi a 3 cm. Vale per questa visita. Ripeti se cambi schermo."))
        .translating(studio.letterPhase).font(.subheadline).multilineTextAlignment(.center)
        .lineSpacing(4).lineLimit(5, reservesSpace: true).minimumScaleFactor(0.85)
      ruler
      Text("3 cm").font(.headline)
      HStack {
        Button { width = max(45, width-0.5) } label: { Image(systemName: "minus").frame(width: 44, height: 44) }
          .accessibilityLabel(t("缩短","Shorten","Accorcia"))
        Slider(value: $width, in: 45...260, step: 0.5).accessibilityLabel(t("校准线","Calibration line","Linea di calibrazione"))
        Button { width = min(260, width+0.5) } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
          .accessibilityLabel(t("加长","Lengthen","Allunga"))
      }
      Button { tune(false) } label: {
        line(t("已对齐，查看约 1∶1","Aligned · view at ≈ 1:1","Allineato · vedi a ≈ 1:1"))
          .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
          .foregroundStyle(Tone.paper).background(Tone.ink, in: Capsule())
      }
    }.frame(maxWidth: 390).padding(.vertical, 12)
  }
  var body: some View {
    VStack(spacing: 8) {
      HStack(spacing: 2) {
        Text(leaf.sku + "  /  " + leaf.serial).font(.caption.weight(.semibold))
        Spacer(minLength: 2)
        LanguageStrip()
        Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
          .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      }.frame(maxWidth: 740)
      if tuning || calibration == nil {
        GeometryReader { geo in
          PageScroll(indicators: true) {
            calibrationPanel.frame(maxWidth: .infinity, minHeight: geo.size.height)
          }.scrollBounceBehavior(.basedOnSize)
        }.transition(.opacity)
      } else if let scale = calibration {
        HStack {
          line(leaf.caption(studio.lang)).font(.subheadline.monospacedDigit())
          Spacer()
          Button { tune(true) } label: {
            line(t("重新校准","Recalibrate","Ricalibra")).font(.subheadline.weight(.medium)).frame(minHeight: 44)
          }
        }.frame(maxWidth: 740)
        GeometryReader { geo in
          ScrollView([.horizontal, .vertical]) {
            Shot(leaf.path, size: 1920, fill: false)
              .frame(width: leaf.drawing.width * scale, height: leaf.drawing.height * scale)
              .padding(15).frame(minWidth: geo.size.width, minHeight: geo.size.height)
          }.defaultScrollAnchor(.center)
        }.transition(.opacity)
        line(t("约 1∶1 · 拖动查看整片绣叶","≈ 1:1 · Drag to explore","≈ 1:1 · Trascina per esplorare"))
          .font(.footnote.weight(.medium))
        ruler
        Text("3 cm").font(.caption)
      }
    }.padding(.horizontal, 18).padding(.vertical, 9)
      .foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
      .background(Tone.paper.ignoresSafeArea()).statusBarHidden(studio.immersive)
      .onAppear {
        if let calibration { width = calibration * 30; tuning = false }
      }
  }
}

private struct ColourCard: View {
  let plant: Plant
  let sample: ThreadSample
  let lang: String
  let photo: UIImage
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("Tatata").font(Tone.title(31))
        Spacer()
        Text(plant.sku + "  /  " + sample.serial).font(.system(size: 12, design: .monospaced))
      }.frame(height: 52)
      Divider()
      HStack(spacing: 18) {
        Image(uiImage: photo).resizable().scaledToFit().frame(width: 156, height: 208)
          .clipShape(RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 9) {
          ForEach(ThreadSample.samples(plant.sku)) { item in
            HStack(spacing: 8) {
              RoundedRectangle(cornerRadius: 6).fill(item.colour)
                .frame(width: 33, height: 33)
                .overlay(RoundedRectangle(cornerRadius: 8).inset(by: -2)
                  .strokeBorder(Tone.ink.opacity(item.id == sample.id ? 1 : 0)))
              VStack(alignment: .leading, spacing: 3) {
                Text(item.site.name[lang] ?? "").font(.system(size: 12, weight: .medium))
                  .lineLimit(1).minimumScaleFactor(0.7)
                Text(item.hex).font(.system(size: 10, design: .monospaced)).opacity(0.75)
              }
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 244)
      Rectangle().fill(sample.colour).frame(height: 5)
      Spacer()
      Text(plant.copy(lang).name).font(Tone.title(23)).lineLimit(1).minimumScaleFactor(0.65)
      Spacer().frame(height: 13)
      Text(lang == "zh" ? "绣线色彩图鉴   ·   照片参考色   /   sRGB" :
        lang == "it" ? "Colori dei fili   ·   Campioni fotografici   /   sRGB" :
        "Thread colours   ·   Photo samples   /   sRGB")
        .font(.system(size: 11)).opacity(0.82)
      Spacer()
    }.padding(.horizontal, 22).padding(.vertical, 16)
      .frame(width: 360, height: 450).background(Tone.paper).foregroundStyle(Tone.ink)
      .environment(\.displayScale, 4)
  }
  @MainActor static func render(_ p: Plant, _ s: ThreadSample, lang: String) async -> UIImage? {
    guard let photo = await Resources.load(s.path, 1440), !Task.isCancelled else { return nil }
    let renderer = ImageRenderer(content: Self(plant: p, sample: s, lang: lang, photo: photo))
    renderer.scale = 4
    renderer.isOpaque = true
    return renderer.uiImage
  }
}

private struct ColourProof: View {
  let plant: Plant
  let sample: ThreadSample
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @State private var proof: UIImage?
  @State private var file: PrintPNG?
  @State private var saving = false
  @State private var error = false
  private var filename: String { "Tatata-\(sample.sku)-\(sample.serial)-\(studio.lang)" }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.7)
  }
  var body: some View {
    VStack(spacing: 12) {
      HStack {
        LanguageStrip()
        Spacer()
        Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
          .accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
      }
      ZStack {
        if let proof {
          Image(uiImage: proof).resizable().scaledToFit()
            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
            .translating(studio.letterPhase)
        } else if !error { ProgressView() }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
      if error {
        line(studio.wording("无法保存配色卡","Could not save the card","Salvataggio non riuscito"))
      }
      HStack(spacing: 12) {
        Button { saving = true } label: {
          line(studio.wording("保存配色卡","Save card","Salva scheda")).frame(maxWidth: .infinity, minHeight: 46)
            .background(Tone.ink.opacity(0.09), in: Capsule())
        }
        if let file, file.name == filename, let proof {
          ShareLink(item: file, preview: SharePreview("Tatata", image: Image(uiImage: proof))) {
            line(studio.wording("分享","Share","Condividi")).frame(maxWidth: .infinity, minHeight: 46)
              .foregroundStyle(Tone.paper).background(Tone.ink, in: Capsule())
          }
        } else { Color.clear.frame(maxWidth: .infinity).frame(height: 46) }
      }.disabled(file?.name != filename || studio.letterPhase != 0).font(.subheadline.weight(.medium))
    }.padding(18).foregroundStyle(Tone.ink).tint(Tone.ink).buttonStyle(TouchStyle())
      .background(Tone.paper.ignoresSafeArea())
      .task(id: filename) {
        let key = filename
        error = false
        guard let image = await ColourCard.render(plant, sample, lang: studio.lang),
              let data = await image.cardPNG() else {
          if !Task.isCancelled { error = true }
          return
        }
        guard !Task.isCancelled, filename == key else { return }
        proof = image
        file = PrintPNG(data: data, name: key)
      }
      .fileExporter(isPresented: $saving, document: file.map { PrintFile($0.data) },
                    contentType: .png, defaultFilename: filename) { result in
        if case .failure = result { error = true }
      }
  }
}
