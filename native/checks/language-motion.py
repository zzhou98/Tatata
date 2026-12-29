"""Static release guard for localized card controls. Also test on device per AGENTS.md."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1] / "Tatata.swiftpm"
source = (root / "FlowerCard.swift").read_text()
editor = source.split("struct FlowerEditor: View {", 1)[1].split("struct FlowerOutput:", 1)[0]
phase = source.split("final class CardLanguage {", 1)[1].split("private struct CardLabelMotion:", 1)[0]
for key in ["LanguageMotion.exit", "LanguageMotion.enter", "Tone.resize", "phase.generation == token"]:
    if key not in phase:
        raise SystemExit(f"Review shared card language motion: {key}")
ideas = source.split("private struct GiftIdeas: View {", 1)[1].split("private struct GiftShelfRequest:", 1)[0]
for key in ["phase.change(to:", "CardLanguageStrip(", ".translating(phase)", "accessibilityReduceMotion",
            "GiftOccasion.allCases", "Text(verbatim: personal)", "apply(selection, language)"]:
    if key not in ideas:
        raise SystemExit(f"Review card ideas and translation: {key}")
if ".id(language)" in ideas or "writing.note ?? cardDraft.message" not in editor:
    raise SystemExit("Keep personal text and the selected idea across language changes")
print("Gift ideas, personal writing and language motion hooks checked")
signature = source.split("private struct GiftSignature: View {", 1)[1].split("private enum GiftChoice:", 1)[0]
for key in ["phase.change(to:", "CardLanguageStrip(", ".translating(phase)", "accessibilityReduceMotion",
            "GiftDay.locale(language)", "GiftDay.calendar", 'TextField("", text: $sender)', "phase.pending == nil"]:
    if key not in signature:
        raise SystemExit(f"Review gift date and signature controls: {key}")
if ".id(language)" in signature or "draft.signoff(14, phase.progress)" not in editor:
    raise SystemExit("Keep the signature, selected day and keyboard intact")
print("Signature, day, language and input identity checked")
shelf = source.split("private struct GiftShelf: View {", 1)[1].split("struct FlowerEditor: View {", 1)[0]
for key in ["phase.change(to:", "CardLanguageStrip(", ".translating(phase)", "accessibilityReduceMotion",
            'TextField("", text: $name)', "card.recipe.styled(on: current)", "Text(verbatim: card.name)"]:
    if key not in shelf:
        raise SystemExit(f"Review gift shelf motion and input: {key}")
if ".id(language)" in shelf or "writing.restore(next)" not in editor:
    raise SystemExit("Keep the card name and both writing fields intact")
print("Gift shelf language, title and style reuse hooks checked")
gift = (root / "CardGift.swift").read_text().split("struct FlowerReview: View {", 1)[1]
for key in ["phase.change(to:", "CardLanguageStrip(", ".translating(phase.progress)", "phase: phase.progress",
            "accessibilityReduceMotion", "phase.pending == nil", "rendered.request == request", "job == target"]:
    if key not in gift:
        raise SystemExit(f"Review gift languages and current output: {key}")
print("Gift layout, language, selection and export checks passed")
for key in ['t("视频", "Video", "Video")', "GiftMoviePlayer(", "autoplay: !reduce", "GiftMovieShare(",
            "request.layout.video", "guard job == target, !Task.isCancelled", "phase: phase.progress"]:
    if key not in gift:
        raise SystemExit(f"Review gift video playback and interruption: {key}")
print("Gift video translation, reduced motion and current request checked")
for key in ['t("纸封揭幕", "Paper sleeve", "Custodia di carta")', "reveal: reveal", "request.movieSeconds", "GiftTurn.fps"]:
    if key not in gift:
        raise SystemExit(f"Review gift sleeve and playback information: {key}")
for key in ["phase.change(to:", "CardLanguageStrip(",
            "Text(labels[i].1).translating(phase)", "value: selected",
            "paperName(style)).translating", "fabricName(fabric)).translating",
            "styleLabel(style)).translating", "ignoresSafeArea(.keyboard"]:
    if key not in editor:
        raise SystemExit(f"Review language motion and keyboard behavior: {key}")
for line in editor.splitlines():
    if "Picker(" in line and "比例" not in line:
        raise SystemExit(f"Use animated options for translated labels: {line}")
for key in ["正面", "赠言", "纸卡", "刺绣", "平面", "米白", "织纹", "叶影"]:
    if not re.search(r'options\(\[.*?text\("' + key + r'",[^\n]+?\).*?\], selected:', editor, re.S):
        raise SystemExit(f"Review translated options: {key}")
print("Localized card controls and animation hooks checked")

about = (root / "About.swift").read_text().split("struct AboutPage: View {", 1)[1]
for value in ["Text(hint)", "Text(label)", "Text(studio.text(items[i].text))",
              "Text(studio.text(release.title))", 'Text(studio.wording("当前版本", "Current", "Attuale"))',
              'Text(studio.wording("更新日志", "Release notes", "Novità"))',
              'Text(studio.wording("未找到相关更新", "No matching releases", "Nessuna versione trovata"))']:
    if value + ".translating(studio.letterPhase)" not in about:
        raise SystemExit(f"Review release note motion: {value}")
if ".id(studio.lang)" in about or "TextField(\"\", text: $query)" not in about:
    raise SystemExit("Keep release note search and scroll identity stable")
print("Release note motion hooks checked")

study = (root / "Embroidery.swift").read_text()
for value in ["Text(title)", 'Text(studio.wording("模拟光照", "Simulated light", "Luce simulata"))',
              r'Text(studio.wording("拖动分隔线 · 双指缩放", "Drag the divider · Pinch to zoom", "Trascina la linea · Pizzica per lo zoom"))',
              "Text(embroidery)", "Text(nature)", "Text(label(mode))", "Text(studio.studyTitle)", "Text(current)"]:
    if not re.search(re.escape(value) + r"\s*\.translating\(studio\.letterPhase\)", " ".join(study.split())):
        raise SystemExit(f"Review embroidery translation: {value}")
if ".id(studio.lang)" in study or ".id(focus == .nature)" in study:
    raise SystemExit("Keep the embroidery viewport and notes mounted across transitions")
print("Embroidery labels, tabs and reading position checked")

album = (root / "LeafBook.swift").read_text()
for hook in ("Text(value).translating(studio.letterPhase)", "Text(message).translating(studio.letterPhase)",
             "ChoiceRail(labels:", "phase: studio.letterPhase", "Tone.resize, value: studio.lang"):
    if hook not in album:
        raise SystemExit(f"Review leaf album translation {hook}")
if ".id(studio.lang)" in album:
    raise SystemExit("Keep leaf selection, preview and filters across language changes")
print("Leaf album, filters and arrangement ideas checked")

pose = (root / "LeafPose.swift").read_text()
for hook in ("Text(value).translating(studio.letterPhase)", "ChoiceRail(labels:",
             "phase: studio.letterPhase", "Tone.resize, value: studio.lang", "LanguageStrip()"):
    if hook not in pose:
        raise SystemExit(f"Review leaf pose translation {hook}")
if ".id(studio.lang)" in pose:
    raise SystemExit("Keep angles, depth and the selected leaf across language changes")
print("Leaf angles, comparison and layer controls checked")

collections = (root / "ArrangementCollections.swift").read_text()
for hook in ("Text(verbatim: caption).translating(studio.letterPhase)",
             "Text(verbatim: value).translating(studio.letterPhase)", 'TextField("", text: $draft.name)',
             "LanguageStrip()", "Tone.resize, value: studio.lang", "line(hint)"):
    if hook not in collections:
        raise SystemExit(f"Review collection controls {hook}")
if ".id(studio.lang)" in collections:
    raise SystemExit("Keep collection names and membership stable when translating")
print("Collection browser, membership, editor and leaf sources checked")

drafts = (root / "ArrangementDrafts.swift").read_text()
for hook in ("Text(verbatim: value).translating(studio.letterPhase)", 'TextField("", text: $name)',
             "LanguageStrip()", "Tone.resize, value: studio.lang", "line(hint)", "line(heading)"):
    if hook not in drafts:
        raise SystemExit(f"Review arrangement draft text {hook}")
if ".id(studio.lang)" in drafts:
    raise SystemExit("Keep draft name, selection and scroll state during translation")
print("Draft shelf, copy, rename and deletion prompts checked")

edition = (root / "ArrangementEdition.swift").read_text()
detail = (root / "Detail.swift").read_text()
sharing = detail.split("struct ArrangementShare: View {", 1)[1].split("private struct GalleryArt", 1)[0]
for page in (edition, sharing):
    for hook in ("LanguageStrip()", "Text(verbatim: value).translating(studio.letterPhase)",
                 "ChoiceRail(labels:", "phase: studio.letterPhase", "Tone.resize, value: studio.lang"):
        if hook not in page:
            raise SystemExit(f"Review arrangement print translation {hook}")
    if ".id(studio.lang)" in page:
        raise SystemExit("Keep print choices and writing focus mounted across a language change")
for hook in ("line(hint)", "line(name)", "TextField(\"\", text: text", ".translating(phase)"):
    if hook not in edition:
        raise SystemExit(f"Review print preview, thread names and input hints {hook}")
print("Print editor, heading, captions, sharing and format controls checked")

desk = (root / "FlowerCard.swift").read_text().split("struct CardDesk:", 1)[1].split("// Keep typing local", 1)[0]
for hook in ("struct DeskBlend: View, Animatable", "AnimatablePair<Double, Double>",
             "accessibilityReduceMotion", "value: surface", "texture(loom: false)", "texture(loom: true)"):
    if hook not in desk:
        raise SystemExit(f"Review flower card backdrop transition {hook}")
if ".id(surface)" in desk or "if surface !=" in desk:
    raise SystemExit("Keep both flower card textures mounted while changing backdrops")
print("Flower card backdrop layers and Reduce Motion hooks checked")

folio = (root / "ArrangementFolio.swift").read_text()
for hook in ("LanguageStrip()", "translating(studio.letterPhase)", ".translating(phase)",
             "Tone.resize", "accessibilityReduceMotion", "phase: studio.letterPhase",
             "studio.selectedLanguage != studio.lang", "key == request", "FolioZoom("):
    if hook not in folio:
        raise SystemExit(f"Review portfolio page and export state {hook}")
if ".id(studio.lang)" in folio or "EditionEditor(" not in folio:
    raise SystemExit("Preserve portfolio page order and captions across languages")
print("Portfolio page, captions, navigation and language-dependent export checked")

shelf = (root / "FolioShelf.swift").read_text()
for form in (shelf.split("struct FolioNameForm: View")[1].split("private struct FolioCover")[0],
             shelf.split("struct FolioShelf: View")[1]):
    for hook in ("LanguageStrip()", ".translating(studio.letterPhase)", "Tone.resize", "accessibilityReduceMotion"):
        if hook not in form:
            raise SystemExit(f"Review local portfolio translations and motion {hook}")
    if ".id(studio.lang)" in form:
        raise SystemExit("Keep the shelf, selected book and draft name mounted")
if "page.showLegend = showLegend" not in edition or "showLegend: page.showLegend" not in folio:
    raise SystemExit("Preserve page appearance when editing the translated preview")
print("Local portfolio shelf, name form and per-page legend checked")

atlas = (root / "StitchAtlas.swift").read_text()
for hook in ("LanguageStrip()", "ChoiceRail(", "phase: phase", "Tone.resize", "accessibilityReduceMotion",
             "Text(studio.text(theme.label)).translating", "Text(verbatim: plant.copy(studio.lang).name).translating",
             "Text(verbatim: studio.text(plate.sample.note)).translating", "pair == key", "initialFocus: item.focus"):
    if hook not in atlas:
        raise SystemExit(f"Review stitch atlas motion and pair state {hook}")
if ".id(studio.lang)" in atlas or ".task(id: studio.lang)" in atlas:
    raise SystemExit("Keep the atlas, photos and theme selections mounted when translating")
print("Stitch atlas tags, captions, selection and reader focus checked")

for hook in ("ChoiceRail(labels:", "selected: stop.rawValue, phase: studio.letterPhase",
             "localized { $0.text(site.note) }", "Text(title).translating(studio.letterPhase)",
             "Tone.resize, value: studio.lang", "touring && !reduce", "tourReturn.pose"):
    if hook not in study:
        raise SystemExit(f"Review stitch tour, light and language motion {hook}")
if ".task(id: studio.lang)" in study or ".id(stop)" in study.split("private struct StitchCanvas:")[1]:
    raise SystemExit("Keep the embroidery camera mounted through the tour")
print("Stitch tour translations, shared viewport, reduced motion and return position checked")

gallery = (root / "ThemeGallery.swift").read_text()
for hook in ("LanguageStrip()", "translating(studio.letterPhase)", "ChoiceRail(", "phase: studio.letterPhase",
             "Tone.resize", "accessibilityReduceMotion", "studio.selectedLanguage == studio.lang",
             "selection == key", "studio.text(theme.exhibitionTitle)", "studio.useTheme("):
    if hook not in gallery:
        raise SystemExit(f"Review themed exhibition controls and transitions: {hook}")
home = (root / "Tatata.swift").read_text()
for name in ("ExhibitionMessage", "CoverSeries", "ExhibitionWelcome"):
    block = home.split("private struct " + name + ":", 1)[1].split("\n}", 1)[0]
    if "exhibitFrom.theme" not in block or ".translating(studio.homeLetterPhase)" not in block:
        raise SystemExit(f"Review themed exhibition copy: {name}")
print("Exhibition selection, gallery, titles, labels and welcome checked")

story = (root / "Story.swift").read_text().split("private struct StudioPlate:", 1)[1]
for hook in ("LanguageStrip()", "translating(phase)", "studio.homeLetterPhase", "studio.letterPhase",
             "studio.text(moment.title)", "studio.text(moment.caption)", ".task(id: playback)",
             "Tone.resize", "accessibilityReduceMotion", "StudioOpeningView", "StudioAlbumReader"):
    if hook not in story:
        raise SystemExit(f"Review studio album and opening motion {hook}")
if ".id(studio.lang)" in story or ".task(id: studio.lang)" in story:
    raise SystemExit("Studio album must keep the same page and playhead when the language changes")
print("Studio album captions, motion, playback identity and opening checked")

notes = (root / "Detail.swift").read_text().split("struct BotanicalNotes:", 1)[1].split("\n}", 1)[0]
shelf = (root / "ExhibitionShelf.swift").read_text()
for view, hooks in [(notes, ("ChoiceRail(", "phase: phase", "studio.letterPhase", "translating(phase)",
                             "studio.text(entry.body)", "guide.photoIndex", "@Binding var tab")),
                    (shelf, ("LanguageStrip()", "translating(studio.letterPhase)", "studio.wording(",
                             "studio.selectedLanguage", "TextField(\"\", text: $draft)", "studio.applyPlan("))]:
    for hook in (*hooks, "Tone.resize", "accessibilityReduceMotion"):
        if hook not in view:
            raise SystemExit(f"Review leaf notes and exhibition archive transitions {hook}")
    if ".id(studio.lang)" in view or ".task(id: studio.lang)" in view:
        raise SystemExit("Language changes must preserve leaf selection and exhibition drafts")
print("Leaf notes and saved exhibitions checked for translated controls and stable selections")

detail = (root / "Detail.swift").read_text()
habitat = detail.split("struct HabitatNote:", 1)[1].split("// Keep rows alive only", 1)[0]
for hook in ("FieldText(passages: [field.habitat]", "translating(studio.letterPhase)", "translating(phase)",
             "FieldStudy.window(", "MagnifiedDetail(", "ChoiceRail(", "phase: phase", "Tone.resize",
             "accessibilityReduceMotion", "@Binding var detailed", "field.design, field.craft"):
    if hook not in habitat:
        raise SystemExit(f"Review habitat and embroidery study controls {hook}")
if ".id(studio.lang)" in habitat or ".task(id: studio.lang)" in habitat:
    raise SystemExit("Language changes must preserve the field study and its locator")
print("Habitat, design and stitch details checked for language motion and selection identity")

traits = (root / "StitchAtlas.swift").read_text().split("struct TraitLinks:", 1)[1]
for hook in ("TraitRibbon", "TraitIndex", "translating(studio.letterPhase)", "LanguageStrip()",
             "accessibilityReduceMotion", "Tone.resize", ".task(id: current)", "!Task.isCancelled",
             "selection.replacing(with:", "initialStop: item.stop", "pageChanged:", "value: studio.lang"):
    if hook not in traits:
        raise SystemExit(f"Review feature index selection, return and translation {hook}")
if ".id(studio.lang)" in traits or ".task(id: studio.lang)" in traits:
    raise SystemExit("Language changes must preserve selected tags and the focused feature")
print("Feature index labels, selection, reduced motion and reader links checked")

atlas_source = (root / "StitchAtlas.swift").read_text()
for hook in ("struct TagRows: Layout", "struct TagLabel: View", 'ForEach(["zh", "en", "it"]',
             "TagLabel(words: tag.label)", "layout(bounds.width, subviews)"):
    if hook not in atlas_source:
        raise SystemExit(f"Review tag wrapping and multilingual sizing {hook}")
app_source = (root / "Tatata.swift").read_text()
studio_source = (root / "Studio.swift").read_text()
if not all(hook in app_source for hook in ("exhibition: studio.exhibitionHidesBars",
                                            "let hidden = exhibition || studio.immersive",
                                            "content.statusBarHidden(hidden)")):
    raise SystemExit("Check exhibition status bar presentation")
if "exhibitOptions.focus && (welcoming || presenting)" not in studio_source:
    raise SystemExit("Check continuity between exhibition opening and playback")
print("Adaptive tag rows and immersive presentation checked")

paired = atlas_source.split("struct PairReader: View", 1)[1]
for hook in ("LanguageStrip()", "translating(studio.letterPhase)", "TagLabel(words: tag.label)",
             "ChoiceRail(labels:", "phase: studio.letterPhase", "Tone.resize, value: studio.lang",
             "accessibilityReduceMotion", "FeaturePassage(value:", ".task(id: targets)",
             "keys == targets, !Task.isCancelled", "FeatureInspector(item: item)", "reading.exchange()"):
    if hook not in paired:
        raise SystemExit(f"Review paired reading state, translations and image identity {hook}")
if "PairReader(start: start)" not in detail or "PairReader(start: start)" not in traits:
    raise SystemExit("Check paired reading from the record and filtered results")
print("Paired reading language motion, image identity, shared tags and both entrances checked")

for hook in ("LampElevation(light: $light", "light.elevation(at:", "LightPreludeView", "LanguageStrip()",
             "studio.text(LightPrelude.caption)", ".translating(phase)", "studio.homeLetterPhase", "Tone.resize",
             "studio.letterPhase", "accessibilityReduceMotion", "light.resetHeight(reduce:", "LightPrelude.lamp(at:"):
    if hook not in study:
        raise SystemExit(f"Review light elevation and exhibition preview: {hook}")
for hook in ("exhibitOptions.lightOpening", "studio.previewingLight", "LightPreludeView(plant:", "预览光影序章"):
    if hook not in home:
        raise SystemExit(f"Review light opening controls: {hook}")
if "opt.lightOpening" not in shelf or "LightPrelude.title" not in shelf:
    raise SystemExit("Review the saved exhibition introduction")
print("Light elevation, opening preview and saved exhibition labels checked")

# Catalyst DragGesture.Value.time can be based on uptime while TimelineView
# samples wall time. Mixing those clocks silently skips the entire glide.
track = study.split("private struct LampTrack: View {", 1)[1].split("private struct SheenControl:", 1)[0]
if "event.time" in track or "let now = Date.now" not in track or "light.slide(axis" not in track:
    raise SystemExit("Check tap timing against the light renderer clock")
print("Light slider gesture and rendering clock checked")

labels = (root / "ExhibitionShelf.swift").read_text().split("struct ExhibitionLabelReader: View {", 1)[1]
for hook in ("LanguageStrip()", "translating(phase)", "studio.letterPhase", "phase: phase",
             "accessibilityReduceMotion", "Tone.resize", "page == request", "studio.applyLabels(",
             "style.caption(for:", "ChoiceRail(", ".transition(.opacity)"):
    if hook not in labels:
        raise SystemExit(f"Review exhibition label preview and motion: {hook}")
if ".id(studio.lang)" in labels or ".task(id: studio.lang)" in labels:
    raise SystemExit("Language changes must preserve preview position and draft")
print("Exhibition label copy, face selection and language motion checked")

official = (root / "OfficialGallery.swift").read_text()
for hook in ("LanguageStrip()", "translating(studio.letterPhase)", "ChoiceRail(", "Tone.resize",
             "accessibilityReduceMotion", "phase == .active", "clock.pause(at:", "target == page",
             "ProgrammeOrder(", "page.advanced(by: 1, in: run)", "ShowGestures(", "SceneRail(", "chapterBar", "studio.editSeries(copy)", "studio.officialDraft",
             "TicketShelf(", "TicketThumbnail(", "CardLanguageStrip(", "local.change(to:", "ticketBook.refresh()",
             "TicketEditor(", "TicketArt(", "name == key", "output?.name == name", "translating(phase)",
             "ShowGuideReader(", "guide?.move(step)", "FieldStudy.window(site", "MagnifiedDetail(",
             "OfficialShow.sections", "ShowTitle(", "ThreadJoin(", "show.farewell",
             "OfficialScene.reveal", "withAnimation(motion)", "studio.leaveOfficial()"):
    if hook not in official:
        raise SystemExit(f"Review official exhibition motion and continuity: {hook}")
if ".id(studio.lang)" in official or ".task(id: studio.lang)" in official:
    raise SystemExit("Language changes must preserve the current scene and playback clock")
projection = official.split("private struct TicketDetail: View {", 1)[1].split("private struct ShowGuideReader:", 1)[0]
for hook in ("TicketProjection(", "TicketDetail(", "TicketArt(", "TicketOrder()", "MagnifiedDetail(",
             "ShowSceneView(", "phase: studio.letterPhase", "LanguageStrip()", "translating(studio.letterPhase)",
             "Tone.resize, value: studio.lang", "accessibilityReduceMotion", "phase == .active",
             "target.print == programme.current.print", "clock.started == start", "order?.retain(available)"):
    if hook not in projection:
        raise SystemExit(f"Review ticket projection and translation: {hook}")
print("Ticket selection, playback, seal and language identity checked")
print("Official exhibition language, scene identity and motion checked")

materials = (root / "Materials.swift").read_text()
for key in ["LanguageStrip()", "ChoiceRail(", ".translating(phase)", ".translating(studio.letterPhase)",
            "accessibilityReduceMotion", "MaterialPage.allCases", "leaf.caption(studio.lang)",
            "studio.text(sample.site.name)", "filename == key", "saved == original"]:
    if key not in materials:
        raise SystemExit(f"Review sample, calibration and export language motion: {key}")
if ".id(studio.lang)" in materials:
    raise SystemExit("Language must preserve the sample and measurement state")
print("Materials, shared ruler, colour export and rapid language hooks checked")

desk = (root / "ExhibitDesk.swift").read_text()
for key in ["LanguageStrip()", "translating(studio.letterPhase)", "Tone.resize", "accessibilityReduceMotion",
            "DeskSession.shared", "selection.intersection", "DeskPolicy.seconds", "TimelineView("]:
    if key not in desk:
        raise SystemExit(f"Review device management, language or expiry: {key}")
if ".id(studio.lang)" in desk or ".task(id: studio.lang)" in desk:
    raise SystemExit("Language must preserve device selection, downloads and installation")
print("Device selection, progress and language hooks checked")
