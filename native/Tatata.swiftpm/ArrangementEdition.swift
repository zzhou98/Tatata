import SwiftUI

// The photo stays in its native 3:4 frame. Only the paper, thread and
// typography change across sizes. The same view is used for preview and PNG.
struct EditionPrint: View {
  let design: PlantArrangement
  let savedName: String
  let edition: ArrangementEdition
  let threads: [ThreadColor]
  let language: String
  let phase: Double

  private var square: Bool { edition.format == .square }
  private var tall: Bool { edition.format == .story }
  private var trim: Color {
    guard let thread = threads.first(where: { $0.rgb == edition.colour }) else { return Tone.ink }
    return Color(uiColor: thread.uiColor)
  }
  private var line: some View {
    Rectangle().fill(trim).frame(height: 1.5)
      .overlay(Rectangle().fill(Tone.ink.opacity(0.18)))
  }
  private var mark: some View {
    HStack(spacing: 17) {
      line
      StoryMark().frame(width: square ? 102 : 117, height: 29)
      line
    }
  }
  private func portrait(_ width: CGFloat) -> some View {
    ArrangementArt(design: design, exporting: true, branded: false)
      .frame(width: width, height: width * 4 / 3)
      .overlay(Rectangle().strokeBorder(Tone.ink.opacity(0.14), lineWidth: 0.8))
      .padding(5).background(Tone.paper)
      .overlay(Rectangle().strokeBorder(trim, lineWidth: 1.5))
      .shadow(color: .black.opacity(0.105), radius: 5, y: 3)
  }
  private var swatches: some View {
    HStack(spacing: 4) {
      ForEach(threads, id: \.rgb) { thread in
        Capsule().fill(Color(uiColor: thread.uiColor))
          .frame(width: square ? 14 : 21, height: 6)
          .overlay(Capsule().strokeBorder(Tone.ink.opacity(0.13), lineWidth: 0.7))
      }
    }
  }
  private var words: some View {
    let heading = edition.heading(savedName, language: language)
    let titleSize: CGFloat = square ? (heading.count > 16 ? 20 : 26) : tall ? 35 : 30
    let messageSize: CGFloat = square ? (edition.note.count > 42 ? 16 : 18) : tall ? 21 : 18
    return VStack(spacing: square || tall ? 14 : 6) {
      Text(verbatim: heading).font(Tone.title(titleSize))
        .lineLimit(square ? 3 : 1).minimumScaleFactor(0.45).translating(phase)
        .fixedSize(horizontal: false, vertical: true)
      if !edition.note.isEmpty {
        Text(verbatim: edition.note).font(.system(size: messageSize))
          .lineLimit(square ? 7 : tall ? 4 : 3).minimumScaleFactor(0.55)
          .fixedSize(horizontal: false, vertical: true)
          .foregroundStyle(Tone.ink.opacity(0.88))
      }
      if !edition.signature.isEmpty {
        Text(verbatim: "— " + edition.signature).font(.system(size: tall ? 22 : 18, design: .serif).italic())
          .lineLimit(square ? 3 : 1).minimumScaleFactor(0.6)
          .fixedSize(horizontal: false, vertical: true)
      }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
  }
  var body: some View {
    let edge: CGFloat = tall ? 23 : 18
    ZStack {
      trim
      Rectangle().strokeBorder(Color.white.opacity(0.72), style: StrokeStyle(lineWidth: 1.35, dash: [4,3]))
        .padding(edge * 0.5)
      ZStack {
        Tone.paper
        Image(uiImage: Resources.image("paper-light.png",1600)).resizable().scaledToFill()
          .frame(width: 540 - 2*edge, height: edition.format.size.height - 2*edge).clipped().opacity(0.8)
        if square {
          HStack(spacing: 20) {
            portrait(261)
            VStack(spacing: 15) {
              mark
              words.frame(maxHeight: 315)
              swatches
            }
          }.padding(.horizontal, 17)
        } else {
          VStack(spacing: 0) {
            mark.frame(height: tall ? 84 : 55)
            portrait(tall ? 405 : 285)
            words.frame(maxHeight: .infinity).padding(.vertical, 7)
            swatches.frame(height: tall ? 19 : 12).padding(.bottom, tall ? 28 : 15)
          }.padding(.horizontal, tall ? 34 : 27)
        }
      }.padding(edge)
    }.frame(width: 540, height: edition.format.size.height)
      .foregroundStyle(Tone.ink).environment(\.dynamicTypeSize, .medium).clipped()
  }
}

struct EditionFormatRail: View {
  @Binding var edition: ArrangementEdition
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    ChoiceRail(labels: ArrangementEdition.Format.allCases.map(\.ratio), selected: edition.format.rawValue,
               phase: studio.letterPhase) { index in
      withAnimation(reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.36)) {
        edition.format = ArrangementEdition.Format.allCases[index]
      }
    }
  }
}

