import SwiftUI

// Audition a show without touching the visitor's deck or saved playlist.
// A thumbnail changes the preview only. Playback follows the exhibition order.
struct ThemeGallery: View {
  private struct Selection: Equatable {
    let theme: StitchTheme
    let index: Int
  }
  private struct Panel {
    let selection: Selection
    let image: UIImage
  }
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var theme: StitchTheme
  @State private var positions: [StitchTheme: Int] = [:]
  @State private var detail = false
  @State private var panel: Panel?
  @State private var failure: Selection?
  @State private var retry = 0

  init(initial: StitchTheme) { _theme = State(initialValue: initial) }

  private var motion: Animation { reduce ? .easeOut(duration: 0.16) : .smooth(duration: 0.39) }
  private var order: [Int] { theme.sequence(skus: studio.plants.map(\.sku)) }
  private var selected: Int? {
    if let index = positions[theme], order.contains(index) { return index }
    return order.first
  }
  private var selection: Selection? { selected.map { Selection(theme: theme, index: $0) } }
  private var ready: Bool {
    panel != nil && panel?.selection == selection && studio.selectedLanguage == studio.lang
  }
  private func t(_ zh: String, _ en: String, _ it: String) -> String {
    studio.wording(zh, en, it)
  }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.62)
  }
  private func select(_ category: StitchTheme) {
    guard category != theme else { return }
    withAnimation(motion) { theme = category }
  }
  private func preview(_ index: Int) {
    guard order.contains(index), selected != index else { return }
    withAnimation(motion) { positions[theme] = index }
  }
  private func step(_ delta: Int) {
    let works = order
    guard let selected, let current = works.firstIndex(of: selected) else { return }
    preview(works[(current + delta + works.count) % works.count])
  }
  private func load(_ key: Selection?) async {
    guard let key, selection == key else { return }
    failure = nil
    guard key != panel?.selection else { return }
    let plant = studio.plants[key.index]
    let image = await Resources.load(plant.foliage, 1440)
    guard !Task.isCancelled, selection == key else { return }
    guard let image else { failure = key; return }
    withAnimation(motion) { panel = Panel(selection: key, image: image) }
  }

  private var topics: some View {
    ChoiceRail(labels: StitchTheme.allCases.map { studio.text($0.label) },
               selected: theme.rawValue, phase: studio.letterPhase, labelInset: 3) { i in
      select(StitchTheme.allCases[i])
    }
  }
  private func header(short: Bool) -> some View {
    HStack(spacing: 4) {
      if short { topics }
      else { line(t("绣叶主题展", "Themed exhibitions", "Mostre a tema")).font(Tone.title(23)) }
      Spacer(minLength: 0)
      LanguageStrip()
      Button { studio.browsingThemes = false } label: {
        Image(systemName: "xmark").frame(width: 44, height: 44)
      }.keyboardShortcut(.cancelAction).accessibilityLabel(studio.t("close"))
    }
  }

  private func image(_ panel: Panel, height: CGFloat) -> some View {
    let plant = studio.plants[panel.selection.index]
    let study = StitchStudy.studies[plant.sku]
    let point = panel.selection.theme == .edges ? study?.edge : study?.motif
    let size = CGSize(width: height * 0.75, height: height)
    let offset = point.map { StitchStudy.offset(center: $0, in: size) } ?? .zero
    let label = detail ? t("查看全貌", "Show full leaf", "Mostra la foglia") :
      t("放大纹样", "Show detail", "Mostra il dettaglio")
    return Button {
      withAnimation(reduce ? motion : .timingCurve(0.26, 0.07, 0.18, 1, duration: 0.68)) {
        detail.toggle()
      }
    } label: {
      ZStack {
        Image(uiImage: panel.image).resizable()
          .frame(width: size.width, height: size.height)
          .scaleEffect(detail ? StitchStudy.zoom : 1)
          .offset(detail ? offset : .zero)
          .id(plant.sku + (reduce && detail ? "-detail" : ""))
          .transition(.opacity)
      }.frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Tone.ink.opacity(0.10), radius: 10, y: 5)
        .overlay(alignment: .bottomTrailing) {
          Image(systemName: detail ? "minus.magnifyingglass" : "plus.magnifyingglass")
            .font(.subheadline.weight(.medium)).frame(width: 31, height: 31)
            .background(Tone.paper.opacity(0.90), in: Circle()).padding(7)
        }
    }.buttonStyle(.plain)
      .accessibilityLabel(plant.copy(studio.lang).name + " · " + label)
      .accessibilityAdjustableAction { direction in
        if direction == .increment { step(1) } else if direction == .decrement { step(-1) }
      }
      .simultaneousGesture(DragGesture(minimumDistance: 18).onEnded { value in
        let move = value.translation
        if abs(move.width) > max(28, abs(move.height) * 1.4) { step(move.width < 0 ? 1 : -1) }
      })
  }

  private func caption(_ panel: Panel, compact: Bool, short: Bool = false) -> some View {
    let key = panel.selection
    let plant = studio.plants[key.index]
    let note = key.theme.sample(plant.sku)?.note ?? [:]
    return VStack(spacing: short ? 3 : compact ? 6 : 8) {
      HStack(spacing: 10) {
        Text(verbatim: plant.sku).tracking(1).font(.caption.monospaced().weight(.medium))
        HStack(spacing: 4) {
          ForEach(plant.palette, id: \.rgb) { shade in
            Capsule().fill(Color(uiColor: shade.uiColor)).frame(width: 18, height: 6)
              .overlay(Capsule().strokeBorder(Tone.ink.opacity(0.1)))
          }
        }.accessibilityElement(children: .ignore)
          .accessibilityLabel(plant.palette.map { studio.text($0.name) }.joined(separator: ", "))
      }.frame(height: 17)
      Text(verbatim: plant.copy(studio.lang).name)
        .translating(studio.letterPhase).font(Tone.title(short ? 17 : compact ? 18 : 22))
        .lineLimit(short ? 1 : 2).minimumScaleFactor(0.62).frame(height: short ? 23 : compact ? 44 : 52)
      Text(verbatim: studio.text(note)).translating(studio.letterPhase)
        .font(.system(size: short ? 13 : compact ? 14 : 16)).lineSpacing(2)
        .lineLimit(short ? 3 : 4).minimumScaleFactor(0.72)
        .frame(height: short ? 47 : compact ? 59 : 67, alignment: .top)
    }.multilineTextAlignment(.center).frame(maxWidth: 430)
      .id(plant.sku + "-" + String(key.theme.rawValue)).transition(.opacity)
  }

  @ViewBuilder private var loading: some View {
    if selection == nil || failure == selection {
      Button { retry += 1 } label: {
        line(t("重新载入", "Reload", "Ricarica")).padding().background(Tone.gold, in: Capsule())
      }
    } else { ProgressView() }
  }

  private func stage(_ height: CGFloat, wide: Bool, compact: Bool) -> some View {
    let axis = wide ? AnyLayout(HStackLayout(spacing: 20)) : AnyLayout(VStackLayout(spacing: 14))
    return ZStack {
      if let panel, failure != selection {
        axis {
          image(panel, height: height)
          caption(panel, compact: compact)
        }.allowsHitTesting(panel.selection == selection)
      } else { loading }
    }.frame(maxWidth: .infinity, minHeight: wide ? height : height + (compact ? 146 : 166))
  }

  private func thumbnails(_ height: CGFloat) -> some View {
    GeometryReader { geo in
      ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 11) {
            ForEach(order, id: \.self) { i in
              let plant = studio.plants[i]
              let active = selected == i
              Button { preview(i) } label: {
                Shot(plant.foliage, size: 200)
                  .frame(width: height * 0.75, height: height)
                  .clipShape(RoundedRectangle(cornerRadius: 9))
                  .overlay(RoundedRectangle(cornerRadius: 11).inset(by: -2)
                    .stroke(active ? Tone.gold : Tone.ink.opacity(0.12), lineWidth: active ? 3 : 1))
              }.id(i).accessibilityLabel(plant.copy(studio.lang).name)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
          }.padding(5).frame(minWidth: geo.size.width)
        }.scrollBounceBehavior(.basedOnSize)
          .task(id: selection) {
            guard let value = selection else { return }
            try? await Task.sleep(for: .milliseconds(35))
            guard !Task.isCancelled else { return }
            withAnimation(motion) { reader.scrollTo(value.index, anchor: .center) }
          }
      }
    }.frame(height: height + 10)
  }

  private func programme(_ size: CGSize, compact: Bool) -> some View {
    let wide = size.width >= 530 && size.height < size.width * 1.12
    let thumb: CGFloat = compact ? 60 : 76
    let reserve: CGFloat = compact ? 116 : 150
    let h = min(wide ? size.width * 0.53 : size.width * 0.99,
                max(wide ? 134 : 112, min(470, size.height - reserve - (wide ? 0 : compact ? 146 : 166))))
    return ScrollView(showsIndicators: false) {
      VStack(spacing: compact ? 8 : 13) {
        heading(compact)
        stage(h, wide: wide, compact: compact)
        thumbnails(thumb)
      }.frame(minHeight: size.height)
    }.scrollBounceBehavior(.basedOnSize)
  }

  private func heading(_ compact: Bool) -> some View {
    let position = selected.flatMap { order.firstIndex(of: $0) } ?? 0
    return HStack(spacing: 8) {
      line(studio.text(theme.exhibitionTitle)).font(Tone.title(compact ? 20 : 26))
        .id(theme.id).transition(.opacity)
      Spacer(minLength: 0)
      Image(systemName: studio.exhibitOptions.shuffled ? "shuffle" : "repeat")
        .accessibilityLabel(studio.exhibitOptions.shuffled ?
          t("随机播放", "Shuffle", "Ordine casuale") : t("顺序播放", "In order", "In ordine"))
      Text("\(position + 1) / \(order.count)").font(.subheadline.monospacedDigit())
        .contentTransition(reduce ? .opacity : .numericText())
    }.frame(height: compact ? 29 : 36)
  }

  private func landscape(_ size: CGSize) -> some View {
    let height = min(size.width * 0.48, max(110, size.height - 6))
    return HStack(spacing: 16) {
      Group {
        if let panel, failure != selection {
          image(panel, height: height)
        } else { loading }
      }.frame(width: height * 0.75)
      ScrollView(showsIndicators: false) {
        VStack(spacing: 3) {
          heading(true)
          if let panel { caption(panel, compact: true, short: true) }
          thumbnails(44)
        }.frame(minHeight: size.height)
      }.scrollBounceBehavior(.basedOnSize)
    }
  }

  private var actions: some View {
    HStack(spacing: 10) {
      Button { studio.useTheme(theme, play: false) } label: {
        line(t("使用主题", "Use theme", "Applica")).font(.subheadline.weight(.semibold))
          .frame(maxWidth: .infinity, minHeight: 46)
          .background(Tone.ink.opacity(0.08), in: Capsule())
      }
      Button { studio.useTheme(theme, play: true) } label: {
        HStack(spacing: 6) {
          Image(systemName: "play.fill").font(.caption)
          line(t("使用并播放", "Use & play", "Applica e avvia"))
        }.font(.subheadline.weight(.semibold))
          .frame(maxWidth: .infinity, minHeight: 46)
          .background(Tone.gold, in: Capsule())
      }
    }.disabled(!ready).opacity(ready ? 1 : 0.48)
  }

  var body: some View {
    GeometryReader { geo in
      let compact = geo.size.height < 700
      let short = geo.size.width >= 480 && geo.size.height < 500
      VStack(spacing: short ? 3 : compact ? 6 : 12) {
        header(short: short)
        if !short { topics }
        GeometryReader { inside in
          if short { landscape(inside.size) }
          else { programme(inside.size, compact: compact) }
        }
        actions
      }.padding(.horizontal, geo.size.width < 360 ? 12 : 18)
        .padding(.vertical, compact ? 5 : 14)
        .frame(maxWidth: 920, maxHeight: .infinity)
        .frame(maxWidth: .infinity)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .buttonStyle(TouchStyle()).preferredColorScheme(.light)
      .task(id: selection) { await load(selection) }
      .task(id: retry) { if retry > 0 { await load(selection) } }
      .animation(reduce ? .easeOut(duration: 0.14) : Tone.resize, value: studio.lang)
  }
}