struct EditionEditor: View {
  let design: PlantArrangement
  let savedName: String
  let threads: [ThreadColor]
  let saved: Bool
  var folio: FolioPage? = nil
  var existingPrint: ArrangementEdition? = nil
  @State var draft: ArrangementEdition
  @State var remember: Bool
  @State var showLegend = true
  let apply: (ArrangementEdition, Bool, Bool) -> Void
  let cancel: () -> Void
  @EnvironmentObject private var studio: Studio
  @Environment(\.accessibilityReduceMotion) private var reduce
  @FocusState private var writing: Field?
  private enum Field { case title, note, signature }
  private var clean: ArrangementEdition { draft.cleaned(threads: threads) }
  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func line(_ value: String) -> some View {
    Text(verbatim: value).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.65)
  }
  private var motion: Animation { reduce ? .easeOut(duration: 0.14) : .smooth(duration: 0.36) }
  private var sample: some View {
    GeometryReader { geo in
      let size = draft.format.size
      Group {
        if var page = folio {
          let _ = page.words = clean
          let _ = page.showLegend = showLegend
          page
        } else {
          EditionPrint(design: design, savedName: savedName, edition: clean, threads: threads,
                       language: studio.lang, phase: studio.letterPhase)
        }
      }
        .id(draft.format).transition(.opacity)
        .shadow(color: .black.opacity(0.13), radius: 12, y: 6)
        .scaleEffect(min(geo.size.width / size.width, geo.size.height / size.height))
        .position(x: geo.size.width/2, y: geo.size.height/2)
    }.contentShape(Rectangle()).onTapGesture { writing = nil }
  }
  private func field(_ kind: Field, _ text: Binding<String>, _ hint: String, _ limit: Int) -> some View {
    HStack(spacing: 5) {
      TextField("", text: text, axis: kind == .note ? .vertical : .horizontal)
        .focused($writing, equals: kind).lineLimit(kind == .note ? 2 : 1, reservesSpace: true)
        .submitLabel(kind == .signature ? .done : .next)
        .onSubmit { writing = kind == .title ? .note : kind == .note ? .signature : nil }
        .overlay(alignment: kind == .note ? .topLeading : .leading) {
          if text.wrappedValue.isEmpty { line(hint).opacity(0.66).allowsHitTesting(false) }
        }.accessibilityLabel(hint)
      Text("\(text.wrappedValue.count)/\(limit)").font(.caption.monospacedDigit())
        .foregroundStyle(text.wrappedValue.count > limit ? Color.red : Tone.ink.opacity(0.72))
    }.padding(.horizontal, 13).padding(.vertical, 9).frame(minHeight: 45)
      .background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 13))
      .contentShape(Rectangle()).onTapGesture { writing = kind }
  }
  private func colour(_ thread: ThreadColor?, name: String) -> some View {
    let selected = draft.colour == thread?.rgb
    return Button {
      withAnimation(motion) { draft.colour = thread?.rgb }
    } label: {
      Circle().fill(thread.map { Color(uiColor: $0.uiColor) } ?? Tone.ink)
        .overlay(Circle().strokeBorder(Tone.ink.opacity(0.15)))
        .frame(width: 26, height: 26)
        .padding(3).overlay(Circle().strokeBorder(Tone.ink, lineWidth: selected ? 1.6 : 0))
        .frame(width: 44, height: 44).contentShape(Rectangle())
    }.accessibilityLabel(name).accessibilityAddTraits(selected ? .isSelected : [])
  }
  private var palette: some View {
    let original = t("品牌绿","Tatata green","Verde Tatata")
    let name = threads.first { $0.rgb == draft.colour }?.name[studio.lang] ?? original
    return VStack(spacing: 1) {
      HStack {
        line(t("绣线边框","Thread border","Bordo ricamato"))
        Spacer()
        line(name).opacity(0.75)
      }.font(.subheadline)
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 1) {
          colour(nil, name: original)
          ForEach(threads, id: \.rgb) { thread in
            colour(thread, name: thread.name[studio.lang] ?? "")
          }
        }
      }.frame(height: 44)
    }
  }
  private var controls: some View {
    VStack(spacing: 9) {
      if let folio {
        HStack {
          line(folio.isCover ? t("定制封面","Cover","Copertina") : t("本页题字","Page text","Testo della pagina"))
            .font(Tone.title(21))
          Spacer(minLength: 4)
          if let existingPrint {
            Button {
              withAnimation(motion) {
                draft = existingPrint.cleaned(threads: threads)
                draft.format = .portrait
              }
            } label: {
              line(t("沿用作品笺","Use print text","Usa la dedica")).font(.subheadline)
                .padding(.horizontal, 12).frame(height: 37).background(Tone.ink.opacity(0.07), in: Capsule())
            }
          }
        }.frame(minHeight: 44)
      } else {
        EditionFormatRail(edition: $draft)
      }
      palette
      field(.title, $draft.title, t("标题（选填）","Title (optional)","Titolo (facoltativo)"), ArrangementEdition.titleLimit)
      field(.note, $draft.note, t("写一句寄语","Write a message","Scrivi un pensiero"), ArrangementEdition.noteLimit)
      field(.signature, $draft.signature, t("署名","Signature","Firma"), ArrangementEdition.signatureLimit)
      if let folio {
        if !folio.isCover {
          Toggle(isOn: $showLegend.animation(motion)) {
            line(t("显示植物名和色卡","Show plant names and colours","Mostra nomi e colori"))
              .font(.subheadline)
          }.tint(Tone.ink).frame(minHeight: 44)
        }
        line(t("仅修改这本作品册。","Only this portfolio changes.","Modifica solo questo portfolio."))
          .font(.footnote).opacity(0.76)
      } else if saved {
        Toggle(isOn: $remember) {
          line(t("随这份收藏保存在本机","Keep with this design on this device","Salva con l’opera su questo dispositivo"))
            .font(.subheadline)
        }.tint(Tone.ink).frame(minHeight: 44)
      } else {
        line(t("仅本次使用，收藏搭配后可保留题字。","Save the arrangement to keep this text.",
               "Salva la composizione per conservare il testo.")).font(.footnote).opacity(0.76)
      }
      Button {
        withAnimation(motion) { draft = ArrangementEdition(); remember = false; showLegend = true }
      } label: {
        line(t("恢复默认","Reset","Ripristina")).font(.subheadline).frame(minHeight: 44)
      }
    }.padding(.vertical, 7).frame(maxWidth: 465)
  }
  var body: some View {
    GeometryReader { geo in
      let wide = (geo.size.width >= 650 && geo.size.width > geo.size.height * 0.86)
        || (geo.size.width >= 520 && geo.size.height < 500)
      let previewWidth = min(geo.size.width * 0.43, max(1, geo.size.height - 68) * 0.84, 750)
      VStack(spacing: 8) {
        HStack(spacing: 8) {
          LanguageStrip()
          Spacer(minLength: 0)
          Button { writing = nil; cancel() } label: {
            line(t("取消","Cancel","Annulla")).frame(minHeight: 44).padding(.horizontal, 5)
          }.keyboardShortcut(.cancelAction)
          Button {
            writing = nil
            apply(clean, saved && remember, showLegend)
          } label: {
            line(t("采用","Apply","Applica")).fontWeight(.medium)
              .frame(minWidth: 54, minHeight: 36).padding(.horizontal, 7)
              .background(Tone.gold, in: Capsule()).frame(minHeight: 44)
          }.disabled(!draft.valid).opacity(draft.valid ? 1 : 0.4)
        }
        let layout = wide ? AnyLayout(HStackLayout(spacing: 18)) : AnyLayout(VStackLayout(spacing: 8))
        layout {
          sample.frame(width: wide ? previewWidth : nil).frame(maxWidth: wide ? nil : .infinity,
                       maxHeight: wide ? .infinity : max(88, geo.size.height-465))
          PageScroll { controls.frame(maxWidth: .infinity) }
            .scrollDismissesKeyboard(.interactively)
            .frame(maxHeight: wide ? 540 : min(410, geo.size.height*0.66))
            .layoutPriority(wide ? 0 : 1)
        }
      }.frame(maxWidth: wide ? previewWidth + 18 + 465 : .infinity)
        .padding(.horizontal, 18).padding(.vertical, 8).frame(maxWidth: .infinity)
    }.foregroundStyle(Tone.ink).background(Tone.paper.ignoresSafeArea())
      .buttonStyle(TouchStyle())
      .task {
        guard studio.replayingPrint || studio.replayingFolio, !saved else { return }
        do {
          try await Task.sleep(for: .milliseconds(550))
          writing = .note
          try await Task.sleep(for: .milliseconds(820))
          draft.title = "Finestra"
          draft.note = "灯影落在叶间。"
          draft.signature = "Erica"
          draft.colour = threads.last?.rgb
          studio.translate(to: "en", reduce: reduce)
          try await Task.sleep(for: .milliseconds(880))
          studio.translate(to: "zh", reduce: reduce)
          studio.translate(to: "it", reduce: reduce)
          try await Task.sleep(for: .milliseconds(1080))
          guard writing == .note, draft.note == "灯影落在叶间。", studio.lang == "it" else { return }
          writing = nil
          print(studio.replayingFolio ? "FolioReplay keyboard preserved" : "EditionReplay keyboard preserved"); fflush(stdout)
          try await Task.sleep(for: .milliseconds(450))
          apply(clean, false, showLegend)
        } catch { return }
      }
      .animation(reduce ? .linear(duration: 0.14) : Tone.resize, value: studio.lang)
  }
}
