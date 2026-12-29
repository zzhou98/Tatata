import Foundation
import ImageIO

let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let catalog = try Catalog.load(at: root.appendingPathComponent("catalog.json"))
func checkGiftTurn() {
  precondition(GiftTurn.fps == 60 && GiftTurn.frames == 480 && GiftTurn.openingFrames == 120)
  let sleeve = (0..<GiftTurn.openingFrames).map(GiftTurn.opening)
  precondition(sleeve.first == 0 && sleeve.last == 1 && sleeve == sleeve.sorted())
  for video in [GiftRequest.Layout.portraitVideo, .squareVideo] {
    for height: CGFloat in [360, 450, 576, 640] {
      let size = CGSize(width: 1080, height: video == .squareVideo ? 1080 : 1920)
      let turn = GiftTurn(size: size, height: height)
      let start = turn.pose(0), end = turn.pose(GiftTurn.frames - 1)
      precondition(!start.reverse && end.reverse && start.lift == 0 && end.lift == 0)
      precondition(abs(turn.stock.width / turn.stock.height - 360 / height) < 0.0001)
      var changes = 0
      var reverse = false
      for i in 0..<GiftTurn.frames {
        let frame = turn.pose(i)
        if frame.reverse != reverse { changes += 1; reverse = frame.reverse }
        let p = frame.corners
        // Both faces have positive projected area and left-to-right text.
        let area = (p[1].x - p[0].x) * (p[0].y - p[3].y) + (p[1].y - p[0].y) * (p[3].x - p[0].x)
        precondition(area > 0 && p[1].x > p[0].x && p[2].x > p[3].x)
        for corner in p {
          precondition(corner.x > 20 && corner.x < size.width - 20 && corner.y > 20 && corner.y < size.height - 20,
                       "Movie frame clips at \(video) \(height) \(i) \(corner)")
        }
        if i <= GiftTurn.liftOff { precondition(p == start.corners) }
        if i >= GiftTurn.landing { precondition(p == end.corners) }
        if i > GiftTurn.liftOff && i < GiftTurn.landing {
          precondition(p != turn.pose(i - 1).corners)
        }
      }
      precondition(changes == 1)
    }
  }
  print("GiftTurn two canvases and four card sizes checked across 3840 projected frames")
}
checkGiftTurn()

func checkSignature(_ plant: Plant) throws {
  let day = GiftDay(Date(timeIntervalSince1970: 1709208000))
  precondition(day.year == 2024 && day.month == 2 && day.day == 29)
  let start = Date(timeIntervalSince1970: 1709164800)
  precondition(GiftDay(start, zone: TimeZone(secondsFromGMT: -36000)!).day == 28)
  precondition(GiftDay(start, zone: TimeZone(secondsFromGMT: 50400)!) == day)
  precondition(GiftDay(day.date!) == day)
  let bad = try JSONDecoder().decode(GiftDay.self, from: Data(#"{"year":2023,"month":2,"day":29}"#.utf8))
  precondition(bad.date == nil)
  let labels = ["zh", "en", "it"].map(day.label)
  precondition(Set(labels).count == 3 && labels.allSatisfy { $0.contains("29") && $0.contains("2024") })
  var draft = FlowerDraft(plant: plant, language: "zh")
  let legacy = try JSONEncoder().encode(GiftRecipe(draft))
  let json = String(decoding: legacy, as: UTF8.self)
  precondition(!json.contains("sender") && !json.contains("keepsake"))
  let decoded = try JSONDecoder().decode(GiftRecipe.self, from: legacy)
  precondition(decoded.restored(among: [plant])?.signed == false)
  let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: path) }
  let store = GiftArchive(directory: path)
  let other = FlowerDraft(plant: plant, language: "en", sender: "Lina")
  for sender in ["", "Lia", String(repeating: "叶", count: 22)] {
    for selected in [nil, day] {
      draft.sender = sender
      draft.keepsake = selected
      let saved = try store.save(draft, name: "test")
      let restored = try store.read(plants: [plant]).first!.recipe.restored(among: [plant])!
      precondition(restored.sender == sender && restored.keepsake == selected)
      precondition(saved.recipe.styled(on: other).sender == "Lina" && saved.recipe.styled(on: other).keepsake == nil)
      for layout in GiftRequest.Layout.allCases {
        let output = GiftRequest(layout, "it", reveal: true)
        precondition(output.accepts(restored) && output.reveal == layout.video)
        precondition(output.movieSeconds == (layout.video ? 10 : 8))
        precondition((output == GiftRequest(layout, "it")) == !layout.video)
        precondition(output.face(restored, back: true).sender == sender)
        precondition(output.face(restored, back: true).keepsake == selected)
        precondition(!output.filename(restored).contains("Lia") && !output.filename(restored).contains("2024"))
      }
      try store.remove(saved)
    }
  }
  for invalid in ["A\nB", String(repeating: "叶", count: 23)] {
    draft.sender = invalid
    precondition(!GiftRequest(.pdf, "zh").accepts(draft) && GiftRequest(.front, "zh").accepts(draft))
  }
  print("Signature, calendar, privacy, sleeve and legacy round trips checked", labels)
}
try checkSignature(catalog.plants[0])

func checkGiftIdeas(_ plants: [Plant]) throws {
  let languages = ["zh", "en", "it"]
  var unique = Set<String>()
  for plant in plants {
    var card = FlowerDraft(plant: plant, language: "zh")
    card.back = true
    card.recipient = "Ada"
    for occasion in GiftOccasion.allCases {
      card.occasion = occasion
      let data = try JSONEncoder().encode(GiftRecipe(card))
      let restored = try JSONDecoder().decode(GiftRecipe.self, from: data).restored(among: plants)!
      precondition(restored.note == nil && restored.occasion == occasion)
      for language in languages {
        guard let message = occasion.message(for: plant.sku, in: language) else {
          fatalError("Missing card idea for \(plant.sku) \(occasion) \(language)")
        }
        precondition(unique.insert(message).inserted && !occasion.title(language).isEmpty)
        for layout in GiftRequest.Layout.allCases {
          let face = GiftRequest(layout, language).face(restored, back: true)
          precondition(face.cleanNote == message && face.valid && face.cleanName == "Ada")
        }
      }
      var destination = FlowerDraft(plant: plants.last!, language: "en")
      destination.occasion = .gratitude
      let styled = GiftRecipe(card).styled(on: destination)
      precondition(styled.occasion == .gratitude && styled.message == destination.message)
    }
    for note in ["", "Buon viaggio.\n一路顺风！"] {
      card.occasion = .birthday
      card.note = note
      precondition(card.occasion == nil)
      let legacy = try JSONEncoder().encode(GiftRecipe(card))
      precondition(!String(decoding: legacy, as: UTF8.self).contains("\"occasion\""))
      var edited = try JSONDecoder().decode(GiftRecipe.self, from: legacy).restored(among: plants)!
      edited.language = "it"
      precondition(edited.message == note && edited.valid == !note.isEmpty)
      edited.note = nil
      precondition(edited.message == plant.copy("it").flowerMessage)
    }
  }
  precondition(unique.count == 204)
  print("GiftIdeas", unique.count, "localized notes, selection, personal edits, layout, legacy and reset checked")
}
try checkGiftIdeas(catalog.plants)

func checkSavedGifts(_ plants: [Plant]) throws {
  let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: path) }
  let store = GiftArchive(directory: path)
  var count = 0
  for (index, plant) in plants.enumerated() {
    for language in ["zh", "en", "it"] {
      for kind in [CardCollection.paper, .textile, .flat] {
        var card = FlowerDraft(plant: plant, language: language)
        card.collection = kind
        card.paper = PaperStyle.allCases[index % 3]
        card.fabric = FabricStyle.allCases[index % 5]
        card.style = FlowerStyle.allCases[index % 5]
        card.decorated = true
        card.shuffleTrim()
        card.tall = index.isMultiple(of: 2)
        card.paperDesk = .loom
        card.textileDesk = .plain
        card.recipient = "合欢 🍃"
        card.note = kind == .paper ? nil : (kind == .textile ? "" : "Buon viaggio,\ncon affetto.")
        card.instagram = true
        card.back = true
        let first = try store.save(card, name: "  Foglia   \(index) ")
        let reopened = try GiftArchive(directory: path).read(plants: plants)
        precondition(reopened.count == 1 && first.name == "Foglia \(index)")
        let loaded = reopened[0].recipe.restored(among: plants)!
        precondition(GiftRecipe(loaded) == GiftRecipe(card))
        precondition(loaded.valid == (kind != .textile))
        precondition(loaded.message == (card.note ?? plant.copy(language).flowerMessage))
        var another = FlowerDraft(plant: plants[(index + 1) % plants.count], language: "it")
        another.recipient = "Lina"
        another.code = false
        let next = first.recipe.styled(on: another)
        precondition(next.plant.sku == another.plant.sku && next.language == "it" && next.note == nil)
        precondition(next.recipient == "Lina" && !next.code && !next.instagram && !next.back)
        precondition(next.collection == kind && next.trims == loaded.trims && next.desk == loaded.desk)
        precondition(next.message == another.message && next.designID == loaded.designID)
        try store.remove(first)
        count += 1
      }
    }
  }
  var card = FlowerDraft(plant: plants[0], language: "en")
  func rejected(_ action: () throws -> Void) -> Bool {
    do { try action(); return false } catch { return true }
  }
  precondition(rejected { _ = try store.save(card, name: "  ") })
  let old = try store.save(card, name: "First")
  card.note = "Revised"
  let edit = try store.save(card, name: "Second", replacing: old)
  let copy = try store.save(card, name: "Copy")
  precondition(edit.id == old.id && copy.id != edit.id)
  precondition(rejected { _ = try store.save(card, name: "Other", replacing: old) })
  precondition(rejected { try store.remove(old) })
  try store.remove(edit)
  precondition(rejected { _ = try store.save(card, name: "Missing", replacing: edit) })
  let damaged = path.appendingPathComponent(copy.id.uuidString + ".json")
  var raw = try JSONSerialization.jsonObject(with: Data(contentsOf: damaged)) as! [String: Any]
  var recipe = raw["recipe"] as! [String: Any]
  recipe["trims"] = [:]
  raw["recipe"] = recipe
  try JSONSerialization.data(withJSONObject: raw).write(to: damaged)
  let valid = try store.save(card, name: "OK")
  let list = try store.read(plants: plants)
  precondition(list.map(\.id) == [valid.id] && FileManager.default.fileExists(atPath: damaged.path))
  print("GiftArchive", count, "card round trips, independent styles, conflicts and invalid data checked")
}
try checkSavedGifts(catalog.plants)

func checkTraitIndex(_ catalog: Catalog) {
  let plants = catalog.plants
  let profiles = PieceTraits.pieces
  precondition(Set(profiles.keys) == Set(plants.map(\.sku)))
  let groups = TraitGroup.allCases
  let options = groups.flatMap(\.options)
  precondition(options.count == 17 && Set(options).count == 17)
  for lang in ["zh", "en", "it"] {
    precondition(Set(profiles.values.map { $0.cue[lang]! }).count == plants.count)
    precondition(Set(ThreadTrait.allCases.map { $0.lesson[lang]! }).count == 6)
    for tag in options {
      let expected = plants.indices.filter { tag.matches(plants[$0].sku) }
      let label = tag.label[lang]!
      precondition(!label.isEmpty && !expected.isEmpty)
      let search = BrowseFilter(query: label).indices(in: catalog, saved: [])
      precondition(Set(expected).isSubset(of: Set(search)))
      precondition(BrowseFilter(traits: TraitSelection(tag)).indices(in: catalog, saved: []) == expected)
    }
  }
  var examples = 0
  for (i,p) in plants.enumerated() {
    let profile = profiles[p.sku]!
    precondition(!profile.forms.isEmpty && Set(profile.forms).count == profile.forms.count)
    precondition(profile.threads.count == 2 && Set(profile.threads).count == 2)
    precondition(Set(profile.threads.compactMap { profile.stop(for: $0) }).count == 2)
    let guide = BotanicalGuide.guides[p.sku]!
    precondition(guide.photoIndex(0, for: p) != nil)
    for thread in profile.threads {
      let stop = profile.stop(for: thread)!
      let site = StitchTour.tours[p.sku]![stop]
      precondition(site.note.count == 3)
      let form = PieceTag.form(profile.forms[0])
      var tags = TraitSelection(form)
      tags.toggle(.thread(thread))
      tags.toggle(.pattern(StitchTheme.themes(for: p.sku)[0]))
      precondition(tags.ordered.count == 3 && tags.matches(p.sku))
      let mixed = form.label["zh"]! + " " + thread.label["it"]! + " " + p.sku
      let filter = BrowseFilter(query: mixed, collection: p.collection, count: p.leafCount,
                                savedOnly: true, shade: p.palette.first!.rgb, traits: tags)
      precondition(filter.indices(in: catalog, saved: [p.id]) == [i])
      precondition(filter.indices(in: catalog, saved: []).isEmpty)
      tags.toggle(form)
      precondition(tags[.form] == nil && tags[.thread] == .thread(thread))
      examples += 1
    }
  }
  var combinations = 0
  for form in [nil] + LeafForm.allCases.map(Optional.some) {
    for theme in [nil] + StitchTheme.allCases.map(Optional.some) {
      for thread in [nil] + ThreadTrait.allCases.map(Optional.some) {
        var tags = TraitSelection()
        if let form { tags.toggle(.form(form)) }
        if let theme { tags.toggle(.pattern(theme)) }
        if let thread { tags.toggle(.thread(thread)) }
        let expected = plants.indices.filter { i in
          let sku = plants[i].sku
          let p = profiles[sku]!
          return (form.map { p.forms.contains($0) } ?? true)
            && (theme.map { StitchTheme.themes(for: sku).contains($0) } ?? true)
            && (thread.map { p.threads.contains($0) } ?? true)
        }
        precondition(BrowseFilter(traits: tags).indices(in: catalog, saved: []) == expected)
        for option in options {
          let next = tags.replacing(with: option)
          precondition(next[option.group] == option)
          for group in groups where group != option.group { precondition(next[group] == tags[group]) }
        }
        combinations += 1
      }
    }
  }
  precondition(combinations == 294 && examples == 34)
  print("Trait index checked", combinations, "combinations,", examples, "stitch links, ZH/EN/IT and combined filters")
}
checkTraitIndex(catalog)

func checkPairedReadings(_ plants: [Plant]) {
  let ids = plants.map(\.sku)
  let tags = TraitGroup.allCases.flatMap(\.options)
  let suggestions = PairGuide.suggestions
  precondition(Set(suggestions.keys) == Set(ids))
  precondition(PairedReading("unknown", among: ids) == nil)
  for lang in ["zh", "en", "it"] {
    precondition(Set(tags.map { $0.lesson[lang]! }).count == tags.count)
    precondition(Set(suggestions.values.map { $0.note[lang]! }).count == ids.count)
  }
  var pairs = 0
  for a in ids {
    precondition(PairedReading(a, among: [a]) == nil)
    let guide = suggestions[a]!
    let start = PairedReading(a, among: ids)!
    precondition(start.left == a && start.right == guide.other && start.group == guide.tag.group)
    precondition(start.common.contains(guide.tag) && start.guide?.note == guide.note)
    for b in ids where a != b {
      var pair = PairedReading(a, among: [a, b])!
      let common = tags.filter { $0.matches(a) && $0.matches(b) }
      precondition(pair.common == common && pair.right == b)
      pair.replace(with: "unknown")
      pair.replace(with: a)
      precondition(pair.left == a && pair.right == b)
      for g in TraitGroup.allCases {
        pair.show(g)
        for sku in [a, b] {
          let peer = sku == a ? b : a
          precondition(pair.tags(for: sku).contains(pair.selected(for: sku)!))
          for tag in pair.tags(for: sku) {
            let previous = pair.selected(for: peer)
            pair.choose(tag, for: sku)
            precondition(pair.selected(for: sku) == tag)
            precondition(pair.selected(for: peer) == (tag.matches(peer) ? tag : previous))
            if tag.matches(peer) {
              let anchored = PairedReading(a, among: [a, b], focus: tag)!
              precondition(anchored.selected(for: a) == tag && anchored.selected(for: b) == tag)
            }
          }
        }
        let prior = pair
        let first = pair.selected(for: a)
        pair.exchange()
        precondition(pair.left == b && pair.right == a && pair.selected(for: a) == first)
        pair.exchange()
        precondition(pair == prior)
      }
      var full = start
      full.replace(with: b)
      precondition(full.left == a && full.right == b && full.selected(for: a) == guide.tag)
      precondition(full.selected(for: b)!.matches(b))
      pairs += 1
    }
  }
  precondition(pairs == 272)
  print("Paired reading checked", pairs, "ordered pairs, 17 guides and 17 lessons in three languages")
}
checkPairedReadings(catalog.plants)

func checkFieldStudies(_ plants: [Plant]) {
  precondition(Set(FieldStudy.studies.keys) == Set(plants.map(\.sku)))
  var unique = Set<String>()
  var stops = Set<Int>()
  for plant in plants {
    let study = FieldStudy.studies[plant.sku]!
    let guide = BotanicalGuide.guides[plant.sku]!
    precondition(guide.species == (study.source == .maculata || study.source == .clarinervium))
    let source = URL(string: study.source.link)!
    precondition(source.scheme == "https" && source.host != nil)
    let i = study.photoIndex(in: plant)!
    precondition(plant.botanicalPhotos[i].path == "plants/\(plant.sku)-\(study.photo).jpg")
    let site = StitchTour.tours[plant.sku]![study.stop]
    stops.insert(study.stop.rawValue)
    for lang in ["zh", "en", "it"] {
      for copy in [study.habitat, study.design, study.craft] {
        let text = copy[lang]!
        precondition(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        precondition(unique.insert(text).inserted && text != site.note[lang])
      }
    }
    for width: CGFloat in [120, 157, 197] {
      let size = CGSize(width: width, height: width / 0.75)
      let frame = FieldStudy.window(site, in: size)
      precondition(CGRect(origin: .zero, size: size).contains(frame))
      precondition(frame.contains(StitchStudy.project(site.center, in: size)))
      let offset = site.offset(in: size)
      precondition(abs((frame.midX - width / 2) * StitchSite.zoom + offset.width) < 0.01)
      precondition(abs((frame.midY - size.height / 2) * StitchSite.zoom + offset.height) < 0.01)
      precondition(abs(frame.width * StitchSite.zoom - width) < 0.01)
    }
  }
  precondition(unique.count == 153 && stops.count == 3)
  print("Field studies checked 17 works, 153 translations, 17 photo links and 51 locator frames")
}
checkFieldStudies(catalog.plants)

func checkLeafNotes(_ plants: [Plant]) {
  precondition(Set(BotanicalGuide.guides.keys) == Set(plants.map(\.sku)))
  for plant in plants {
    let guide = BotanicalGuide.guides[plant.sku]!
    precondition(guide.notes.count == 3 && guide.notes[0].photo != guide.notes[1].photo)
    precondition(guide.species == ["ANA09", "BEA06"].contains(plant.sku))
    precondition(URL(string: guide.reference ?? plant.source)?.scheme == "https")
    precondition(guide.photoIndex(-1, for: plant) == nil && guide.photoIndex(3, for: plant) == nil)
    for (i, note) in guide.notes.enumerated() {
      let photo = plant.botanicalPhotos[guide.photoIndex(i, for: plant)!]
      precondition(photo.path == "plants/\(plant.sku)-\(note.photo).jpg")
      for language in ["zh", "en", "it"] {
        precondition(note.body[language]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
      }
    }
  }
  print("Leaf notes checked 17 works, 51 photos linked, 153 translations, 15 genus and 2 species references")
}

func checkExhibitionArchive(_ plants: [Plant]) {
  let suite = "tatata.test.shows." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  let legacy = try! PropertyListSerialization.data(fromPropertyList:
    ["shuffled": true, "alternate": false, "focus": true], format: .binary, options: 0)
  let original = try! PropertyListDecoder().decode(ExhibitionOptions.self, from: legacy)
  precondition(original.label == .original)
  for style in ExhibitionLabel.allCases {
    var selection = original
    selection.label = style
    selection.save(defaults)
    precondition(ExhibitionOptions.load(defaults).label == style)
    selection.label = .original
    precondition(selection == original)
  }
  for lang in ["zh", "en", "it"] {
    var unique = Set<String>()
    for style in ExhibitionLabel.allCases {
      precondition(style.name[lang]?.isEmpty == false && style.hint[lang]?.isEmpty == false)
    }
    for p in plants {
      let theme = StitchTheme.themes(for: p.sku).first!
      func line(_ style: ExhibitionLabel, _ leaves: Bool) -> String? {
        style.caption(for: p, theme: theme, leaves: leaves, language: lang)
      }
      precondition(line(.title, false) == nil && line(.title, true) == nil)
      precondition(line(.original, true) == theme.sample(p.sku)!.note[lang])
      precondition(ExhibitionLabel.original.caption(for: p, theme: nil, leaves: false, language: lang) == p.copy(lang).symbolism)
      for side in [true, false] {
        let mode: ExhibitionLabel = side ? .stitch : .form
        let text = line(.paired, side)!
        precondition(text == line(mode, side) && text == line(mode, !side))
        precondition(text.count <= (lang == "zh" ? 30 : 90) && !text.isEmpty && unique.insert(text).inserted, p.sku)
        if lang != "en" {
          precondition(text != mode.caption(for: p, theme: nil, leaves: side, language: "en"))
        }
      }
    }
    precondition(unique.count == 34)
  }
  print("Exhibition labels checked 34 notes in three languages, both faces and legacy defaults")
  let ids = [plants[2].id, plants[0].id]
  var options = ExhibitionOptions(shuffled: true, alternate: true)
  options.greeting = "Firenze · 刺绣"
  options.welcome = true
  options.messagingPair = true
  options.studioOpening = true
  func plan(_ works: [String], theme: StitchTheme? = nil) -> ExhibitionPlan {
    ExhibitionPlan(ids: works, theme: theme, options: options, delay: 30, dwell: 3.5, cover: "retired")
  }
  let show = plan(ids)
  precondition(show.openingSeconds == 30 && show.coverID(in: []).isEmpty)
  precondition(show.source(in: plants) == .custom(ids))
  precondition(show.order(in: Array(plants.reversed())) == [plants.count - 3, plants.count - 1])
  precondition(show.source(in: Array(plants.dropFirst())) == nil)
  precondition(plan(ids, theme: .veins).source(in: plants) == nil)
  let order = StitchTheme.veins.sequence(skus: plants.map(\.sku))
  options.lightOpening = true
  options.label = .paired
  let themed = plan(order.map { plants[$0].id }, theme: .veins)
  precondition(themed.openingSeconds == 38 && !show.options.lightOpening)
  precondition(themed.source(in: plants) == .themed(.veins))
  var archive = ExhibitionArchive(defaults)
  var stale = archive
  precondition(archive.save(show, named: " \n ") == nil)
  precondition(archive.save(plan(ids + ids), named: "double") == nil)
  let id = archive.save(show, named: "  Sala\n Uno ")!
  precondition(stale.save(themed, named: "stale") == nil)
  archive = ExhibitionArchive(defaults)
  precondition(archive.shows == [SavedExhibition(id: id, name: "Sala Uno", plan: show)])
  let next = archive.save(themed, named: "二")!
  precondition(archive.shows.map(\.id) == [next, id])
  precondition(archive.rename(id, to: "新展") && archive.replace(id, with: themed) && archive.remove(next))
  precondition(ExhibitionArchive(defaults).shows == [SavedExhibition(id: id, name: "新展", plan: themed)])
  let unreadable = Data([0, 1, 2])
  defaults.set(unreadable, forKey: ExhibitionArchive.key)
  archive = ExhibitionArchive(defaults)
  precondition(!archive.readable && archive.save(show, named: "bad") == nil)
  precondition(defaults.data(forKey: ExhibitionArchive.key) == unreadable)
  print("Exhibition archive checked snapshots, timing, cover fallback, theme, rename, replace, delete and conflicts")
}
checkLeafNotes(catalog.plants)
checkExhibitionArchive(catalog.plants)

func checkOfficialSeries() {
  let suite = "tatata.test.series." + UUID().uuidString
  let prefs = UserDefaults(suiteName: suite)!
  defer { prefs.removePersistentDomain(forName: suite) }
  let all = OfficialRun.all
  precondition(all.duration == 409 && all.durationText == "6:49")
  precondition(OfficialRun.draft(prefs) == all && OfficialRun.idle(prefs) == nil)
  for show in OfficialShow.allCases {
    OfficialShow.save(show, to: prefs)
    let single = OfficialRun.single(show)
    for (slot, scene) in show.scenes.enumerated() {
      let page = ShowPage(show: show, slot: slot)
      var guide = ShowGuide(from: page, in: nil)!
      precondition(guide.pages.map(\.scene) == show.works)
      switch scene {
      case .chapter: precondition(guide.page.slot == slot + 1)
      case .farewell: precondition(guide.page.slot == slot - 1)
      case .piece, .studio: precondition(guide.page == page)
      }
      let initial = guide.page
      guide.move(1)
      guide.move(-1)
      precondition(guide.page == initial)
    }
    precondition(OfficialRun.idle(prefs) == single && single.next(after: show) == show)
    precondition(!single.isSeries && single.title == show.title)
  }
  prefs.set(["missing","light","light","nature","unknown"], forKey: OfficialShow.key)
  precondition(OfficialRun.idle(prefs)?.shows == [.light, .nature])
  prefs.set(["missing","studio","studio"], forKey: OfficialShow.key)
  precondition(OfficialRun.idle(prefs) == nil)
  var seen = Set<OfficialRun>()
  var queue = [all]
  var steps = 0
  while let order = queue.popLast() {
    guard seen.insert(order).inserted else { continue }
    let shows = order.shows
    precondition((2...5).contains(shows.count) && Set(shows).count == shows.count)
    precondition(order.rows.count == 5 && Set(order.rows) == Set(OfficialShow.allCases))
    var current = order.first
    for show in shows {
      precondition(show == current)
      current = order.next(after: show)
    }
    precondition(current == order.first)
    let pages = shows.flatMap { show in show.scenes.indices.map { ShowPage(show: show, slot: $0) } }
    var guide = ShowGuide(from: pages[0], in: order)!
    precondition(guide.pages.map(\.scene) == shows.flatMap(\.works))
    for destination in guide.pages {
      precondition(guide.page == destination)
      guide.move(1)
    }
    guide.move(-1)
    precondition(guide.page == guide.pages.last)
    guide.move(1)
    precondition(guide.page == guide.pages.first)
    for (i, page) in pages.enumerated() {
      let next = page.advanced(by: 1, in: order)
      precondition(next == pages[(i + 1) % pages.count])
      precondition(next.advanced(by: -1, in: order) == page)
      steps += 1
    }
    precondition(order.duration == shows.flatMap(\.scenes).reduce(0) { $0 + Int($1.seconds) })
    for lang in ["zh","en","it"] { precondition(order.title[lang]?.contains(order.durationText) == true) }
    OfficialRun.setIdle(order, prefs)
    order.saveDraft(prefs)
    precondition(OfficialRun.draft(prefs) == order && OfficialRun.idle(prefs) == order)
    all.saveDraft(prefs)
    precondition(OfficialRun.draft(prefs) == all && OfficialRun.idle(prefs) == order)
    for show in order.rows {
      var removed = order
      removed.toggle(show)
      if !shows.contains(show) { precondition(removed.shows == shows + [show]) }
      else if shows.count == 2 { precondition(removed == order) }
      else { precondition(removed.shows == shows.filter { $0 != show }) }
      queue.append(removed)
      for delta in [-1, 1] {
        var moved = order
        moved.move(show, by: delta)
        if let i = shows.firstIndex(of: show), shows.indices.contains(i + delta) {
          precondition(moved.shows[i + delta] == show)
          var reversed = moved
          reversed.move(show, by: -delta)
          precondition(reversed == order)
        } else { precondition(moved == order) }
        queue.append(moved)
      }
    }
  }
  precondition(seen.count == 320)
  OfficialRun.setIdle(nil, prefs)
  precondition(OfficialRun.idle(prefs) == nil && OfficialRun.draft(prefs) == all)
  print("Official series checked 320 orders, loop, duration, persistence and legacy idle")
  print("Official browsing checked both directions across", steps, "positions")
  var guide = ShowGuide(from: ShowPage(show: .nature, slot: 1), in: .all)!
  precondition(guide.pages.count == 47 && Set(guide.pages).count == 47)
  let codes = Set(guide.pages.compactMap { $0.scene.sku })
  precondition(codes.count == 17)
  for language in ["zh", "en", "it"] {
    let stories = StudioMoment.allCases.map { $0.behindTheScenes[language] ?? "" }
    precondition(Set(stories).count == 5 && !stories.contains(""))
    for stop in StitchStop.allCases {
      guide.choice = stop
      for _ in guide.pages {
        precondition(guide.stop == stop)
        if let sku = guide.page.scene.sku {
          precondition(StitchTour.tours[sku]?[stop].note[language]?.isEmpty == false)
        }
        guide.move(1)
      }
    }
  }
  let midnight = Date(timeIntervalSince1970: 1709164800) // 2024-02-29 UTC
  var files = Set<String>(), unique = Set<String>(), places = Set<ShowPage>()
  for _ in guide.pages {
    for stop in StitchStop.allCases {
      guide.choice = stop
      var ticket = ShowTicket(guide, plants: catalog.plants, now: midnight,
                              zone: TimeZone(secondsFromGMT: 0)!)!
      precondition(ticket.page == guide.page && ticket.day == "2024.02.29")
      precondition(ShowTicket(guide, plants: catalog.plants, now: midnight,
                              zone: TimeZone(secondsFromGMT: -3600)!)!.day == "2024.02.28")
      if let sku = guide.page.scene.sku {
        precondition(ticket.code == sku && ticket.stop == stop && ticket.detail != nil)
        precondition(ticket.path == catalog.plants.first(where: { $0.sku == sku })?.foliage)
        precondition(ShowTicket(guide, plants: []) == nil)
        let rect = ticket.detail!
        precondition(CGRect(x: -0.001, y: -0.001, width: 3.002, height: 4.002).contains(rect))
        unique.insert(sku + String(stop.rawValue))
      } else {
        precondition(ticket.stop == nil && ticket.detail == nil)
        if stop != .direction { continue }
        unique.insert(ticket.path)
      }
      places.insert(ticket.page)
      for language in ["zh", "en", "it"] {
        for green in [false, true] {
          ticket.green = green
          for dated in [false, true] {
            ticket.dated = dated
            let name = ticket.name(language)
            precondition(name.contains(ticket.day) == dated && files.insert(name).inserted)
          }
        }
      }
    }
    guide.move(1)
  }
  precondition(places.count == 47 && unique.count == 56)
  print("Show tickets checked", places.count, "scenes,", unique.count, "motifs,", files.count, "filenames")

  print("Show guide checked 47 entries, 51 stitch details, 5 studio notes, 3 languages and 320 orders")
}
checkOfficialSeries()

func checkTicketBook() {
  let suite = "Tatata.TicketBook.Check." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  let midnight = Date(timeIntervalSince1970: 1709164800)
  let utc = TimeZone(secondsFromGMT: 0)!
  var guide = ShowGuide(from: ShowPage(show: .first, slot: 1), in: .all)!
  var book = TicketBook(defaults)
  var second = TicketBook(defaults)
  var expected: [CollectedTicket] = []
  for _ in guide.pages {
    guide.choice = .border
    let original = ShowTicket(guide, plants: catalog.plants, now: midnight, zone: utc)!
    let saved = CollectedTicket(original, language: "it")
    precondition(saved.date == "2024.02.29")
    precondition(saved.restore(catalog.plants.reversed()) == original)
    precondition(saved.restore([]) != nil || !saved.isStudio)
    precondition(book.set(saved, collected: true))
    expected.insert(saved, at: 0)
    guide.move(1)
  }
  precondition(book.tickets == expected && Set(expected).count == 47)
  precondition(book.filtered(1).count + book.filtered(2).count == 47)
  precondition(book.filtered(2).allSatisfy(\.isStudio))
  precondition(book.filtered(1).allSatisfy { !$0.isStudio })
  let dated = book.filtered(1)[0]
  var copy = dated.restore(catalog.plants)!
  copy.dated = false
  copy.green = false
  copy.stop = .colour
  let edited = CollectedTicket(copy, language: "en")
  precondition(edited.date == nil && edited != dated)
  precondition(second.set(edited, collected: true) && second.set(edited, collected: true))
  precondition(second.tickets.count == 48)
  let reopened = TicketBook(defaults)
  precondition(reopened.tickets == [edited] + expected && reopened.tickets.first?.language == "en")
  let today = edited.restore(catalog.plants, now: Date(timeIntervalSince1970: 0), zone: utc)!
  precondition(today.day == "1970.01.01" && !today.dated && !today.green && today.stop == .colour)
  precondition(CollectedTicket(today, language: "en") == edited)
  precondition(book.set(dated, collected: false) && book.tickets.count == 47 && book.tickets[0] == edited)
  precondition(TicketBook(defaults).tickets == book.tickets)
  defaults.removeObject(forKey: TicketBook.key)
  precondition(book.set(edited, collected: true))
  let bytes = defaults.data(forKey: TicketBook.key)!
  let listing = try! PropertyListSerialization.propertyList(from: bytes, format: nil) as! [[String:Any]]
  precondition(listing.count == 1 && listing[0]["date"] == nil && listing[0].count == 5)
  let bad = Data([7, 17, 91])
  defaults.set(bad, forKey: TicketBook.key)
  precondition(!book.set(edited, collected: false) && !book.readable && defaults.data(forKey: TicketBook.key) == bad)
  print("Ticket book checked 47 scene restores, duplicates, undated copy, filters, stale writes and corrupt data")
}
checkTicketBook()

func checkTicketProjection() {
  let suite = "Tatata.Projection.Check." + UUID().uuidString
  let db = UserDefaults(suiteName: suite)!
  defer { db.removePersistentDomain(forName: suite) }
  let plants = catalog.plants
  var book = TicketBook(db)
  var order = TicketOrder()
  precondition(order.programme(in: book, filter: 0, plants: plants) == nil)
  var guide = ShowGuide(from: ShowPage(show: .nature, slot: 1), in: .all)!
  var count = 0
  for _ in guide.pages {
    for stop in StitchStop.allCases {
      guide.choice = stop
      var ticket = ShowTicket(guide, plants: plants)!
      ticket.dated = stop == .direction
      ticket.green = stop != .colour
      let record = CollectedTicket(ticket, language: ["zh","it","en"][stop.rawValue])
      precondition(book.set(record, collected: true))
      order.toggle(record)
      count += 1
      if record.isStudio { break }
    }
    guide.move(1)
  }
  precondition(count == book.tickets.count && order.chosen == book.tickets.reversed())
  let before = db.data(forKey: TicketBook.key)
  for filter in 0...2 {
    let list = book.filtered(filter)
    let automatic = TicketOrder().programme(in: book, filter: filter, plants: plants)!
    precondition(automatic.entries.map(\.print) == list)
    let manual = order.programme(in: book, filter: filter, plants: plants)!
    precondition(manual.entries.map(\.print) == order.chosen)
  }
  var show = order.programme(in: book, filter: 0, plants: plants.reversed())!
  let original = show.current.print
  for record in order.chosen {
    precondition(show.current.print == record && !show.detail)
    let ticket = show.current.ticket
    precondition(ticket == record.restore(plants))
    precondition(show.seconds == ticket.page.scene.seconds)
    show.advance()
    precondition(show.current.print == record && show.detail && show.seconds == 8)
    if let stop = ticket.stop {
      let site = StitchTour.tours[ticket.code]![stop]
      for diameter in [96.0, 164.5, 314.0, 472.0] {
        let size = CGSize(width: diameter, height: diameter / 0.75)
        let shift = site.offset(in: size)
        let crop = ticket.detail!
        let scale = StitchSite.zoom * diameter / 3
        precondition(abs((1.5 - crop.midX) * scale - shift.width) < 0.0001)
        precondition(abs((2 - crop.midY) * scale - shift.height) < 0.0001)
        precondition(abs(crop.width * scale - diameter) < 0.0001)
      }
    } else { precondition(record.isStudio && ticket.detail == nil) }
    show.advance()
  }
  precondition(show.index == 0 && !show.detail && show.current.print == original)
  show.move(-1)
  precondition(show.index == count - 1)
  show.showDetail(true)
  show.move(1)
  precondition(show.index == 0 && !show.detail)
  let duplicate = order.chosen[2]
  order.toggle(duplicate)
  order.toggle(duplicate)
  precondition(order.chosen.last == duplicate && order.chosen.count == count)
  precondition(db.data(forKey: TicketBook.key) == before)
  var single = TicketOrder()
  single.toggle(original)
  var loop = single.programme(in: book, filter: 2, plants: plants)!
  loop.advance()
  loop.advance()
  precondition(loop.current.print == original && !loop.detail)
  precondition(single.programme(in: book, filter: 2, plants: []) == nil)
  precondition(book.set(original, collected: false))
  precondition(single.programme(in: book, filter: 0, plants: plants) == nil)
  order.retain(book.tickets)
  precondition(!order.chosen.contains(original) && order.chosen.count == count - 1)
  precondition(show.current.print == original)
  print("Ticket projection checked", count, "editions, all 47 scenes, 4 seal sizes, filters, order, wrap, copy and removal")
}
checkTicketProjection()

func checkOfficialShows(_ plants: [Plant]) {
  let suite = "tatata.test.official." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  let original = ExhibitionOptions(shuffled: true, alternate: true, focus: false)
  original.save(defaults)
  defaults.set("absent", forKey: OfficialShow.key)
  precondition(OfficialShow.saved(defaults) == nil)
  let ids = Set(plants.map(\.sku))
  let size = CGSize(width: 345, height: 460)
  var total = 0
  for (n, show) in OfficialShow.allCases.enumerated() {
    OfficialShow.save(show, to: defaults)
    precondition(OfficialShow.saved(defaults) == show && ExhibitionOptions.load(defaults) == original)
    let works = show.works
    let time = works.reduce(0) { $0 + Int($1.seconds) }
    precondition(time == [55,70,47,102,65][n] && show.seconds == time + 14)
    precondition(show.scenes.count == works.count + 4)
    precondition(show.starts.count == 4 && show.starts.first == 0 && show.starts.last == show.scenes.count - 1)
    precondition(show.scenes.last == .farewell && show.scenes.filter { scene in
      switch scene { case .chapter, .farewell: false; default: true }
    } == works)
    for (i, start) in show.starts.enumerated() {
      let limit = i == 3 ? show.scenes.count : show.starts[i + 1]
      precondition((start..<limit).allSatisfy { show.section(at: $0) == i })
      let motifs = show.motifs(at: start)!
      precondition(ids.contains(motifs.incoming) && StitchStudy.studies[motifs.incoming] != nil)
      if i < 3 {
        precondition(start + 1 < limit && show.scenes[start] == .chapter(i))
        precondition(motifs.incoming == show.scenes[start..<limit].compactMap(\.sku).first)
        precondition(motifs.outgoing == show.scenes.prefix(start).compactMap(\.sku).last)
        precondition(motifs.outgoing != motifs.incoming)
      } else {
        precondition(motifs.incoming == works.compactMap(\.sku).last && motifs.outgoing == nil)
      }
    }
    precondition(show.motifs(at: -1) == nil && show.motifs(at: show.scenes.count) == nil)
    for lang in ["zh","en","it"] {
      precondition(show.title[lang]?.isEmpty == false && show.tab[lang]?.isEmpty == false)
      let titles = show.chapters.map(\.name) + [show.farewell] + OfficialShow.sections
      precondition(titles.count == 8 && titles.allSatisfy { $0[lang]?.isEmpty == false })
    }
    for (slot, scene) in show.scenes.enumerated() {
      let page = ShowPage(show: show, slot: slot)
      precondition(page.advanced(by: -1).advanced(by: 1) == page)
      precondition(page.advanced(by: -1, in: .single(show)) == page.advanced(by: -1))
      var held = OfficialClock()
      for fraction in [-1, 0, 0.31, 0.5, 0.97, 1, 2] {
        held.seek(to: fraction, in: scene)
        let position = max(0, min(1, fraction)) * scene.seconds
        precondition(held.started == nil && held.elapsed(at: 300) == position)
        held.seek(to: .nan, in: scene)
        held.resume(at: 301)
        precondition(held.elapsed(at: 303) == position + 2)
      }
      if show.starts.contains(slot) { precondition(scene.sku == nil) }
      else { total += 1; precondition(show.motifs(at: slot) == nil) }
      if let sku = scene.sku { precondition(ids.contains(sku)) }
      for i in 0...100 {
        let v = scene.camera(at: Double(i) / 100, size: size, reduce: false)
        precondition(v.scale >= 1 && v.scale <= StitchStudy.zoom)
        precondition(abs(v.shift.width) <= (v.scale - 1) * size.width / 2 + 0.001)
        precondition(abs(v.shift.height) <= (v.scale - 1) * size.height / 2 + 0.001)
      }
      precondition(scene.camera(at: 0, size: size, reduce: true) == scene.camera(at: 1, size: size, reduce: true))
    }
  }
  OfficialShow.save(nil, to: defaults)
  precondition(OfficialShow.saved(defaults) == nil && ExhibitionOptions.load(defaults) == original)
  precondition(total == 47 && Set(OfficialShow.meanings.scenes.compactMap(\.sku)) == ids)
  precondition(OfficialShow.studio.scenes.compactMap { if case .studio(let p) = $0 { return p }; return nil } == StudioMoment.allCases)
  for reduce in [true,false] {
    var last = 0.0
    for i in 0...100 {
      let x = OfficialScene.reveal(Double(i) / 100, reduce: reduce)
      precondition(x >= last && (0...1).contains(x))
      last = x
    }
    precondition(last == 1)
  }
  var clock = OfficialClock()
  clock.resume(at: 50)
  clock.resume(at: 51)
  clock.pause(at: 52)
  precondition(clock.elapsed(at: 100) == 2)
  clock.resume(at: 100)
  precondition(clock.elapsed(at: 103) == 5)
  print("Official chapters checked 15 titles, 10 joins, 5 finales and 67 steps")
  print("Official shows checked 5 programmes, 47 scenes, 17 works, 3 languages, camera bounds and pause")
}
checkOfficialShows(catalog.plants)

do {
  let skuSet = Set(catalog.plants.map(\.sku))
  let themes = StitchTheme.allCases
  precondition(themes.count == 5 && Set(themes.flatMap { $0.samples.map(\.id) }) == skuSet)
  var pairs = 0
  for theme in themes {
    let ids = Set(theme.samples.map(\.id))
    precondition(ids.count == theme.samples.count && ids.count > 1)
    for lang in ["zh","en","it"] {
      let matches = BrowseFilter(query: theme.label[lang]!).indices(in: catalog, saved: [])
      precondition(ids.isSubset(of: Set(matches.map { catalog.plants[$0].sku })))
      precondition(Set(theme.samples.map { $0.note[lang]! }).count == ids.count)
    }
    for sku in ids {
      precondition(StitchTheme.themes(for: sku).contains(theme))
      let study = StitchStudy.studies[sku]!
      let center = theme == .edges ? study.edge : study.motif
      let size = CGSize(width: 240, height: 320)
      let delta = StitchStudy.offset(center: center, in: size)
      precondition(abs(delta.width) <= size.width * (StitchStudy.zoom - 1) / 2)
      precondition(abs(delta.height) <= size.height * (StitchStudy.zoom - 1) / 2)
      var choice = StitchPair(theme, anchor: sku)
      let initial = choice
      choice.select(sku)
      choice.select("unknown")
      precondition(choice == initial && initial.left == sku && initial.right != sku)
      var visited = Set<String>()
      for _ in 1..<ids.count {
        choice.step(1)
        precondition(visited.insert(choice.right).inserted && choice.left == sku)
        choice.step(-1)
        choice.step(1)
      }
      precondition(visited == ids.subtracting([sku]) && choice == initial)
      for other in ids where other != sku {
        choice.select(other)
        precondition(choice.left == sku && choice.right == other)
        choice.exchange()
        precondition(choice.right == sku && choice.left == other)
        choice.exchange()
        pairs += 1
      }
    }
  }
  print("Stitch atlas:",skuSet.count,"works,",themes.count,"themes,",themes.flatMap(\.samples).count,"notes,",pairs,"ordered pairs, ZH/EN/IT search passed")
}

do {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent("TatataBookTests-" + UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let disk = FolioArchive(directory: directory)
  let plants = catalog.plants
  var first = PlantArrangement(plants[0])
  first.choose("ANA17", photo: 2, at: 1)
  first.rotate(1, byDegreesFromDefault: -11)
  first.moveLayer(0, forward: true)
  let second = PlantArrangement(plants[7])
  let dropped = PlantArrangement(plants[4])
  var pages = ArrangementFolio()
  pages.add([first,second,dropped])
  pages.feature(second)
  pages.write(ArrangementEdition(colour: 0x75283b, title: "Luce"), for: nil)
  pages.write(ArrangementEdition(note: "留给明天", signature: "小舟"), for: first)
  pages.write(ArrangementEdition(note: "removed"), for: dropped)
  pages.setLegend(false, for: first)
  pages.setLegend(false, for: dropped)
  pages.toggle(dropped)
  let volume = FolioVolume(name: "   Libro   uno ", book: pages, names: [first.id:"窗前", dropped.id:"removed"], page: 1)
  let original = try disk.save(volume, plants: plants)
  let restored = try disk.read(plants: plants)
  precondition(restored == [original] && restored[0].name == "Libro uno")
  precondition(original.names == [first.id:"窗前", second.id:""])
  precondition(original.book.withoutLegend == [first.id] && original.book.captions[dropped.id] == nil)
  precondition(original.book.cover == second && original.book.items == [first,second])
  precondition(original.book.captions[first.id]?.signature == "小舟" && original.page == 1)
  pages.move(first, by: 1)
  pages.feature(first)
  let copy = try disk.save(FolioVolume(name:"Copy", book: pages, names: original.names, page: 2), plants: plants)
  precondition(copy.id != original.id && copy.book.cover == first && copy.book.items == [second,first])
  var rename = original
  rename.name = "Vento"
  let changed = try disk.save(rename, replacing: original, plants: plants)
  precondition(changed.id == original.id && changed.book.jacket.title == "Luce")
  do { try disk.save(original, replacing: original, plants: plants); preconditionFailure("stale writer") } catch {}
  do { try disk.remove(original); preconditionFailure("stale delete") } catch {}
  try Data([0xff]).write(to: directory.appendingPathComponent("broken.json"))
  let damaged = try JSONEncoder().encode(changed)
  try damaged.write(to: directory.appendingPathComponent(UUID().uuidString+".json"))
  let all = try disk.read(plants: plants)
  precondition(all.count == 2 && all.contains(copy) && all.contains(changed))
  try disk.remove(changed)
  do { try disk.save(changed, replacing: changed, plants: plants); preconditionFailure("stale file") } catch {}
  let remaining = try disk.read(plants: plants)
  precondition(remaining == [copy])
  try disk.remove(copy)
  print("Folio archive: names, poses, cover, page, legend, copy, conflicts, corruption and deletion passed")
}

do {
  let a = PlantArrangement(catalog.plants[0])
  var b = a
  b.rotate(0, byDegreesFromDefault: -8)
  let c = PlantArrangement(catalog.plants[7])
  var book = ArrangementFolio()
  book.add([a,a,b])
  book.add([c,b])
  precondition(book.items == [a,b,c] && book.cover == a)
  book.feature(b)
  book.write(ArrangementEdition(format: .story, title: "Luce"), for: nil)
  book.write(ArrangementEdition(title: "Sun"), for: b)
  book.move(b, by: -1)
  book.move(b, by: -1)
  book.move(c, by: 1)
  precondition(book.items == [b,a,c] && book.cover == b)
  precondition(book.jacket.format == .portrait && book.jacket.title == "Luce")
  let palette = book.threads(catalog.plants)
  precondition(Set(palette.map(\.rgb)).count == palette.count && !palette.isEmpty)
  book.toggle(b)
  book.feature(b)
  precondition(book.cover == a && book.captions[a.id] == nil)
  book.toggle(b)
  book.write(ArrangementEdition(title: String(repeating: "x", count: 25)), for: b)
  precondition(book.captions[b.id]?.title == "Sun")
  for item in [a,c,b] { book.toggle(item) }
  precondition(book.items.isEmpty && book.cover == nil && book.coverID == nil)
  print("Folio selection, poses, page order, cover, captions and thread colours passed")
}

do {
  let base = PlantArrangement(catalog.plants[0])
  var other = base
  other.rotate(0, byDegreesFromDefault: -8)
  let original = base.id
  let threads = ArrangementEdition.threads(base, plants: catalog.plants)
  precondition(threads.count == catalog.plants[0].palette.count)
  var shelf = ArrangementEditions(Data())
  let sample = ArrangementEdition(format: .story, colour: threads[0].rgb,
                                 title: "  窗边  的光  ", note: "  一\n朵  ☀️", signature: "  茶  ").cleaned(threads: threads)
  precondition(sample.caption("旧名", language: "zh") == "窗边 的光\n一 朵 ☀️\n— 茶")
  precondition(ArrangementEdition().caption("原名", language: "en") == "原名")
  precondition(ArrangementEdition().caption("", language: "it") == "La mia composizione")
  precondition(sample.cleaned(threads: []).colour == nil)
  shelf.set(sample, for: base.id)
  var copy = sample
  copy.note = String(repeating: "🌿", count: 60)
  copy.format = .square
  shelf.set(copy, for: other.id)
  var invalid = sample
  invalid.note = copy.note + "!"
  precondition(!invalid.valid && copy.valid)
  shelf.set(invalid, for: other.id)
  var restored = ArrangementEditions(shelf.encoded()!)
  precondition(restored.entries == [base.id:sample, other.id:copy])
  restored.retain([other.id])
  precondition(restored.entries == [other.id:copy])
  restored.set(nil, for:other.id)
  precondition(restored.entries.isEmpty && base.id == original)
  precondition(ArrangementEditions(Data([0xff])).entries.isEmpty)
  let sizes = ArrangementEdition.Format.allCases.map { [Int($0.size.width*4), Int($0.size.height*4)] }
  precondition(sizes == [[2160,2700],[2160,2160],[2160,3840]])
  for leaf in LeafBook(catalog.plants).entries {
    for count in 2...3 {
      var design = base
      design.resize(count)
      design.choose(leaf.plant.sku, photo: leaf.photo, at: 1)
      let palette = ArrangementEdition.threads(design, plants: catalog.plants)
      let colours = Set(palette.map(\.rgb))
      precondition(palette.count == colours.count)
      precondition(colours == Set((leaf.plant.palette + threads).map(\.rgb)))
    }
  }
  print("Prints: captions, optional local storage, variants, deletion, all formats and 86 thread palettes passed")
}

do {
  let path = FileManager.default.temporaryDirectory.appendingPathComponent("DraftTest-" + UUID().uuidString)
  let folder = DraftArchive(directory: path)
  defer { try? FileManager.default.removeItem(at: path) }
  let empty = try folder.read(plants: catalog.plants)
  precondition(empty.isEmpty)
  let base = PlantArrangement(catalog.plants[0])
  var a = base
  a.choose("ANA17", photo: 2, at: 2)
  a.rotate(2, byDegreesFromDefault: -13)
  a.moveLayer(2, forward: false)
  var history = ArrangementHistory(base)
  history.record(a)
  history.togglePin(2)
  history.resize(2)
  history.exchange(0,1)
  history.undo()
  let draft = ArrangementDraft(history: history, slot: 1)
  try folder.write(draft)
  var other = draft.copy(named: "  刺绣   花园 ")
  precondition(other.id != draft.id && other.name == "刺绣 花园")
  other.history.redo()
  try folder.write(other)
  var loaded = try folder.read(plants: catalog.plants)
  precondition(loaded.count == 2 && loaded.contains(draft) && loaded.contains(other))
  var recovered = loaded.first { $0.id == draft.id }!.history
  precondition(recovered.redoCount == 1 && recovered.undoCount == 3)
  recovered.redo()
  precondition(recovered.current == other.history.current && recovered.tokens == [1,0,2])
  recovered.undo()
  recovered.resize(3)
  precondition(recovered.current == a && recovered.pins == [2] && !recovered.canRedo)
  for _ in 0..<72 { recovered.togglePin(0) }
  precondition(recovered.undoCount == 50)
  other.history = recovered
  try folder.write(other)
  try folder.write(ArrangementDraft(history: history, slot: 2))
  try Data([0,2,1]).write(to: path.appendingPathComponent("corrupt.json"))
  let bad = draft.copy(named: "Invalid")
  let json = String(decoding: try JSONEncoder().encode(bad), as: UTF8.self)
  let invalid = json.replacingOccurrences(of: "\"middleLayer\":2", with: "\"middleLayer\":9")
  precondition(invalid != json)
  try Data(invalid.utf8).write(to: path.appendingPathComponent(bad.id.uuidString + ".json"))
  loaded = try folder.read(plants: catalog.plants)
  precondition(loaded.count == 2 && loaded.contains(draft) && loaded.contains(other))
  try folder.remove(draft.id)
  let remaining = try folder.read(plants: catalog.plants)
  precondition(remaining == [other])
  print("Drafts: independent files, copies, selected slot, pins, hidden centre, poses, 50 undo steps, redo and isolation passed")
}

do {
  let base = PlantArrangement(catalog.plants[0])
  var a = base
  a.choose("ANA17", photo: 2, at: 0)
  a.choose("BEB08", photo: 2, at: 1)
  var b = a
  b.rotate(0, byDegreesFromDefault: -12)
  b.moveLayer(0, forward: true)
  let list = [base, b, a]
  var groups = ArrangementSets()
  var window = ArrangementSets.Group(name: "  Blue   hour ", members: [a.id, b.id])
  let light = ArrangementSets.Group(name: "清晨", members: [b.id])
  precondition(groups.save(window) && groups.groups[0].name == "Blue hour")
  precondition(!groups.save(.init(name: "blue HOUR")) && !groups.save(.init(name: "  ")))
  precondition(!groups.save(.init(name: String(repeating: "叶", count: 25))))
  precondition(groups.save(light))
  precondition(groups.containing(b) == [window.id, light.id])
  precondition(groups.designs(list, in: .unfiled) == [base])
  window.name = "Luce"
  precondition(groups.save(window))
  let stored = ArrangementSets(groups.encoded()!)
  precondition(stored == groups && stored.groups.last?.name == "Luce")
  let members = stored.designs(list, in: .group(window.id))
  precondition(members == [b, a])
  let codes = ArrangementSets.codes(members)
  precondition(codes == ["ANA17/02","BEB08/02","CAB01/02"])
  let book = LeafBook(catalog.plants)
  let pool = book.filtered(favourites: codes, colour: nil)
  let ideas = LeafBook.ideas(for: base, keeping: 0, pins: [2], from: pool)
  precondition(!ideas.isEmpty && ideas.allSatisfy {
    $0.photoCode(0) == base.photoCode(0) && $0.photoCode(2) == base.photoCode(2) && codes.contains($0.photoCode(1))
  })
  groups.file(a, in: [light.id])
  precondition(groups.containing(a) == [light.id] && groups.containing(b).count == 2)
  groups.retain([base.id, a.id])
  precondition(groups.groups.count == 2 && groups.containing(b).isEmpty)
  groups.remove(light.id)
  precondition(groups.designs([base, a], in: .unfiled) == [base, a])
  precondition(stored.designs(list, in: .group(window.id)) == members)
  precondition(ArrangementSets(Data([255])).groups.isEmpty)
  precondition(ArrangementSets(try! JSONEncoder().encode([light, light])).groups.count == 1)
  print("Collections: overlapping sets, variants, renaming, persistence, unfiled, removal, leaf pool and pins passed")
}

do {
  let art = CGSize(width: 660, height: 880)
  let original = PlantArrangement(catalog.plants[0])
  var variants = [original]
  var boundsChecked = 0
  for leaf in LeafBook(catalog.plants).entries {
    for count in 2...3 {
      for slot in 0..<count {
        var item = original
        item.resize(count)
        item.choose(leaf.plant.sku, photo: leaf.photo, at: slot)
        let baseline = item
        let limit = item.angleLimit(slot)
        let pin = item.magnet(slot, in: art)
        let natural = item.placement(slot, in: art)
        for degrees in (-limit-1)...(limit+1) {
          item.rotate(slot, byDegreesFromDefault: degrees)
          let placed = item.placement(slot, in: art)
          let offset = min(limit, max(-limit, degrees))
          precondition(placed.degrees == natural.degrees + Double(offset))
          precondition(placed.frame == natural.frame && placed.offset == natural.offset)
          let radians = placed.degrees * .pi / 180
          let rect = CGRect(origin: .zero, size: placed.frame).applying(CGAffineTransform(rotationAngle: radians))
          let x = pin.x + placed.offset.width, y = pin.y + placed.offset.height
          precondition(rect.width / 2 <= min(x, art.width - x) && rect.height / 2 <= min(y, art.height - y))
          boundsChecked += 1
        }
        let other = (slot+1) % count
        item.swapPhotos(slot, other)
        precondition(item.angle(other) == limit && item.angle(slot) == 0)
        item.swapPhotos(other, slot)
        item.moveLayer(slot, forward: item.backToFront.last != slot)
        precondition(item.backToFront != baseline.backToFront)
        precondition(item.leaves.indices.sorted {
          item.placement($0, in: art).layer < item.placement($1, in: art).layer
        } == item.backToFront)
        var history = ArrangementHistory(baseline)
        history.record(item)
        history.undo()
        precondition(history.current == baseline)
        history.redo()
        if count == 3 { history.resize(2); history.resize(3) }
        precondition(history.current == item)
        precondition(item.id != baseline.id)
        variants.append(item)
        item.resetPose()
        precondition(item == baseline && item.id == baseline.id)
      }
    }
  }
  let saved = try JSONEncoder().encode(variants)
  precondition(PlantArrangement.saved(saved, plants: catalog.plants) == variants)
  let corrupt = Data(#"[{"leaves":["CAB01","CAB01"],"black":false,"backdrop":0,"angles":[99,0]},{"leaves":["CAB01","CAB01"],"black":false,"backdrop":0,"layers":[1,1]},{"leaves":["CAB01","CAB01"],"black":false,"backdrop":0}]"#.utf8)
  let recovered = PlantArrangement.saved(corrupt, plants: catalog.plants)
  precondition(recovered.map(\.id) == ["CAB01-CAB01-W0"])
  var draft = original
  draft.rotate(0, byDegreesFromDefault: 13)
  draft.rotate(1, byDegreesFromDefault: 5)
  draft.rotate(2, byDegreesFromDefault: -8)
  draft.moveLayer(2, forward: false)
  draft.suggest(keeping: 0, from: catalog.plants, pinned: [2])
  precondition(draft.angle(0) == 13 && draft.angle(1) == 0 && draft.angle(2) == -8)
  let ideas = LeafBook.ideas(for: draft, keeping: 0, pins: [2], from: LeafBook(catalog.plants).entries)
  precondition(!ideas.isEmpty && ideas.allSatisfy { $0.angle(0) == 13 && $0.angle(2) == -8 })
  for language in ["zh", "en", "it"] {
    let list = draft.checklist(plants: catalog.plants, language: language)
    precondition(list.contains("+13°") && list.contains("-8°") && list.contains("→"))
  }
  print("Leaf pose:", boundsChecked, "crop checks, 215 arrangements, layers, swaps, pins, undo, legacy saves and lists passed")
}

do {
  let book = LeafBook(catalog.plants)
  let ids = Set(book.entries.map(\.id))
  precondition(book.entries.count == 43 && ids.count == 43)
  var favourites = Data()
  for id in ["ANA17/02", "CAB01/03", "CAB01/02"] {
    favourites = LeafBook.toggling(id, in: favourites)
  }
  let fav = LeafBook.favourites(favourites)
  precondition(fav == ["ANA17/02","CAB01/03","CAB01/02"])
  precondition(LeafBook.favourites(LeafBook.toggling("CAB01/02", in: favourites)) == ["ANA17/02","CAB01/03"])
  precondition(LeafBook.favourites(Data([255])).isEmpty)
  let filtered = book.filtered(favourites: fav, colour: nil)
  precondition(Set(filtered.map(\.texture)) == ["mix/ANA17-2","mix/CAB01-3","mix/CAB01-2"])
  precondition(book.filtered(favourites: [], colour: nil).isEmpty)
  for colour in Set(catalog.plants.flatMap { $0.palette.map(\.rgb) }) {
    let expected = book.entries.filter { leaf in leaf.plant.palette.contains { $0.rgb == colour } }
    precondition(book.filtered(favourites: nil, colour: colour).map(\.id) == expected.map(\.id))
    precondition(Set(book.filtered(favourites: fav, colour: colour).map(\.id)) == fav.intersection(expected.map(\.id)))
  }
  for plant in catalog.plants {
    var original = PlantArrangement(plant)
    for count in [2,3] {
      original.resize(count)
      original.backdrop = 1
      for slot in original.leaves.indices {
        for mask in 0..<(1 << count) {
          let pins = Set(original.leaves.indices.filter { mask & (1 << $0) != 0 })
          let held = pins.union([slot])
          let free = original.leaves.indices.filter { !held.contains($0) }
          let options = LeafBook.ideas(for: original, keeping: slot, pins: pins, from: filtered)
          precondition(Set(options.map(\.id)).count == options.count)
          if free.isEmpty { precondition(options.isEmpty) }
          for option in options {
            precondition(option != original && option.pot == original.pot && option.backdrop == original.backdrop)
            for i in held { precondition(option.photoCode(i) == original.photoCode(i)) }
            for i in free where option.photoCode(i) != original.photoCode(i) {
              precondition(fav.contains(option.photoCode(i)))
              precondition(option.textures.filter { $0 == option.textures[i] }.count == 1)
            }
          }
        }
      }
    }
  }
  let base = PlantArrangement(catalog.plants.first { $0.sku == "CAB01" }!)
  let pool = book.filtered(favourites: ["ANA17/02"], colour: nil)
  let one = LeafBook.ideas(for: base, keeping: 0, pins: [], from: pool)
  precondition(one.count == 2 && one[0].photoCode(1) == "ANA17/02" && one[1].photoCode(2) == "ANA17/02")
  precondition(LeafBook.ideas(for: base, keeping: 0, pins: [], from: []).isEmpty)
  let full = LeafBook.ideas(for: base, keeping: 0, pins: [], from: book.entries)
  let eligible = Set(book.entries.map(\.id)).subtracting([base.photoCode(0)])
  precondition(full.count <= eligible.count)
  for i in [1,2] {
    precondition(Set((full + [base]).map { $0.photoCode(i) }) == eligible)
  }
  let options = LeafBook.ideas(for: base, keeping: 0, pins: [2], from: book.entries)
  precondition(options.count == 40)
  precondition(options == LeafBook.ideas(for: base, keeping: 0, pins: [2], from: LeafBook(catalog.plants.reversed()).entries))
  var history = ArrangementHistory(base)
  history.togglePin(2)
  history.record(options[0])
  history.undo()
  precondition(history.current == base && history.pins == [2])
  history.redo()
  precondition(history.current == options[0] && history.pins == [2])
  let saved = try JSONEncoder().encode([history.current])
  precondition(PlantArrangement.saved(saved, plants: catalog.plants) == [options[0]])
  print("Leaf book: 43 identities, combined filters, two/three leaves, pins, undo and restoration passed")
}

let ids = Set(catalog.plants.map(\.id))
precondition(ids.count == 17 && catalog.plants.count == ids.count)
var layouts = LeafLayouts(count: ids.count)
for step in 0..<512 {
  let index = step % ids.count
  let before = layouts
  if step.isMultiple(of: 3) { layouts.shuffle() } else { layouts.change(index) }
  for i in catalog.plants.indices {
    precondition((0..<LeafLayouts.count).contains(layouts[i]))
    precondition((before[i] != layouts[i]) == (i == index || step.isMultiple(of: 3)))
  }
}
print("Independent gradient selections and full shuffles passed")
func checkLevels() {
  let suite = "Tatata.Checks." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  var levels = GradientLevels(defaults: defaults)
  precondition(levels.background == 20 && levels.card == 30 && !levels.linked)
  defaults.set(95, forKey: "tatata.gradientTransparency")
  levels = GradientLevels(defaults: defaults)
  precondition(levels.background == 95 && levels.card == 100)
  levels.setBackground(20, cardsEnabled: true)
  precondition(levels.card == 100)
  levels.setCard(30)
  precondition(levels.background == 20)
  levels.linked = true
  levels.setBackground(40, cardsEnabled: true)
  precondition(levels.card == 50)
  levels.setCard(22)
  precondition(levels.background == 12)
  levels.setBackground(99, cardsEnabled: true)
  precondition(levels.card == 100)
  levels.save(to: defaults)
  levels = GradientLevels(defaults: defaults)
  precondition(levels.linked && levels.background == 99 && levels.card == 100)
  levels.setBackground(55, cardsEnabled: true)
  precondition(levels.card == 65)
  levels.setCard(0)
  precondition(levels.background == 0)
  levels.setCard(35)
  precondition(levels.background == 25)
  levels.setBackground(60, cardsEnabled: false)
  precondition(levels.card == 35)
  levels.setCard(40)
  precondition(levels.background == 65)
  levels.setBackground(0, cardsEnabled: true)
  levels.setCard(1)
  precondition(levels.background == 1)
  levels.linked = false
  levels.setCard(0)
  levels.save(to: defaults)
  levels = GradientLevels(defaults: defaults)
  precondition(!levels.linked && levels.card == 0 && levels.background == 1)
}
checkLevels()
print("Independent and linked opacity, migration, bounds and persistence passed")
var used = Set([
  "seal.png", "tatata.png", "products/white-small.webp", "products/black-small.webp",
])
var photos = Set<String>()
let pairs: Set<String> = [
  "BEB05", "BEB07", "BEB08", "ANA09", "BEC10", "BEB12", "BEB13", "ANA17",
]
let triples: Set<String> = ["CAB01", "CAB02", "CAC03", "ALA04", "BEA06", "BEA11", "CAB14", "ANA15", "CAB16"]
precondition(Set(catalog.plants.map(\.sku)) == pairs.union(triples))
for plant in catalog.plants {
  let pair = pairs.contains(plant.sku)
  precondition(plant.leafCount == (pair ? 2 : 3))
  for color in ["white", "black"] {
    let path = plant.planter(color)
    precondition(path == "products/" + color + (pair ? "-2-small.webp" : "-small.webp"))
    used.insert(path)
  }
  used.insert(plant.cover)
  used.insert(plant.foliage)
  precondition(plant.comparisonImage == "comparison-\(plant.sku).jpg")
  used.insert(plant.comparisonImage)
  used.formUnion(plant.singles)
  used.insert("stitch-\(plant.sku).png")
  used.insert("leaf-\(plant.sku).png")
  used.formUnion(plant.productImages)
  precondition(!plant.botanicalPhotos.isEmpty)
  for credit in plant.botanicalPhotos {
    precondition(credit.path.hasPrefix("plants/"+plant.sku+"-"))
    photos.insert(credit.path)
  }
  for language in ["en", "zh", "it"] {
    let copy = plant.translations[language]!
    for text in [
      copy.name, copy.symbolism, copy.introduction, copy.flowerMessage, copy.dedication,
      copy.designStory, copy.fieldNote,
    ] {
      precondition(!text.isEmpty, "\(plant.id) - \(language)")
    }
    for field in [plant.common, plant.origin, plant.botanicalDescription, plant.careInformation]
      + plant.botanicalPhotos.map(\.caption)
    {
      precondition(field[language]?.isEmpty == false)
    }
  }
}
used.insert("paper-light.png")
for i in 0..<5 { used.insert("needle-\(i).png") }
for n in 0..<3 { used.insert("paper-bloom-\(n).png") }
used.formUnion(photos)
used.formUnion(StudioPose.photos.map { "studio-" + $0 + ".webp" })
let files = try FileManager.default.contentsOfDirectory(atPath: root.path).filter {
  $0.hasSuffix(".jpg") || $0.hasSuffix(".webp") || $0.hasSuffix(".png")
}
precondition(!files.contains { $0.hasPrefix("comparison-trial-") })
let productWebP = Set(files.filter { $0.hasPrefix("products_") && $0.hasSuffix(".webp") })
let scenes = Set((1...17).map { "products_scene-\($0).webp" })
let pots: Set<String> = ["products_white-small.webp", "products_black-small.webp", "products_white-2-small.webp", "products_black-2-small.webp"]
precondition(productWebP == scenes.union(pots))
let missing = Set(used.map { $0.replacingOccurrences(of: "/", with: "_") }).subtracting(files)
precondition(missing.isEmpty, "Missing files \(missing)")
for name in files {
  autoreleasepool {
    let url = root.appendingPathComponent(name)
    let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(
      src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)!
    precondition(image.width > 0 && image.height > 0, name)
    if name.hasPrefix("stitch-") {
      precondition(max(image.width, image.height) >= 1024, name)
      precondition(![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo), name)
    }
    if name.hasPrefix("leaf-") && name.hasSuffix(".png") {
      precondition(image.width == 2160 && image.height == 2754, name)
    }
  }
}
print(
  "\(catalog.plants.count) works × 3 languages, \(photos.count) botanical photos, \(files.count) images decoded"
)
for step in -3600...3600 {
  let position = Double(step) / 100
  let sample = CoverSample(position, count: 17)
  precondition(sample.nearest == wrap(Int(position.rounded()), 17))
  precondition(abs(sample.displacement) <= 0.5)
  let weights = (0..<17).map { sample.weight($0) }
  precondition(weights.min()! >= 0 && abs(weights.reduce(0, +) - 1) < 1e-10)
  precondition(weights[sample.nearest] == weights.max())
}
print("Cover tracking, continuous weights and wraparound passed")
for fps in [60, 120] {
  var glide = Glide()
  for delta in [-1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1] {
    glide.target += Double(delta)
    var settled = false
    for _ in 0..<(fps * 2) {
      if glide.advance(1.0 / Double(fps)) {
        settled = true
        break
      }
    }
    precondition(settled && glide.position == glide.target && glide.velocity == 0)
  }
  precondition(glide.position == 0 && wrap(-1, 17) == 16 && wrap(17, 17) == 0)
  print("Glide at simulated \(fps) Hz passed")
}

// Equal wall time gives equal positions even when display cadence changes.
for automatic in [false, true] {
  var slow = Glide(position: 16.55, velocity: 2.1, target: 17, automatic: automatic)
  var fast = slow
  for frame in 1...96 {
    if frame == 6 {
      slow.target = 15
      fast.target = 15
    }
    if frame == 9 {
      slow.target = 17
      fast.target = 17
    }
    _ = slow.advance(1.0 / 60)
    _ = fast.advance(1.0 / 120)
    _ = fast.advance(1.0 / 120)
    precondition(abs(slow.position - fast.position) < 0.0007)
    precondition(slow.position.isFinite && slow.velocity.isFinite)
  }
  precondition(abs(slow.position - 17) < 0.002)
}
for spread in [0.44, 0.5, 0.56] {
  var last = 0.0
  for step in 0...450 {
    let d = Double(step) / 100
    let a = CoverPose(distance: d, spread: spread)
    let b = CoverPose(distance: -d, spread: spread)
    precondition(a.shift >= last && a.shift == -b.shift && a.angle == -b.angle)
    precondition(
      a.scale > 0 && a.scale <= 1 && (0...1).contains(a.opacity) && (0...1).contains(a.seal))
    last = a.shift
  }
}
for fps in [60, 120] {
  let dt = 1 / Double(fps)
  var tap = Glide()
  tap.retarget(1, speed: 0, automatic: false, release: false, sideTap: true)
  var speeds = [Double]()
  for _ in 0..<fps {
    let done = tap.advance(dt)
    speeds.append(tap.velocity)
    if done { break }
  }
  precondition(tap.position == 1 && tap.velocity == 0)
  precondition(abs(Double(speeds.count) * dt - 0.78) < dt)
  precondition(speeds[fps / 10] < speeds[fps / 4] && speeds[fps / 4] > speeds[fps / 2])
  tap.retarget(-2, speed: 0, automatic: false, release: false, sideTap: true)
  for _ in 0..<(fps / 6) { _ = tap.advance(dt) }
  let x = tap.position
  tap.retarget(2, speed: tap.velocity, automatic: false, release: false, sideTap: true)
  precondition(tap.position == x)
  for _ in 0..<(2 * fps) { if tap.advance(dt) { break } }
  precondition(tap.position == 2 && tap.velocity == 0)
}
precondition(Glide.landing(position: 0.22, velocity: 0) == 0)
precondition(Glide.landing(position: 0.12, velocity: 2.4) == 1)
precondition(Glide.landing(position: 0, velocity: -12) == (-2))
print("Interrupted springs, wrap, perspective and release velocity passed")

// Measure the centre in points, not just the abstract carousel position.
for width in [190.0, 310, 390, 510] {
  let drag = CoverDrag(position: 16, width: width)
  for spread in [0.44, 0.5, 0.56] {
    for travel in [-32.0, -10, -1, 1, 10, 32] {
      let d = 16 - drag.position(travel)
      let displacement = width * CoverPose(distance: d, spread: spread).shift
      precondition(abs(displacement / travel - 1) < 0.05)
    }
  }
  precondition(drag.position(0) == 16 && drag.position(-drag.span) == 17)
  precondition(drag.speed(-1500, pause: 0.12) == 0)
}
var reverse = CoverDrag(position: 0.27, width: 390)
reverse.observe(-48)
reverse.observe(-33)
precondition(reverse.speed(-1800, pause: 0) == 0)
precondition(reverse.speed(900, pause: 0) < 0)
reverse.observe(-33.2)
precondition(reverse.speed(-1800, pause: 0) == 0)
let tablet = CoverDrag(position: 0, width: 390)
precondition(Glide.landing(position: tablet.position(-50), velocity: tablet.speed(-540, pause: 0.01)) == 1)
precondition(Glide.landing(position: tablet.position(-50), velocity: tablet.speed(-540, pause: 0.12)) == 0)
for start in [-0.73, -0.5, -0.42, -0.12, 0, 0.12, 0.42, 0.5, 0.73, 16.83] {
  for n in -60...60 {
    let v = Double(n) / 5
    let goal = Glide.landing(position: start, velocity: v)
    var slow = Glide(position: start)
    slow.retarget(goal, speed: v, automatic: false, release: true)
    var fast = slow
    let sign = goal < start ? -1.0 : 1.0
    var rebound = 0.0
    if abs(v) >= 4 { precondition(slow.coast == 2) }
    for _ in 1...(abs(v) >= 4 ? 120 : 60) {
      _ = slow.advance(1.0 / 60)
      for _ in 0..<2 {
        let before = abs(fast.velocity)
        _ = fast.advance(1.0 / 120)
        if abs(v) >= 4 {
          precondition(abs(fast.velocity) <= before + 1e-9 && fast.velocity * v >= 0)
          precondition((goal - fast.position) * sign >= -1e-9)
        }
        rebound = max(rebound, (fast.position - goal) * sign)
        if abs(v) >= 3 && v * sign > 0 {
          precondition(abs(fast.velocity) <= abs(v) + 2.0)
        }
      }
      precondition(abs(slow.position - fast.position) < 0.0007)
    }
    precondition(slow.position == goal && fast.position == goal && rebound < 0.014)
  }
}
// Check visible remaining travel, not just the duration of a nearly static tail.
for v in [8.0, -8, 12, -12] {
  let sign = v.sign == .minus ? -1.0 : 1.0
  var g = Glide(position: 0.18 * sign)
  let goal = Glide.landing(position:g.position, velocity:v)
  precondition(goal == 2 * sign)
  g.retarget(goal, speed:v, automatic:false, release:true)
  _ = g.advance(0)
  precondition(abs(g.velocity - v) < 1e-8)
  for _ in 1...6 { _ = g.advance(1.0/120) }
  precondition(abs(g.velocity) > (abs(v) == 8 ? 6.1 : 7.7))
  for _ in 1...6 { _ = g.advance(1.0/120) }
  precondition(abs(goal - g.position) < (abs(v) == 8 ? 1.21 : 1.03))
  // Keep the wheel moving through 100 ms, then enter the selected
  // slot before 500 ms. Check both the approach and the final centering.
  precondition(abs(g.velocity) > 4.5)
  for _ in 1...48 { _ = g.advance(1.0/120) }
  precondition((0.35...0.41).contains(abs(goal - g.position)))
  for _ in 1...60 { _ = g.advance(1.0/120) }
  precondition((0.12...0.15).contains(abs(goal - g.position)))
  for _ in 1...60 { _ = g.advance(1.0/120) }
  precondition((0.03...0.04).contains(abs(goal - g.position)))
  for _ in 1...54 { _ = g.advance(1.0/120) }
  precondition(abs(g.velocity) < 0.006 && abs(goal - g.position) < 0.00008)
  for _ in 1...6 { _ = g.advance(1.0/120) }
  precondition(g.position == goal && g.velocity == 0 && g.coast == 0)
}
var caught = Glide(position: 16.2)
caught.retarget(18, speed: 9, automatic: false, release: true)
_ = caught.advance(0.06)
precondition(caught.coast > 0)
let frozen = caught.position
caught.retarget(16, speed: -2, automatic: false, release: false)
precondition(caught.coast == 0 && caught.position == frozen)
_ = caught.advance(1.0 / 120)
precondition(caught.position < frozen)
print("Finger travel, pause, flick, catch, reverse and 60/120 Hz landing passed")

for width in [320.0, 420, 744, 1024, 1366] {
  for kind in [PageGesture.openGrid, .closeGrid, .back] {
    let range = kind.travel(width: width)
    precondition(kind.progress(-range, width: width) == 0)
    precondition(kind.progress(2 * range, width: width) == 1)
    precondition(!kind.commits(0.02, speed: 10, width: width))
    precondition(!kind.commits(0.41, speed: -2, width: width))
    precondition(kind.commits(0.35, speed: 2, width: width))
    precondition(kind.commits(0.95, speed: -1, width: width))
    for step in 0...120 {
      let progress = Double(step) / 120
      let current = kind.progress(range * progress, width: width)
      precondition(abs(current - progress) < 1e-10)
      let reverse = PageGesture.closeGrid.gridFraction(1 - current)
      precondition(abs(PageGesture.openGrid.gridFraction(current) - reverse) < 1e-10)
    }
  }
}
for pressure in [0.0, 0.3, 1, 1.4] {
  let first = PressPose(x: -1, y: 1, amount: pressure)
  let second = PressPose(x: 1, y: -1, amount: pressure)
  precondition(first.pitch == -second.pitch && first.yaw == -second.yaw)
  precondition(abs(first.pitch) <= 0.045 && abs(first.yaw) <= 0.056)
  let centre = PressPose(x: 0, y: 0, amount: pressure)
  precondition(centre.pitch == 0 && centre.yaw == 0)
}
print("Pinch, edge drag, reversal, gesture thresholds and press tilt passed")
for mode in [PageGesture.openGrid, .closeGrid, .back] {
  precondition(Trackpad.accepts(mode, x: 30, y: 3))
  precondition(Trackpad.accepts(mode, x: -30, y: 3) == (mode == .openGrid))
  precondition(!Trackpad.accepts(mode, x: 4, y: -30))
  precondition(!Trackpad.accepts(mode, x: 20, y: 20))
  precondition(!Trackpad.accepts(mode, x: 0, y: 0))
  for width in [230.0, 320, 420, 600, 1024, 1440] {
    let span = Trackpad.span(mode, width: width)
    precondition(span > 0 && span <= width)
    if mode == .back { precondition(span == width) }
    if mode == .openGrid { precondition(span <= 300) }
  }
}
print("Mac trackpad direction, scrolling and window sizes passed")

// Xcode can transcode PNGs to CgBI and premultiply alpha. Check their actual
// pixels in the same colour space instead of comparing the compressed files.
if CommandLine.arguments.count > 2 {
  let source = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
  func pixels(_ url: URL) -> [UInt8] {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
    var buffer = [UInt8](repeating: 0, count: image.width * image.height * 4)
    buffer.withUnsafeMutableBytes { raw in
      let context = CGContext(
        data: raw.baseAddress, width: image.width, height: image.height,
        bitsPerComponent: 8, bytesPerRow: image.width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return buffer
  }
  for name in try FileManager.default.contentsOfDirectory(atPath: source.path)
  where name.hasSuffix(".png") {
    let a = pixels(source.appendingPathComponent(name))
    let b = pixels(root.appendingPathComponent(name))
    precondition(a.count == b.count)
    let diff = zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
    let mean = Double(diff) / Double(a.count)
    precondition(mean < 1.0, "PNG mismatch \(name) \(mean)")
  }
  print("PNG comparison passed")
}

precondition(Exhibition.delays == [10, 30, 60, 120])
precondition(Exhibition.savedDelay(2) == 10 && Exhibition.savedDelay(5) == 10)
precondition(Exhibition.savedDwell(0) == 6.5)
for tick in 2...20 {
  let seconds = Double(tick) / 2
  precondition(Exhibition.savedDwell(seconds) == seconds)
}
for i in [0] + Exhibition.delays { precondition(Exhibition.savedDelay(i) == i) }
for slot in 0...4 {
  let left = Arrival(0.45, Double(-slot))
  let right = Arrival(0.45, Double(slot))
  precondition(left.opacity == right.opacity && left.rise == right.rise)
  let final = Arrival(Arrival.duration, Double(slot))
  precondition(final.opacity == 1 && final.spread == 1 && final.rise == 0)
}
precondition(Arrival(0.18, 0).opacity > 0 && Arrival(0.18, 1).opacity == 0)
precondition(Arrival(0.32, 1).opacity > 0 && Arrival(0.32, 2).opacity == 0)
let handoff = BrandDeparture(0.18, portraitPhone: true)
let firstCard = Arrival(0.18, 0)
precondition(abs(Arrival(0, 0).scale - 0.91) < 1e-9 && Arrival(0, 0).rise == 0.24)
precondition(handoff.ink < 0.15 && firstCard.opacity * (1 - handoff.paper) > 0.34)
for slot in 1...4 {
  let delay = 0.21 + 0.135 * Double(slot - 1)
  precondition(Arrival(delay, Double(slot)).opacity == 0)
  precondition(Arrival(delay + 0.01, Double(slot)).opacity > 0)
  let final = Arrival(Arrival.duration, Double(slot))
  precondition(final.opacity == 1 && final.spread == 1 && final.scale == 1)
}
for phone in [true, false] {
  for fps in [60, 120] {
    var previous = BrandDeparture(0, portraitPhone: phone)
    for i in 1...fps {
      let t = Double(i) / Double(fps)
      let pose = BrandDeparture(t, portraitPhone: phone)
      let card = Arrival(t, 0)
      precondition(pose.ink <= previous.ink && pose.paper <= previous.paper && pose.lift >= previous.lift)
      precondition(max(pose.ink, (1 - pose.paper) * card.opacity) > 0.22)
      previous = pose
    }
    precondition(previous.paper == 0 && previous.ink == 0)
  }
}
print("Cold start sequence, leaf photographs and exhibition delays passed")

let measured = Set([
  "CAB14", "BEB12", "CAC03", "CAB02", "BEB13", "BEA06", "BEB07", "ANA09", "BEB08", "BEC10",
])
precondition(Set(catalog.plants.filter(\.hasManualSize).map(\.sku)) == measured)
for plant in catalog.plants {
  precondition(plant.palette.count == 3 && Set(plant.palette.map(\.rgb)).count == 3)
  for lang in ["zh", "it", "en"] {
    for label in [plant.motif] + plant.palette.map(\.name) {
      precondition(label[lang]?.isEmpty == false)
    }
    for key in [
      plant.collection, "assembly", "adjust", "attach", "finishPot", "sizeCM", "sound", "favorites",
      "record", "savePiece", "unsavePiece", "find", "noMatches", "noSaved", "resetSearch",
      "allSeries", "anyLeaves", "pair", "triple", "leafGradient",
      "gradientTransparency", "cardTransparency", "linkTransparency", "gradientDetail", "gradientCards",
    ] {
      precondition(catalog.ui[key]?[lang]?.isEmpty == false)
    }
    for term in [plant.copy(lang).name, plant.copy(lang).symbolism, plant.sku.lowercased()] {
      let results = BrowseFilter(query: term).indices(in: catalog, saved: [])
      precondition(results.contains { catalog.plants[$0].id == plant.id })
    }
  }
}
let pieces = catalog.plants
precondition(BrowseFilter(query: "  守护   CAB01 ").indices(in: catalog, saved: []) == [0])
precondition(
  BrowseFilter(query: "墨绿", collection: "Anthurium", count: 2, savedOnly: true)
    .indices(in: catalog, saved: ["ana09", "ana15"]) == [8])
precondition(BrowseFilter(count: 2).indices(in: catalog, saved: []).count == pairs.count)
precondition(BrowseFilter(count: 3).indices(in: catalog, saved: []).count == triples.count)
precondition(BrowseFilter(query: "白日梦", count: 3).indices(in: catalog, saved: []) == [13])
precondition(BrowseFilter(query: "CAB14", count: 2).indices(in: catalog, saved: []).isEmpty)
precondition(BrowseFilter(savedOnly: true).indices(in: catalog, saved: []).isEmpty)
precondition(BrowseFilter().indices(in: catalog, saved: []) == Array(pieces.indices))
precondition(
  Arrival(0.10, 0).seal == 0 && Arrival(0.42, 0).seal > 0 && Arrival(0.42, 0).seal < 1
    && Arrival(0.82, 0).seal == 1)
print("Trilingual records, manual dimensions, combined filters and seal timing passed")

// A pair of cards at the same distance turns together even across the loop boundary.
for fps in [60, 120] {
  for slot in 0...4 {
    var left = CardTurn(leaves: false)
    var right = left
    left.turn(to: true, slot: -slot)
    right.turn(to: true, slot: slot)
    var changes = 0
    for frame in 1...fps * 2 {
      let face = left.showsLeaves
      let dt = 1.0 / Double(fps)
      left.advance(dt, ready: true)
      right.advance(dt, ready: true)
      precondition(left.progress == right.progress)
      if left.showsLeaves != face {
        changes += 1
        let expected = CardTurn.lag(slot) + CardTurn.duration / 2
        precondition(abs(Double(frame) * dt - expected) < dt + 1e-6)
      }
      let l = CardTurn.projection(at: left.progress, tilt: 0.72, side: -1)
      let r = CardTurn.projection(at: right.progress, tilt: -0.72, side: 1)
      precondition(abs(l.depth + r.depth) < 1e-8 && abs(l.width - r.width) < 1e-8)
    }
    precondition(!left.active && left.showsLeaves && changes == 1)
    left.turn(to: false, slot: slot)
    left.advance(1.0, ready: false)
    precondition(left.showsLeaves && left.active)
    let before = left.progress
    left.turn(to: true, slot: slot)
    precondition(left.progress == before)
    left.advance(1.0, ready: true)
    precondition(!left.active && left.showsLeaves)
    left.turn(to: false, slot: slot)
    left.advance(2, ready: true)
    precondition(!left.active && !left.showsLeaves)
  }
}
for rate in [60, 120] {
  let dt = 1.0 / Double(rate)
  var tapped = CardTurn(leaves: false)
  tapped.turn(to: true, slot: 0)
  var elapsed = 0.0
  while tapped.active && elapsed < 1 {
    let before = tapped.progress
    tapped.advance(dt, ready: true, opening: true)
    if elapsed == 0 { precondition(tapped.progress < 1.03 * dt / CardTurn.duration) }
    precondition(tapped.progress >= before && tapped.progress - before <= 2 * dt / CardTurn.duration + 1e-8)
    elapsed += dt
  }
  precondition(abs(elapsed - 0.335) < dt && tapped.showsLeaves)
  tapped.turn(to: false, slot: 0)
  for _ in 0..<rate { tapped.advance(dt, ready: false, opening: true) }
  precondition(tapped.active && tapped.showsLeaves)
  tapped.turn(to: true, slot: 0)
  for _ in 0..<rate { tapped.advance(dt, ready: true) }
  precondition(!tapped.active && tapped.showsLeaves)
}
// A turning card may reveal the next card, but it may never push either
// projected edge beyond the bounds it occupied before the flip.
for step in -45...45 {
  let pose = CoverPose(distance: Double(step) / 10, spread: 0.44)
  let k = pose.scale / (2 * TurnProjection.cameraDistance)
  for direction in [-1.0, 1.0] {
    for tick in 0...240 {
      let p = CardTurn.projection(at: Double(tick) / 240, tilt: pose.angle, side: direction)
      if tick == 120 { precondition(p.width < 1e-8) }
      for sign in [-1.0, 1.0] {
        let factor = p.scale / (1 + sign * k * p.depth * p.scale)
        let rest = 1 / (1 + sign * k * sin(pose.angle))
        precondition(factor * p.width <= rest * cos(pose.angle) + 1e-8)
        if tick == 0 || tick == 240 { precondition(abs(factor - rest) < 1e-8) }
      }
    }
  }
}
print("Card projections remain inside resting edges in both directions")
print("Centre-out flip timing, edge swaps, delayed image loading and reversal passed")
for (sku, en, zh) in [
  ("BEB07", "Begonia January", "一月·秋海棠"), ("BEB13", "Begonia February", "二月·秋海棠"),
  ("ANA15", "Anthurium Ace Of Spades", "黑桃·花烛"), ("CAB16", "Pink Symphony Caladium", "粉丝和声·彩叶芋"),
] {
  let index = pieces.firstIndex { $0.sku == sku }!
  let p = pieces[index]
  precondition(p.copy("en").name == en && p.copy("it").name == en && p.copy("zh").name == zh)
  for query in [en, zh, zh.replacingOccurrences(of: "·", with: "")] {
    precondition(BrowseFilter(query: query).indices(in: catalog, saved: []) == [index])
  }
}
print("Four canonical product names and searches passed")
// Opening and closing share a reversible colour and content timeline.
for layer in [GridLayer.home, .field, .grid] {
  let rising = layer == .grid
  precondition(layer.opacity(0) == (rising ? 0 : 1))
  precondition(layer.opacity(1) == (rising ? 1 : 0))
  var previous = layer.opacity(0)
  for step in 1...480 {
    let time = Double(step) / 480
    let current = layer.opacity(time)
    precondition(rising ? current >= previous : current <= previous)
    precondition(abs(current - previous) < 0.01)
    precondition(GridLayer.home.opacity(time) * GridLayer.grid.opacity(time) < 0.04)
    precondition(GridLayer.field.opacity(time) >= GridLayer.home.opacity(time))
    previous = current
  }
}
print("Continuous grid background and bounded page overlap passed")
for count in 1...17 {
  for columns in 1...8 {
    for rank in 0..<count {
      let timing = GridTiming(rank: rank, count: count, columns: columns)
      let first = (rank / columns) * columns
      let last = min(first + columns, count) - 1
      let opposite = GridTiming(rank: first + last - rank, count: count, columns: columns)
      precondition(
        timing.entryDelay == opposite.entryDelay && timing.exitDelay == opposite.exitDelay)
      precondition(abs(timing.side + opposite.side) < 1e-10)
      precondition(timing.exitDelay >= 0 && timing.exitDelay + 0.31 < 0.48)
    }
  }
}
print("Full and filtered grid entry, mirrored columns and exit timing passed")

for (w, h) in [(320, 540), (375, 647), (390, 759), (420, 815), (440, 860),
               (568, 300), (667, 375), (740, 370), (792, 400), (768, 1024), (1366, 980)] {
  let layout = GalleryLayout(width: CGFloat(w), height: CGFloat(h))
  let room = CGFloat(h) - layout.header - layout.footer
  precondition(layout.cardHeight > 130)
  if layout.horizontal {
    precondition(layout.cardHeight + 42 <= room && layout.cardHeight * 0.75 < CGFloat(w) / 2)
  } else {
    precondition(layout.cardHeight + 170 <= room)
  }
  if w < 480 {
    precondition(GalleryLayout.columns(contentWidth: CGFloat(w - 38)) == 2)
    precondition(layout.cardHeight * 0.75 < CGFloat(w) * 0.75)
  }
}
print("Phone portrait, landscape and tablet layouts passed")

for phone in [true, false] {
  for width in [320, 360, 375, 390, 420, 440, 768, 1024, 1366] {
    let layout = GalleryLayout(width: CGFloat(width), height: 800)
    let inset = layout.headerMargin(phone: phone)
    let controls: CGFloat = phone ? 177 : 221
    let brand: CGFloat = width < 360 ? 62 : (width > 690 ? min(140, CGFloat(width) * 0.145) : 82)
    let gaps: CGFloat = width < 360 ? 0 : (width > 690 ? 30 : 15)
    precondition(2 * inset + brand + controls + gaps <= CGFloat(width))
    if phone { precondition(inset >= 20) }
    if width >= 768 { precondition(inset >= 36) }
  }
}
print("Phone and tablet header margins and controls passed")

// Reference windows from 1.6.0 (41), including the slight overlap
// between the last title frames and the retracting paper.
let classicWindows: [(PanelStage, Double)] = [
  (.paper, 0), (.title, 0.05), (.fullscreen, 0.14), (.exhibition, 0.23), (.schedule, 0.23),
  (.gradient, 0.33), (.colors, 0.41), (.cardLevels, 0.41), (.appearance, 0.49),
  (.parallax, 0.49), (.strength, 0.49), (.awake, 0.49), (.footer, 0.57)
]
precondition(PanelStage.paper.duration(open: true) == 0.39)
precondition(abs(PanelStage.opening - 0.76) < 1e-8 && PanelStage.closing == 0.29)
precondition(PanelStage.allCases == classicWindows.map { $0.0 })
for (stage, start) in classicWindows {
  let length = stage == .paper ? 0.50 : 0.43
  precondition(stage.travel == (stage == .paper ? 0 : 14))
  precondition(stage.collapsedScale == (stage == .paper ? 0.46 : 1))
  for open in [false, true] {
    let span = open ? PanelStage.opening : PanelStage.closing
    let delay = stage.delay(open: open)
    let duration = stage.duration(open: open)
    precondition(delay >= 0 && duration > 0 && delay + duration <= span + 1e-8)
    for hz in [60, 120] {
      for frame in 0...Int(ceil(span * Double(hz))) {
        let seconds = Double(frame) / Double(hz)
        let closing = (1 - seconds / span - start) / length
        let t = min(1, max(0, open ? (seconds - delay) / duration : closing))
        let expected = t * t * (3 - 2 * t)
        let u = min(1, max(0, (seconds - delay) / duration))
        let cubic = 3 * (1 - u) * u * u + u * u * u
        precondition(abs((open ? cubic : 1 - cubic) - expected) < 1e-8)
      }
    }
  }
}
for opening in [true, false] {
  let paper = PanelStage.paper
  let mask = PanelStage.contentWindow(open: opening)
  for hz in [60, 120] {
    for tick in 0...hz {
      let time = Double(tick) / Double(hz)
      func extent(_ delay: Double, _ duration: Double) -> Double {
        let t = min(1, max(0, (time - delay) / duration))
        let k = t * t * (3 - 2 * t)
        return opening ? k : 1 - k
      }
      precondition(extent(mask.delay, mask.duration) <= extent(paper.delay(open: opening), paper.duration(open: opening)))
    }
  }
}
let primaryRows: [PanelStage] = [.title, .fullscreen, .exhibition, .gradient,
  .appearance, .parallax, .awake, .footer]
let slideMilliseconds = [178, 189, 204, 223, 251, 293, 349, 419]
for (i, stage) in primaryRows.enumerated() {
  precondition(abs(stage.delay(open: true) * 1000 - Double(12 + i * (19 + 4 * i))) < 1e-8)
  precondition(abs(stage.duration(open: true) * 1000 - Double(slideMilliseconds[i])) < 1e-8)
}
var previousGap = 0.0
for (a, b) in zip(primaryRows, primaryRows.dropFirst()) {
  let gap = b.delay(open: true) - a.delay(open: true)
  precondition(gap > previousGap && b.duration(open: true) > a.duration(open: true))
  precondition(gap < a.duration(open: true))
  previousGap = gap
}
let cascade = PanelStage.allCases.filter { $0 != .paper }
for (a,b) in zip(cascade, cascade.dropFirst()) {
  precondition(a.delay(open: true) < b.delay(open: true))
  precondition(a.duration(open: true) < b.duration(open: true))
}
precondition(abs(PanelStage.footer.delay(open: true) + PanelStage.footer.duration(open: true)
                 - PanelStage.opening) < 1e-8)
print("Progressive menu opening and original closing timing at 60 and 120 Hz passed")

for (curve, base, first, second) in [(PhotoTravel.enter, 0.50, 0.22, 0.24),
                                      (PhotoTravel.leave, 0.46, 0.25, 0.30)] {
  precondition(abs(curve.duration - base - 0.10) < 1e-8)
  precondition(abs(curve.x1 * curve.duration - first * base) < 1e-8)
  precondition(abs(curve.x2 * curve.duration - second * base) < 1e-8)
  precondition(0 < curve.x1 && curve.x1 < curve.x2 && curve.x2 < 1)
  precondition(0 < curve.y1 && curve.y1 < 1)
}
precondition(PhotoTravel.returnDuration == PhotoTravel.leave.duration)
let homeCard = CGRect(x: 242, y: 120, width: 300, height: 400)
let albumCard = CGRect(x: 36, y: 64, width: 480, height: 640)
for step in 0...120 {
  let t = Double(step) / 120
  let current = CGRect(x: 242 - 206 * t, y: 120 - 56 * t, width: 300 + 180 * t, height: 400 + 240 * t)
  let duration = PhotoTravel.reversedDuration(home: homeCard, visible: current, destination: albumCard)
  precondition(abs(duration - (0.42 + 0.14 * t)) < 1e-8)
}
precondition(PhotoTravel.reversedDuration(home: homeCard, visible: homeCard, destination: homeCard) == 0.42)
precondition(PhotoTravel.reversedDuration(home: homeCard, visible: albumCard.offsetBy(dx: -200, dy: 0),
                                          destination: albumCard) == PhotoTravel.returnDuration)
print("Smooth card acceleration, image readiness and proportional return timing passed")
let detailViewport = CGRect(x: 0, y: 70, width: 420, height: 745)
let mainPhoto = CGRect(x: 26, y: 86, width: 368, height: 368 / 0.75)
precondition(PhotoTravel.fits(mainPhoto, in: detailViewport))
precondition(PhotoTravel.fits(mainPhoto.offsetBy(dx: 0, dy: -16.5), in: detailViewport))
precondition(!PhotoTravel.fits(mainPhoto.offsetBy(dx: 0, dy: -90), in: detailViewport))
precondition(!PhotoTravel.fits(mainPhoto.offsetBy(dx: 0, dy: -198), in: detailViewport))
precondition(!PhotoTravel.fits(mainPhoto.offsetBy(dx: 0, dy: -900), in: detailViewport))
precondition(!PhotoTravel.fits(mainPhoto, in: .null))
precondition(!PhotoTravel.fits(.zero, in: detailViewport))
precondition(PhotoTravel.source(mainPhoto, in: detailViewport) == mainPhoto)
for scroll: CGFloat in [24, 90, 160] {
  let photo = mainPhoto.offsetBy(dx: 0, dy: -scroll)
  precondition(PhotoTravel.source(photo, in: detailViewport) == photo.intersection(detailViewport))
}
for scroll: CGFloat in [210, 500, 1400] {
  precondition(PhotoTravel.source(mainPhoto.offsetBy(dx: 0, dy: -scroll), in: detailViewport) == nil)
}
precondition(PhotoTravel.source(mainPhoto, in: .null) == nil)
precondition(PhotoTravel.source(.zero, in: detailViewport) == nil)
for rate in [60, 120] {
  let ticks = Int(ceil(PhotoTravel.returnDuration * Double(rate)))
  var last = ArticleReturn(0)
  precondition(last.detailOpacity == 1 && last.homeOpacity == 0)
  precondition(last.homeOffset == 12 && last.detailOffset == 0)
  for step in 1...ticks {
    let pose = ArticleReturn(Double(step) / Double(ticks))
    precondition(pose.detailOpacity <= last.detailOpacity && pose.homeOpacity >= last.homeOpacity)
    precondition(pose.homeOffset <= last.homeOffset && pose.homeOffset >= 0)
    precondition(pose.detailOffset >= last.detailOffset && pose.detailOffset <= 24)
    if pose.homeOpacity == 1 { precondition(pose.homeOffset == 0) }
    if Double(step) / Double(ticks) >= 0.86 {
      precondition(pose.homeOffset == 0 && pose.homeOpacity == 1 && pose.detailOpacity == 0)
    }
    precondition(pose.detailOpacity + pose.homeOpacity > 0.39)
    precondition(pose.detailOpacity * pose.homeOpacity < 0.10)
    last = pose
  }
  precondition(last.detailOpacity == 0 && last.homeOpacity == 1)
  precondition(last.homeOffset == 0 && last.detailOffset == 24)
}
print("Clipped detail photo and scrolled article return passed")

for query in ["ＡＮＡ０９", "ana-09", "Ana_09", "ANA‑09", "克莱恩・花烛"] {
  precondition(BrowseFilter(query: query).indices(in: catalog, saved: []) == [8])
}
precondition(BrowseFilter(query: "pink-symphony").indices(in: catalog, saved: []) == [15])
precondition(BrowseFilter(query: "ANA–09", count: 3).indices(in: catalog, saved: []).isEmpty)
precondition(Set(catalog.plants.map(\.sku)).count == catalog.plants.count)
for (key, labels) in catalog.ui {
  for lang in ["zh", "en", "it"] {
    precondition(labels[lang]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
                 "Missing UI label \(key) in \(lang)")
  }
}
print("Full-width codes, punctuation, combined filters and localized UI passed")

let portrait = CGSize(width: 350, height: 700)
let landscape = CGSize(width: 700, height: 350)
let content = CGSize(width: 1400, height: 1800)
let focus = PhotoViewport.focus(offset: CGPoint(x: 350, y: 460), viewport: portrait, content: content)
let rotated = PhotoViewport.offset(focus: focus, viewport: landscape, content: content)
precondition(PhotoViewport.focus(offset: rotated, viewport: landscape, content: content) == focus)
precondition(PhotoViewport.offset(focus: .zero, viewport: landscape, content: portrait) == .zero)
let edge = PhotoViewport.offset(focus: CGPoint(x: 1, y: 1), viewport: portrait, content: landscape)
precondition(edge == CGPoint(x: 350, y: 0))
print("Zoom focus, rotation and edge clamping passed")

func checkComparison() {
  var selection = Comparison(active: true)
  selection.toggle(8)
  precondition(!selection.ready)
  selection.toggle(14)
  precondition(selection.ready && !selection.full)
  selection.toggle(15)
  selection.toggle(0)
  precondition(selection.full && selection.order == [8, 14, 15])
  selection.replace(14, with: 8)
  selection.replace(1, with: 4)
  precondition(selection.order == [8, 14, 15])
  selection.replace(14, with: 3)
  precondition(selection.order == [8, 3, 15])
  selection.toggle(8)
  precondition(selection.order == [3, 15])
  let shades = Set(pieces.flatMap { $0.palette.map(\.rgb) })
  for shade in shades {
    let matched = BrowseFilter(shade: shade).indices(in: catalog, saved: [])
    precondition(matched == pieces.indices.filter { i in pieces[i].palette.contains { $0.rgb == shade } })
    let index = matched[0]
    let p = pieces[index]
    let filter = BrowseFilter(query: p.sku, collection: p.collection, count: p.leafCount,
                              savedOnly: true, shade: shade)
    precondition(filter.indices(in: catalog, saved: [p.id]) == [index])
    precondition(filter.indices(in: catalog, saved: []).isEmpty)
  }
  print("Comparison order, limits, replacement and \(shades.count) colour filters passed")
}
checkComparison()
precondition(Trackpad.pullsCard(x: 4, y: 40))
precondition(!Trackpad.pullsCard(x: 4, y: -40))
precondition(!Trackpad.pullsCard(x: -40, y: 40))
precondition(!Trackpad.opensCard(distance: 19, speed: 750))
precondition(Trackpad.opensCard(distance: 30, speed: 300))
precondition(!Trackpad.opensCard(distance: 60, speed: -400))
precondition(Trackpad.opensCard(distance: 60, speed: 0))
print("Vertical trackpad direction, threshold and reversal passed")

func checkTwoFingerBack() {
  let right = CGPoint(x: 17, y: -3)
  precondition(TwoFingerBack.accepts(right, CGPoint(x: 14, y: 1)))
  for bad in [CGPoint.zero, CGPoint(x: -20, y: 0), CGPoint(x: 1, y: -24),
              CGPoint(x: 8, y: 18), CGPoint(x: 10, y: -28), CGPoint(x: 4, y: 1)] {
    precondition(!TwoFingerBack.accepts(bad, bad))
    precondition(!TwoFingerBack.accepts(right, bad))
  }
  for width in [390.0, 744, 834, 1024, 1366] {
    let kind = PageGesture.back
    let span = Trackpad.span(kind, width: width)
    precondition(kind.progress(83, width: width) == 83 / span)
    precondition(!kind.commits(22 / span, speed: 10, width: width))
    precondition(kind.commits(225 / span, speed: 0, width: width))
    precondition(!kind.commits(230 / span, speed: -700 / span, width: width))
    precondition(kind.commits(105 / span, speed: 1100 / span, width: width))
  }
  print("iPad right swipe, pinch and scroll rejection, Mac parity and reversal passed")
}
checkTwoFingerBack()

func checkSavedGroups() {
  let suite = "Tatata.Checks." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  let ids = pieces.map(\.id)
  let group = [ids[8], ids[14], ids[15]]
  var saved = SavedComparisons(ids: ids, defaults: defaults)
  saved.toggle([])
  saved.toggle([ids[0], ids[0]])
  precondition(saved.groups.isEmpty)
  saved.toggle(group)
  saved.toggle([ids[1], ids[0]])
  saved.save(to: defaults)
  let rotated = Array(ids.reversed())
  var restored = SavedComparisons(ids: rotated, defaults: defaults)
  precondition(restored == saved)
  let board = restored.restore(group, ids: rotated)
  precondition(board?.order.map { rotated[$0] } == group && board?.viewing == true)
  precondition(restored.restore(group, ids: Array(ids.prefix(10))) == nil)
  restored.toggle(group)
  precondition(restored.groups == [[ids[1], ids[0]]])
  precondition(SavedComparisons(ids: Array(ids.prefix(10)), defaults: defaults) == restored)
  print("Saved comparisons, restart, reordered catalogue and unavailable works passed")
}
checkSavedGroups()

func checkComparisonEdits() {
  let suite = "Tatata.Checks." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  let ids = pieces.map(\.id)
  let a = [ids[8], ids[14]], b = [ids[15], ids[1]], c = [ids[2], ids[6], ids[9]]
  defaults.set([a, b], forKey: "tatata.savedComparisons")
  var library = SavedComparisons(ids: ids, defaults: defaults)
  precondition(library.groups == [a, b])
  library.rename(b, to: "  红色系  ")
  library.togglePin(b)
  library.toggle(c)
  precondition(library.groups == [b, c, a] && library.entries.first?.name == "红色系")
  library.save(to: defaults)
  var next = SavedComparisons(ids: Array(ids.reversed()), defaults: defaults)
  precondition(next == library && next.entries.first?.pinned == true)
  next.togglePin(a)
  next.togglePin(b)
  precondition(next.groups == [a, b, c] && !next.entries[1].pinned)
  next.rename(b, to: "  ")
  precondition(next.entries[1].name.isEmpty)
  next.toggle(a)
  precondition(next.groups == [b, c] && !next.entries.contains(where: \.pinned))
  print("Legacy comparison migration, pinning, naming, removal and restart passed")
}
checkComparisonEdits()

func checkExhibitionSource() {
  let suite = "Tatata.Checks." + UUID().uuidString
  let defaults = UserDefaults(suiteName: suite)!
  defer { defaults.removePersistentDomain(forName: suite) }
  let ids = pieces.map(\.id)
  let group = [ids[10], ids[1], ids[9]]
  var library = SavedComparisons(ids: ids, defaults: defaults)
  func order(_ source: ExhibitionSource, _ saved: Set<String> = []) -> [Int] {
    source.indices(ids: ids, saved: saved, library: library)
  }
  precondition(order(.load(defaults)) == Array(ids.indices))
  var draft = ExhibitionList([ids[3], "missing", ids[3], ids[9]], available: ids)
  draft.toggle(ids[0])
  draft.shift(ids[9], by: -1)
  draft.shift(ids[9], by: -1)
  draft.shift(ids[0], by: 1)
  precondition(order(.custom(draft.ids)) == [9,3,0])
  ExhibitionSource.custom(draft.ids).save(defaults)
  precondition(order(.load(defaults)) == [9,3,0])
  ExhibitionSource.all.save(defaults)
  draft.toggle(ids[3])
  precondition(order(.custom(draft.ids)) == [9,0])
  precondition(order(.custom(["gone"])).isEmpty)
  var show = ExhibitionQueue()
  precondition(show.next(in: [9,3,0], after: 3, shuffled: false, restart: true) == 9)
  precondition(show.next(in: [9,3,0], after: 0, shuffled: false, restart: false) == 9)
  print("Custom exhibition order, persistence, changes and loop passed")
  let products = catalog.plants.map(\.sku)
  let originalList = [ids[8], ids[11], ids[2]]
  defaults.set(originalList, forKey: ExhibitionList.key)
  var covered = Set<Int>()
  var labels = 0
  for theme in StitchTheme.allCases {
    let source = ExhibitionSource.themed(theme)
    source.save(defaults)
    let restored = ExhibitionSource.load(defaults)
    let works = restored.indices(ids: ids, saved: [], library: library, skus: products)
    precondition(source == restored && restored.theme == theme && works == order(source))
    precondition(works.map { products[$0] } == theme.samples.map(\.id))
    precondition(works.count == [5,8,5,7,5][theme.rawValue] && Set(works).count == works.count)
    precondition(defaults.stringArray(forKey: ExhibitionList.key) == originalList)
    let reversed = Array(products.reversed())
    let reverseOrder = source.indices(ids: ids, saved: [], library: library, skus: reversed)
    precondition(reverseOrder.map { reversed[$0] } == theme.samples.map(\.id))
    precondition(theme.sequence(skus: ["missing"]).isEmpty)
    precondition(theme.sequence(skus: products.filter { $0 != theme.samples[0].id }).count == works.count - 1)
    var queue = ExhibitionQueue()
    var current = works[2]
    for i in 0...works.count {
      current = queue.next(in: works, after: current, shuffled: false, restart: i == 0)!
      precondition(current == works[i % works.count])
    }
    for _ in 0..<4 {
      var pass = Set<Int>()
      for _ in works {
        let next = queue.next(in: works, after: current, shuffled: true, restart: false)!
        precondition(next != current && pass.insert(next).inserted)
        current = next
      }
      precondition(pass == Set(works))
    }
    for locale in ["zh", "en", "it"] {
      precondition(theme.exhibitionTitle[locale]?.isEmpty == false)
      for index in works {
        precondition(theme.sample(products[index])?.note[locale]?.isEmpty == false)
        labels += 1
      }
    }
    covered.formUnion(works)
  }
  precondition(covered.count == 17 && labels == 90)
  ExhibitionSource.all.save(defaults)
  precondition(ExhibitionSource.load(defaults).theme == nil && order(.custom(originalList)) == [8,11,2])
  print("Themed exhibitions checked 5 shows, 30 entries, 90 labels, order, shuffle, storage and custom list")
  let options = ExhibitionOptions(shuffled: true, alternate: true, focus: false)
  precondition(ExhibitionOptions.load(defaults) == ExhibitionOptions())
  options.save(defaults)
  precondition(ExhibitionOptions.load(defaults) == options)
  var rotating = ExhibitionOptions.load(defaults)
  precondition(rotating.alternate && rotating.shuffled)
  precondition(!rotating.welcome)
  precondition(!rotating.website && !rotating.instagram)
  rotating.instagram = true
  rotating.save(defaults)
  precondition(ExhibitionOptions.load(defaults).instagram && !ExhibitionOptions.load(defaults).website)
  precondition(ExhibitionOptions.load(defaults).webPair)
  rotating.instagram = false
  rotating.website = true
  rotating.save(defaults)
  precondition(ExhibitionOptions.load(defaults).website)
  precondition(ExhibitionOptions.load(defaults).webPair)
  rotating.website = false
  var pairs = ExhibitionOptions()
  precondition(pairs.exhibitionCodes.isEmpty)
  pairs.webPair = true
  precondition(pairs.exhibitionCodes == [.website, .instagram])
  pairs.messagingPair = true
  pairs.save(defaults)
  precondition(ExhibitionOptions.load(defaults).exhibitionCodes == [.website,.instagram,.wechat,.rednote])
  pairs.webPair = false
  precondition(pairs.exhibitionCodes == [.wechat,.rednote])
  pairs.focus = false
  precondition(pairs.exhibitionCodes.isEmpty)
  pairs.save(defaults)
  pairs = ExhibitionOptions.load(defaults)
  precondition(!pairs.focus && pairs.messagingPair && !pairs.webPair)
  pairs.focus = true
  precondition(pairs.exhibitionCodes == [.wechat,.rednote])
  print("Exhibition QR groups and migration passed")
  rotating.greeting = "Buongiorno"
  rotating.welcome = true
  rotating.save(defaults)
  precondition(ExhibitionOptions.load(defaults).welcome)
  rotating.welcome = false
  precondition(!rotating.welcome && rotating.greeting == "Buongiorno")
  var legacy = try! PropertyListSerialization.propertyList(from: PropertyListEncoder().encode(rotating), format: nil) as! [String: Any]
  legacy["languageRotation"] = true
  legacy["returnHome"] = false
  defaults.set(try! PropertyListSerialization.data(fromPropertyList: legacy, format: .binary, options: 0), forKey: "tatata.exhibitionOptions")
  precondition(ExhibitionOptions.load(defaults) == rotating)
  rotating.save(defaults)
  precondition(ExhibitionOptions.load(defaults) == rotating)
  precondition(!rotating.studioOpening && rotating.nextOpening(after: nil) == nil)
  let moments = StudioMoment.allCases
  precondition(moments.map(\.path) == ["studio-needle.webp","studio-hands.webp","studio-window.webp",
                                       "studio-shelf.webp","studio-market.webp"])
  precondition(Set(moments.map(\.path)) == Set(StudioPose.photos.map { "studio-" + $0 + ".webp" }))
  for item in moments {
    for l in ["zh", "en", "it"] {
      precondition(item.title[l]?.isEmpty == false && item.caption[l]?.isEmpty == false)
    }
  }
  for greeting in [false,true] {
    for studio in [false,true] {
      for light in [false, true] {
        var combination = rotating
        combination.welcome = greeting
        combination.studioOpening = studio
        combination.lightOpening = light
        combination.save(defaults)
        precondition(ExhibitionOptions.load(defaults) == combination && combination.greeting == "Buongiorno")
        var pages = [ExhibitionOpening]()
        while let next = combination.nextOpening(after: pages.last) {
          pages.append(next)
          precondition(pages.count <= 7)
        }
        let expected: [ExhibitionOpening] = (greeting ? [.greeting] : []) +
          (studio ? moments.map(ExhibitionOpening.studio) : []) + (light ? [.light] : [])
        precondition(pages == expected)
        let total = pages.reduce(0.0) { $0 + $1.seconds }
        precondition(total == (greeting ? 5 : 0) + (studio ? 25 : 0) + (light ? 8 : 0))
      }
    }
  }
  rotating.save(defaults)
  for lang in ["zh", "en", "it"] {
    precondition(LightPrelude.caption[lang]?.isEmpty == false && LightPrelude.title[lang]?.isEmpty == false)
  }
  var previousLight = 0.0
  for frame in 0...480 {
    let light = LightPrelude.lamp(at: Double(frame) / 60)
    precondition(light.position >= previousLight && (0...1).contains(light.position))
    precondition((27.99...57.01).contains(light.degrees))
    previousLight = light.position
  }
  print("Eight exhibition openings, light arc and languages checked")
  var reader = StudioPlayback()
  reader.play(at: 0)
  reader.pause(at: 2)
  reader.advance(at: 30)
  precondition(!reader.playing && reader.elapsed(at: 30) == 2 && reader.page == .needle)
  reader.play(at: 40)
  reader.advance(at: 42.9)
  precondition(reader.page == .needle)
  reader.advance(at: 43)
  precondition(reader.page == .hands && reader.playing)
  reader.select(.window)
  precondition(!reader.playing && reader.elapsed(at: 50) == 0)
  reader.play(at: 50)
  for time in [55.0, 60, 65] { reader.advance(at: time) }
  precondition(reader.ended && !reader.playing && reader.page == .market)
  reader.play(at: 120)
  precondition(reader.page == .needle && reader.playing && reader.elapsed(at: 120) == 0)
  print("Studio album checked 5 photos, 3 languages, 4 opening sequences, pause, resume, select and replay")
  for count in [1, 3, 17] {
    for shuffled in [true, false] {
      var deck = ExhibitionQueue()
      var position = 0
      for _ in 0..<4 {
        var seen = Set<Int>()
        for _ in 0..<count {
          position = deck.next(in: Array(0..<count), after: position, shuffled: shuffled, restart: false)!
          seen.insert(position)
        }
        precondition(seen.count == count)
      }
    }
  }
  print("Exhibition rounds, saved options and legacy defaults passed")
  let series = catalog.plants.map(\.collection)
  for name in Set(series) {
    let selection = ExhibitionSource.collection(name)
    let matches = selection.indices(ids: catalog.plants.map(\.id), saved: [], library: library, collections: series)
    precondition(matches == series.indices.filter { series[$0] == name })
  }
  var queue = ExhibitionQueue()
  precondition(queue.next(in: [], after: 4, shuffled: true, restart: false) == nil)
  precondition(queue.next(in: [2], after: 2, shuffled: true, restart: false) == 2)
  precondition(queue.next(in: [3, 5, 2], after: 5, shuffled: false, restart: false) == 2)
  var current = 2
  for _ in 0..<50 {
    var seen = Set<Int>()
    for _ in 0..<3 {
      let next = queue.next(in: [3, 5, 2], after: current, shuffled: true, restart: false)!
      precondition(next != current)
      current = next
      seen.insert(next)
    }
    precondition(seen == [3, 5, 2])
  }
  precondition(ExhibitionSource.next(after: 0, in: order(.favorites)) == nil)
  precondition(ExhibitionSource.next(after: 1, in: order(.favorites, [ids[1], "unknown"])) == nil)
  precondition(order(.favorites, Set(group)) == [1, 9, 10])
  library.toggle(group)
  let source = ExhibitionSource.comparison(group)
  source.save(defaults)
  library.rename(group, to: "深绿与绯红")
  library.togglePin(group)
  let selected = order(.load(defaults))
  precondition(selected == [10, 1, 9])
  precondition(ExhibitionSource.next(after: 8, in: selected) == 10)
  precondition(ExhibitionSource.next(after: 10, in: selected) == 1)
  precondition(ExhibitionSource.next(after: 9, in: selected) == 10)
  let reversed = Array(ids.reversed())
  precondition(source.indices(ids: reversed, saved: [], library: library).map { reversed[$0] } == group)
  library.toggle(group)
  precondition(order(.load(defaults)).isEmpty)
  print("Exhibition sources, saved order, favourites, wraparound and removal passed")
}
checkExhibitionSource()

for tablet in [false, true] {
  let travel = TiltStrength.allCases.map { $0.travel(tablet: tablet) }
  precondition(travel.first == CGSize(width: 5, height: 3))
  for (a, b) in zip(travel, travel.dropFirst()) {
    precondition(b.width > a.width && b.height > a.height)
  }
}
print("Three levels of tilt travel passed")
func checkTilt() {
  let travel = TiltStrength.standard.travel(tablet: false)
  func offset(_ orientation: TiltFilter.Orientation, _ x: Double, _ y: Double, _ z: Double,
              hz: Int = 60) -> CGPoint {
    var filter = TiltFilter()
    for i in 0...hz {
      let target = TiltFilter.target(x: x, y: y, z: z, orientation: orientation, travel: travel)
      _ = filter.advance(to: target, time: Double(i) / Double(hz))
    }
    return filter.offset
  }
  let right = offset(.portrait, 0, 0.18, 0)
  precondition(right.x < -10 && right.x >= -travel.width && right.y == 0)
  precondition(abs(right.x - offset(.portrait, 0, 0.18, 0, hz: 120).x) < 0.001)
  precondition(right == offset(.left, -0.18, 0, 0))
  precondition(right == offset(.right, 0.18, 0, 0))
  precondition(right == offset(.upsideDown, 0, -0.18, 0))
  precondition(offset(.portrait, 0.18, 0, 0).y < -5)
  precondition(offset(.portrait, 0, 0, -0.18).x > 8)
  precondition(offset(.portrait, 0.001, -0.002, 0) == .zero)
  precondition(TiltFilter.depth(0) == 1 && TiltFilter.depth(1) > TiltFilter.depth(-2))
  var filter = TiltFilter()
  _ = filter.advance(to: CGPoint(x: 14, y: 8), time: 0)
  for i in 1...40 {
    _ = filter.advance(to: .zero, time: Double(i) / 60)
  }
  precondition(hypot(filter.offset.x, filter.offset.y) < 0.01)
  for hz in [60, 120] {
    var tilt = TiltFilter()
    let shown = CGPoint(x: 12, y: -8)
    _ = tilt.advance(to: shown, time: 0)
    tilt.resume(from: shown)
    let target = CGPoint(x: -12, y: 8)
    let next = tilt.advance(to: target, time: 5)
    precondition(next.x > 8 && next.x < 12 && next.y < -5)
    for i in 1...hz { _ = tilt.advance(to: target, time: 5 + Double(i) / Double(hz)) }
    precondition(abs(tilt.offset.x + 12) < 0.001)
  }
  print("Tilt rotation, upright roll, depth, smoothing, dead zone and recentering passed")
}
checkTilt()

for scale: CGFloat in [2, 3] {
  for i in -320...320 {
    let x = TiltFilter.aligned(CGFloat(i) / 10, scale: scale) * scale
    precondition(abs(x - x.rounded()) < 1e-8)
  }
}
print("Pixel alignment on 2x and 3x displays passed")

precondition(Set(StitchTour.tours.keys) == Set(catalog.plants.map(\.sku)))
var passages = Set<String>()
for (sku, tour) in StitchTour.tours {
  var locations = [CGPoint]()
  for stop in StitchStop.allCases {
    let site = tour[stop]
    precondition(!locations.contains(site.center))
    locations.append(site.center)
    for lang in ["zh", "en", "it"] {
      guard let note = site.note[lang], !note.isEmpty else { fatalError("Missing tour copy for \(sku) \(lang)") }
      precondition(passages.insert(note).inserted)
    }
    for width: CGFloat in [208, 320, 394, 570, 740, 1060] {
      let size = CGSize(width: width, height: width / (sku == "ANA17" ? 0.75 : 0.97))
      let projected = StitchStudy.project(site.center, in: size)
      let shift = site.offset(in: size)
      let z = StitchSite.zoom
      precondition(StitchStudy.clamped(shift, in: size, scale: z) == shift)
      precondition(abs((projected.x - size.width / 2) * z + shift.width) < 0.01)
      precondition(abs((projected.y - size.height / 2) * z + shift.height) < 0.01)
    }
  }
}
precondition(passages.count == 153)
print("Stitch tour: 17 works, 51 centred views at 6 widths and 153 distinct passages passed")

precondition(Set(StitchStudy.studies.keys) == Set(catalog.plants.map(\.sku)))
for plant in catalog.plants {
  let study = StitchStudy.studies[plant.sku]!
  precondition(!plant.botanicalPhotos.isEmpty && !plant.palette.isEmpty)
  let ratio: CGFloat = plant.sku == "ANA17" ? 0.75 : 0.97
  for width in [CGFloat(208), 340, 570, 740] {
    let size = CGSize(width: width, height: width / ratio)
    let a = StitchStudy.project(study.motif, in: size)
    let b = StitchStudy.project(study.edge, in: size)
    precondition(hypot(a.x - b.x, a.y - b.y) > 35)
    for point in [study.motif, study.edge] {
      let projected = StitchStudy.project(point, in: size)
      precondition(CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20).contains(projected))
      for d in [-2000, 0, 2000] {
        let shift = StitchStudy.offset(center: point, in: size, drag: CGSize(width: d, height: -d))
        precondition(abs(shift.width) <= width * (StitchStudy.zoom - 1) / 2)
        precondition(abs(shift.height) <= size.height * (StitchStudy.zoom - 1) / 2)
        precondition(StitchStudy.clamped(shift, in: size) == shift)
        precondition(StitchStudy.clamped(shift, in: size, scale: 1) == .zero)
        for destination in [study.edge, study.motif, nil] as [CGPoint?] {
          let end = destination.map { StitchStudy.offset(center: $0, in: size) } ?? .zero
          for step in 0...12 {
            let t = CGFloat(step) / 12
            let scale = destination == nil ? StitchStudy.zoom * (1 - t) + t : StitchStudy.zoom
            let position = CGSize(width: shift.width * (1 - t) + end.width * t,
                                  height: shift.height * (1 - t) + end.height * t)
            let bounded = StitchStudy.clamped(position, in: size, scale: scale)
            precondition(abs(position.width - bounded.width) < 0.001)
            precondition(abs(position.height - bounded.height) < 0.001)
          }
        }
      }
    }
    precondition(StitchStudy.split(-10, width: width) == 0)
    precondition(StitchStudy.split(width / 2, width: width) == 0.5)
    precondition(StitchStudy.split(width + 10, width: width) == 1)
  }
}
print("17 embroidery studies, 34 focus points, 94 references, pan limits and reveal endpoints passed")

for fps in [60, 120] {
  let frames = Int(StudioPose.duration * Double(fps))
  var previous = 0.0
  for i in 0...frames {
    let phase = Double(i) / Double(frames)
    let p = StudioPose.ease(phase)
    precondition(p >= previous && p - previous < 0.025)
    precondition(abs(p + StudioPose.ease(1 - phase) - 1) < 1e-10)
    precondition(StudioPose.angle(p) > 0 && StudioPose.angle(p) < .pi / 2)
    previous = p
  }
  precondition(previous == 1)
}
print("Calendar corner, monotonic travel and reverse path at 60/120 Hz passed")

precondition(Set(GardenLeaf.arrangements.keys) == Set(catalog.plants.map(\.sku)))
for plant in catalog.plants {
  let group = GardenLeaf.arrangements[plant.sku]!
  precondition(group.count == plant.leafCount && GardenLeaf.group(for: plant).count == group.count)
  precondition(group.last!.width == group.map(\.width).max() || plant.sku == "BEB13")
  precondition(group.contains { $0.x < 0 } && group.contains { $0.x > 0 })
}
// The first point on each original drawing marks the notch. Apply its
// baked-in tilt, reflection and card rotation before checking the facing.
let notches: [String: (Double, Double, Double)] = [
  "BEB05": (65,45,-8), "BEB07": (56,48,-6), "BEB08": (49,55,-11),
  "ANA09": (80,53,10), "BEC10": (51,42,7), "BEB12": (54,46,10),
  "BEB13": (61,49,-10), "ANA17": (86,29,14)
]
for plant in catalog.plants where plant.leafCount == 2 {
  let group = GardenLeaf.group(for: plant)
  let leaf = group.min { $0.width < $1.width }!
  let (x,y,tilt) = notches[plant.sku]!
  let direction = atan2(x - 80, 100 - y) + tilt * .pi / 180
  let bearing = (leaf.mirrored ? -direction : direction) + leaf.angle * .pi / 180
  precondition(leaf.x * sin(bearing) < 0 && cos(bearing) > 0, plant.sku)
}
print("All 17 Garden compositions match the catalogue")
for plant in catalog.plants {
  for language in ["zh", "en", "it"] {
    for tall in [false, true] {
      var draft = FlowerDraft(plant: plant, language: language, tall: tall, back: true)
      precondition(!draft.decorated)
      precondition(draft.collection == .paper && draft.height == 576)
      draft.collection = .flat
      precondition(draft.valid && draft.message == plant.copy(language).flowerMessage)
      precondition(draft.height * FlowerDraft.scale == (tall ? 3840 : 2700))
      precondition(360 * FlowerDraft.scale == 2160 && FlowerStyle.allCases.count == 5)
      draft.recipient = "  小禾  "
      draft.note = "  祝你\n每天都好  "
      for style in FlowerStyle.allCases {
        draft.style = style
        precondition(draft.cleanName == "小禾" && draft.cleanNote == "祝你\n每天都好")
      }
      let lastFlat = draft.style
      let designs = Set(FlowerStyle.allCases.map(\.rawValue))
      draft.collection = .textile
      for fabric in FabricStyle.allCases {
        draft.fabric = fabric
        precondition(draft.height * FlowerDraft.scale == 2160)
        precondition(draft.textileBlessing.replacingOccurrences(of: "\n", with: "") == draft.copy.flowerMessage)
        precondition(!designs.contains(draft.designID) && draft.designID == fabric.rawValue)
        precondition(draft.valid && draft.back && draft.tall == tall)
        precondition(draft.cleanName == "小禾" && draft.cleanNote == "祝你\n每天都好")
      }
      precondition(draft.desk == .loom)
      draft.desk = .plain
      draft.collection = .paper
      precondition(draft.desk == .cotton && draft.height * FlowerDraft.scale == 3456)
      draft.desk = .loom
      draft.collection = .textile
      precondition(draft.desk == .plain)
      draft.collection = .paper
      precondition(draft.desk == .loom)
      for paper in PaperStyle.allCases {
        draft.paper = paper
        let previous = draft.trims
        draft.decorated = false
        draft.back.toggle()
        draft.tall.toggle()
        precondition(previous[paper] == draft.trim)
        draft.decorated = true
        draft.back.toggle()
        draft.tall.toggle()
        draft.shuffleTrim()
        precondition(previous[paper]?.upper != draft.trim.upper)
        for other in PaperStyle.allCases where other != paper {
          precondition(previous[other] == draft.trims[other])
        }
        precondition(draft.paperBlessing.replacingOccurrences(of: "\n", with: "") == draft.copy.flowerMessage)
        if paper == .specimen || language != "zh" {
          precondition(draft.paperBlessing == draft.copy.flowerMessage)
        }
        precondition(draft.designID == "paper-" + paper.rawValue && draft.valid)
        precondition(draft.cleanName == "小禾" && draft.cleanNote == "祝你\n每天都好")
      }
      draft.collection = .flat
      precondition(draft.style == lastFlat && draft.designID == lastFlat.rawValue)
      draft.language = language == "en" ? "it" : "en"
      precondition(draft.cleanName == "小禾" && draft.cleanNote == "祝你\n每天都好")
      draft.note = String(repeating: "叶", count: FlowerDraft.limit)
      precondition(draft.valid)
      draft.note?.append("🌱")
      precondition(!draft.valid)
      draft.note = "一\n二\n三\n四\n五"
      precondition(!draft.valid)
      draft.note = "  "
      precondition(!draft.valid)
      draft.back = false
      precondition(draft.valid)
      draft.back = true
      draft.note = nil
      precondition(draft.valid && draft.message == draft.copy.flowerMessage)
      draft.recipient = String(repeating: "A", count: FlowerDraft.nameLimit + 1)
      precondition(!draft.valid)
    }
  }
}
print("Flower cards, localised defaults, draft preservation, reset and export limits passed")

do {
  var count = 0
  let formats: [(CardCollection, Bool, CGFloat)] = [
    (.paper, false, 576), (.textile, false, 360), (.flat, false, 450), (.flat, true, 640)
  ]
  for plant in catalog.plants {
    for language in ["zh", "en", "it"] {
      for (style, tall, h) in formats {
        var card = FlowerDraft(plant: plant, language: "zh", tall: tall)
        card.collection = style
        card.decorated = true
        card.instagram = true
        card.desk = .loom
        let single = GiftRequest(card)
        precondition(single.layout == .front && single.language == "zh")
        card.back = true
        precondition(GiftRequest(card).layout == .note)
        var names = Set<String>()
        for layout in GiftRequest.Layout.allCases {
          let gift = GiftRequest(layout, language)
          let size = gift.size(card)
          let width: CGFloat = layout == .horizontal ? 816 : (layout == .vertical ? 432 : 360)
          let height: CGFloat = layout == .horizontal ? h + 72 : (layout == .vertical ? h * 2 + 96 : h)
          if layout.video {
            precondition(size == CGSize(width: 1080, height: layout == .squareVideo ? 1080 : 1920))
          } else {
            precondition(size == CGSize(width: width, height: height))
          }
          precondition(gift.accepts(card))
          precondition(gift.face(card, back: true).message == plant.copy(language).flowerMessage)
          var custom = card
          custom.recipient = "Ada"
          custom.note = "谢谢你，\nAmica mia."
          let front = gift.face(custom, back: false)
          let note = gift.face(custom, back: true)
          precondition(gift.accepts(custom) && !front.back && note.back && note.language == language)
          precondition(note.trim == custom.trim && front.trim == note.trim && note.decorated)
          precondition(note.code && note.instagram && front.desk == custom.desk)
          precondition(note.recipient == custom.recipient && note.message == custom.note && custom.language == "zh")
          let filename = gift.filename(custom)
          precondition(names.insert(filename).inserted && filename.contains(plant.sku) && !filename.contains("Ada"))
          for invalid in ["  ", String(repeating: "叶", count: 91), "1\n2\n3\n4\n5"] {
            custom.back = false
            custom.note = invalid
            precondition(gift.accepts(custom) == (layout == .front))
          }
          custom.note = nil
          custom.recipient = String(repeating: "A", count: FlowerDraft.nameLimit + 1)
          precondition(gift.accepts(custom) == (layout == .front))
          count += 1
        }
      }
    }
  }
  precondition(count == 1428)
  print("Gift card layouts, languages, personal text, file names and validation passed", count)
}

for hz in [60, 120] {
  var last: [CGFloat] = [0, 0, 0, 0]
  for i in 0...Int(ceil(Double(hz) * StitchProgress.duration)) {
    let v = StitchProgress(CGFloat(i) / CGFloat(hz) / StitchProgress.duration)
    let values = [v.outer, v.inner, v.upper, v.lower]
    if i == 0 { precondition(values == last) }
    for n in values.indices {
      precondition(values[n] >= last[n] && values[n] <= 1 && values[n] - last[n] < 0.05)
    }
    precondition(v.outer >= v.inner)
    last = values
  }
  precondition(last.allSatisfy { $0 == 1 })
}
print("Paper stitch timing passed at simulated 60 and 120 Hz")

for plant in catalog.plants {
  var mix = PlantArrangement(plant)
  precondition(mix.leaves.count == plant.leafCount)
  for n in [2,3,2,3] {
    mix.resize(n)
    mix.black.toggle()
    mix.leaves[1] = catalog.plants[0].sku
    mix.leaves.swapAt(0,1)
    precondition(mix.leaves.count == n && mix.pot.contains("-2-") == (n == 2))
    let blob = try JSONEncoder().encode([mix])
    precondition(PlantArrangement.saved(blob, plants: catalog.plants) == [mix])
    precondition(PlantArrangement.saved(blob, plants: []).isEmpty)
  }
}
// A legacy save keeps its key even though all backgrounds now use the
// natural pot photo. Swapping two photos of one SKU must survive a relaunch.
do {
  var checked = Set<String>()
  for plant in catalog.plants {
    let count = plant.leafCount
    let expected = count == 2 ? [1, 2] : [1, 3, 2]
    let original = PlantArrangement(plant)
    precondition(original.photoIndices == expected)
    for legacy in 0...2 {
      let blob = try JSONSerialization.data(withJSONObject: [
        ["leaves": original.leaves, "black": original.black, "backdrop": legacy]
      ])
      let loaded = PlantArrangement.saved(blob, plants: catalog.plants)
      precondition(loaded.count == 1 && loaded[0].photoIndices == expected)
      precondition(loaded[0].id == String(original.id.dropLast()) + String(legacy))
      precondition(loaded[0].pot == original.pot)
    }
    var history = ArrangementHistory(original)
    history.exchange(0, 1)
    let moved = history.current
    precondition(moved.id != original.id && moved.photoIndices[1] == 1)
    let saved = try JSONEncoder().encode([moved])
    precondition(PlantArrangement.saved(saved, plants: catalog.plants) == [moved])
    history.undo()
    precondition(history.current == original)
    history.redo()
    precondition(history.current == moved)
    for i in 1...count {
      var mix = original
      mix.resize(3)
      mix.choose(plant.sku, photo: i, at: 2)
      checked.insert(mix.textures[2])
      precondition(mix.textures[2] == "mix/\(plant.sku)-\(i)")
      var edit = ArrangementHistory(mix)
      edit.resize(2)
      edit.resize(3)
      precondition(edit.current == mix)
    }
  }
  precondition(checked.count == 43)
  precondition(catalog.plants.count == 17 && catalog.plants.flatMap(\.singles).count == 43)
  let queen = catalog.plants.first { $0.sku == "ANA17" }!
  let frame = CGSize(width: 660, height: 880)
  let pair = PlantArrangement(queen)
  precondition(pair.placement(0, in: frame).layer > pair.placement(1, in: frame).layer)
  for photo in 1...2 {
    let crop = PlantArrangement.uprightCrop(queen.sku, photo: photo)!
    precondition(crop.degrees == (photo == 1 ? 35.35 : -35.60))
    precondition(crop.bounds.height > 3.8 * crop.bounds.width)
    for count in 2...3 {
      for slot in 0..<count {
        var draft = PlantArrangement(catalog.plants[0])
        draft.resize(count)
        precondition(draft.placement(slot, in: frame).degrees == [21, -19, 4][slot])
        draft.choose(queen.sku, photo: photo, at: slot)
        let before = draft.placement(slot, in: frame)
        precondition(before.frame.height == (photo == 1 ? 745 : 510))
        precondition(before.degrees == [12.4, -10.8, 4][slot])
        let pin = draft.magnet(slot, in: frame)
        let half = before.frame.height * 0.5
        let radians = before.degrees * .pi / 180
        let tip = CGPoint(x: pin.x + before.offset.width - half * sin(radians),
                          y: pin.y + before.offset.height + half * cos(radians))
        precondition(tip.y < 840 && pin.y + before.offset.height > half)
        if slot == 0 && photo == 1 { precondition(hypot(tip.x - 170, tip.y - 810) < 4) }
        if slot == 1 && photo == 2 { precondition(hypot(tip.x - 469, tip.y - 647) < 4) }
        let next = (slot + 1) % count
        draft.swapPhotos(slot, next)
        let saved = try JSONEncoder().encode([draft])
        let loaded = PlantArrangement.saved(saved, plants: catalog.plants)[0]
        precondition(loaded.placement(next, in: frame).frame == before.frame)
        precondition(loaded.photoIndices[next] == photo)
      }
    }
  }
  print("17 designs, ANA17 reference tips, angles, layers and stable sizes after swaps and saves passed")
  print("43 individual photos, legacy backgrounds, saved IDs, swaps and restoration passed")
}

print("Arrangement slots, planter matching, save and restore passed")

for plant in catalog.plants {
  var mix = PlantArrangement(plant)
  let original = mix
  var edits = ArrangementHistory(mix)
  edits.record(mix)
  precondition(!edits.canUndo)
  for n in [2,3] {
    mix.resize(n)
    for size in [CGSize(width: 156, height: 208), CGSize(width: 480, height: 640)] {
      for i in mix.leaves.indices {
        precondition(mix.target(at: mix.magnet(i, in: size), in: size) == i)
      }
      precondition(mix.target(at: .zero, in: size) == nil)
    }
  }
  mix.black.toggle()
  edits.record(mix)
  edits.undo()
  precondition(edits.current == original && edits.canRedo)
  edits.redo()
  precondition(edits.current == mix)
  edits.undo()
  mix.backdrop = 2
  edits.record(mix)
  precondition(!edits.canRedo && edits.current.backdrop == 2)
}
print("Leaf drop zones, undo, redo and branching passed")

for plant in catalog.plants {
  for n in 2...3 {
    var mix = PlantArrangement(plant)
    mix.resize(n)
    mix.backdrop = 2
    for i in mix.leaves.indices {
      let before = mix
      mix.suggest(keeping: i, from: catalog.plants)
      precondition(mix.leaves[i] == before.leaves[i] && Set(mix.leaves).count == n)
      precondition(mix.black == before.black && mix.backdrop == before.backdrop)
      let size = CGSize(width: 300, height: 400)
      let a = mix.magnet(i, in: size)
      let j = (i + 1) % n
      let b = mix.magnet(j, in: size)
      let mid = CGPoint(x: a.x * 0.49 + b.x * 0.51, y: a.y * 0.49 + b.y * 0.51)
      precondition(mix.target(at: mid, in: size, previous: i) == i)
      precondition(mix.target(at: b, in: size, previous: i) == j)
      precondition(mix.target(at: .zero, in: size, previous: j) == nil)
    }
  }
}
print("Stable drop boundaries and single-leaf remix passed")

for plant in catalog.plants {
  var mix = PlantArrangement(plant)
  mix.leaves = ["BEB12","CAB14","ANA15"]
  var editor = ArrangementHistory(mix)
  editor.togglePin(2)
  editor.resize(2)
  precondition(editor.pins.isEmpty)
  editor.exchange(0,1)
  precondition(editor.tokens == [1,0,2])
  editor.undo()
  precondition(editor.tokens == [0,1,2])
  editor.redo()
  editor.resize(3)
  precondition(editor.current.leaves == ["CAB14","BEB12","ANA15"] && editor.pins == [2])
  var remix = editor.current
  remix.suggest(keeping: 0, from: catalog.plants, pinned: editor.pins)
  precondition(remix.leaves[0] == "CAB14" && remix.leaves[2] == "ANA15" && remix.leaves[1] != "BEB12")
  editor.record(remix)
  editor.restore(mix)
  precondition(editor.pins.isEmpty)
  editor.undo()
  precondition(editor.pins == [2] && editor.current == remix)
}
  for plant in catalog.plants {
    let source = Set(plant.palette.map(\.rgb))
    for count in [2,3] {
      var candidate = PlantArrangement(plant)
      candidate.resize(count)
      candidate.backdrop = 1
      let old = candidate
      candidate.suggest(keeping: 0, from: catalog.plants, matching: true)
      let scores = catalog.plants.filter { $0.sku != plant.sku }.map { source.intersection($0.palette.map(\.rgb)).count }.sorted(by: >)
      precondition(candidate.black == old.black && candidate.backdrop == old.backdrop)
      precondition(candidate.leaves[0] == plant.sku && Set(candidate.leaves).count == count)
      for i in 1..<count {
        let picked = catalog.plants.first { $0.sku == candidate.leaves[i] }!
        precondition(source.intersection(picked.palette.map(\.rgb)).count == scores[i-1])
      }
      var contrasting = old
      contrasting.suggest(keeping: 0, from: catalog.plants, contrast: true)
      let best = catalog.plants.filter { $0.sku != plant.sku }.map { PlantArrangement.contrastScore(plant,$0) }.sorted(by: >)
      for i in 1..<count {
        let picked = catalog.plants.first { $0.sku == contrasting.leaves[i] }!
        precondition(PlantArrangement.contrastScore(plant,picked) == best[i-1])
      }
      let locked = contrasting.leaves[1]
      contrasting.suggest(keeping: 0, from: catalog.plants, pinned: [1], contrast: true)
      precondition(contrasting.leaves[0] == plant.sku && contrasting.leaves[1] == locked)
      let pinned = candidate.leaves[1]
      candidate.suggest(keeping: 0, from: catalog.plants, pinned: [1], matching: true)
      precondition(candidate.leaves[1] == pinned)
      precondition(candidate.leaves[0] == plant.sku)
    }
  }
  print("Palette matching for all plants passed")
  print("Middle leaf, pinning and swap identity checks passed")

for (index, plant) in catalog.plants.enumerated() {
  var item = PlantArrangement(plant)
  for count in [2,3] {
    item.resize(count)
    let selection = (0..<count).map { catalog.plants[(index + $0) % catalog.plants.count] }
    item.leaves = selection.map(\.sku)
    var alternate = item
    alternate.black.toggle()
    let list = item.promoted(in: [alternate,item,item])
    precondition(list == [item, alternate])
    let data = try JSONEncoder().encode(list)
    precondition(PlantArrangement.saved(data,plants: catalog.plants) == list)
    for lang in ["zh","en","it"] {
      let lines = item.checklist(plants: catalog.plants, language: lang).split(separator: "\n")
      let name = PlantArrangement.cleanTitle("  窗边  的花园 \n ")
      precondition(name == "窗边 的花园")
      let encoded = try JSONEncoder().encode([item.id:name])
      let titles = PlantArrangement.titles(encoded)
      precondition(titles[item.id] == name && titles[alternate.id] == nil)
      let named = item.checklist(plants:catalog.plants,language:lang,title:name).split(separator:"\n")
      precondition(named.first == "Tatata · 窗边 的花园" && named.dropFirst() == lines.dropFirst())
      precondition(lines.count == count + 2)
      for (row,slot) in (count == 3 ? [0,2,1] : [0,1]).enumerated() {
        precondition(lines[row+2].hasSuffix(item.leaves[slot]))
        precondition(lines[row+2].contains(selection[slot].copy(lang).name))
      }
    }
  }
}
print("Saved order, deduplication and trilingual arrangement lists passed")

precondition(PlantArrangement.cleanTitle("  \n ").isEmpty)
precondition(PlantArrangement.cleanTitle(String(repeating:"叶",count:25)).count == 24)
precondition(PlantArrangement.titles(Data()).isEmpty)
print("Arrangement titles passed")

do {
  var picked = ArrangementSelection()
  var pair = PlantArrangement(catalog.plants[0])
  pair.resize(2)
  var triple = pair
  triple.resize(3)
  var dark = pair
  dark.black.toggle()
  var moss = pair
  moss.backdrop = 1
  picked.toggle(triple)
  precondition(!picked.canCompare)
  picked.toggle(pair)
  precondition(picked.canCompare && picked.items == [triple,pair])
  picked.toggle(dark)
  picked.toggle(moss)
  precondition(picked.canCompare && picked.items == [triple,pair,dark])
  picked.toggle(pair)
  picked.toggle(moss)
  precondition(picked.items == [triple,dark,moss])
  picked.swap(triple,moss)
  precondition(picked.items == [moss,dark,triple])
  picked.swap(dark,pair)
  precondition(picked.items == [moss,dark,triple])
  picked.swap(triple,moss)
  picked.replace(dark,with:pair)
  precondition(picked.items == [triple,pair,moss])
  picked.replace(pair,with:moss)
  precondition(picked.items == [triple,pair,moss])
  picked.replace(pair,with:dark)
  picked.toggle(moss)
  picked.toggle(triple)
  precondition(!picked.canCompare && picked.items == [dark])
  picked.toggle(dark)
  precondition(picked.items.isEmpty)
  print("Gallery selection, order, replacement and limit passed")
}

do {
  for frame in 0...180 {
    let time = Double(frame)/120
    let centre = Arrival(time,0,fixedCentre:true)
    precondition(centre.rise == 0 && centre.scale == 1)
    precondition(Arrival(time,1,fixedCentre:true).spread == Arrival(time,1).spread)
  }
  for flight in [0.42,0.56] {
    let start = Arrival.photoStart(flight:flight)
    precondition(Arrival(start+flight-0.1,1,fixedCentre:true).opacity > 0)
    precondition(Arrival(start+flight-0.02,2,fixedCentre:true).opacity > 0)
  }
  let start = Arrival.photoStart(flight:PhotoTravel.returnDuration)
  precondition(Arrival(start+0.19,1).opacity == 0 && Arrival(start+0.22,1).opacity > 0)
  precondition(Arrival(start+0.32,2).opacity == 0 && Arrival(start+0.36,2).opacity > 0)
  precondition(Arrival(0.14,0).rise > 0 && Arrival(0.14,0).scale < 1)
  precondition(Arrival.scrub(0) == 0 && Arrival.scrub(0.5) < Arrival.scrub(1))
  print("Return handoff and gesture timing passed")
}

do {
  var mix = PlantArrangement(catalog.plants[0])
  mix.leaves[1] = catalog.plants[1].sku
  let other = PlantArrangement(catalog.plants[2])
  let items = [other,mix]
  func results(_ query:String) -> [PlantArrangement] {
    PlantArrangement.matching(items,query:query,titles:[mix.id:"Caffè 窗边"],plants:catalog.plants)
  }
  precondition(results("  ") == items && results("窗边") == [mix])
  precondition(results("CAFFE " + catalog.plants[1].sku.lowercased()) == [mix])
  precondition(results("窗边 " + catalog.plants[2].sku).isEmpty)
  for lang in ["zh","en","it"] {
    precondition(results(catalog.plants[1].copy(lang).name).contains(mix))
  }
  print("Saved arrangement search, cross-leaf terms, language and ordering passed")
}

do {
  let a = PlantArrangement(catalog.plants[0])
  let b = PlantArrangement(catalog.plants[1])
  var c = a
  c.black.toggle()
  let items = [b,c,a]
  let titles = [a.id:"Studio 2", b.id:"Studio 10"]
  precondition(PlantArrangement.SortOrder.saved.arrange(items,titles:titles) == items)
  precondition(PlantArrangement.SortOrder.title.arrange(items,titles:titles) == [a,b,c])
  precondition(PlantArrangement.SortOrder.code.arrange(items,titles:titles).filter { $0.leaves == a.leaves } == [c,a])
  precondition(PlantArrangement.SortOrder.title.arrange(items,titles:[:]) == items)
  print("Original, natural title and stable leaf code ordering passed")
}

let art = catalog.plants.flatMap { [$0.photo(false), $0.foliage] + $0.singles }
precondition(Set(art).count == 77)
precondition(photos.count == 94)
let plates = catalog.plants.map(\.comparisonImage)
precondition(Set(plates).count == 17)
for path in art + photos.sorted() + plates {
  let key = path.replacingOccurrences(of: "/", with: "_").dropLast(4)
  for (suffix, height) in [(".jpg",1920),("-small.jpg",880)] {
    let url = root.appendingPathComponent(String(key) + suffix)
    let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    precondition(image.width == height * 3 / 4 && image.height == height)
  }
  let tiles = PhotoTiles(root.appendingPathComponent(String(key) + ".tiles"))!
  let expected = key.hasPrefix("plants_") ? 5334 : key.hasPrefix("foliage-") && key.split(separator: "-").count == 3 ? 8000 : 12000
  precondition(tiles.levels.last?.height == expected)
  if plates.contains(path) {
    precondition(tiles.levels.map(\.height) == [3000, 6000, 12000])
    let embroidery = PhotoTiles(root.appendingPathComponent("foliage-" + key.suffix(5) + ".tiles"))!
    for (a, b) in zip(embroidery.levels, tiles.levels) {
      for width in [249.0, 375, 640, 1024] {
        let frame = CGRect(x: 0, y: 0, width: width, height: width / (path.contains("ANA17") ? 0.75 : 0.97))
        let image = CGRect(x: 0, y: frame.midY - width * 2 / 3, width: width, height: width * 4 / 3)
        let anchor = CGPoint(x: width * 0.39, y: frame.height * 0.61)
        let center = CGPoint(x: frame.midX, y: frame.midY)
        for z in [2.45, 5, 9.75, 20] {
          let shift = StitchStudy.anchored(in: frame.size, from: anchor, to: center,
                                            shift: .zero, scale: 1, target: z)
          let reverse = StitchStudy.anchored(in: frame.size, from: center, to: anchor,
                                             shift: shift, scale: z, target: 1)
          precondition(reverse == .zero)
          let viewport = CGRect(x: frame.midX - (width/2 + shift.width)/z,
                                y: frame.midY - (frame.height/2 + shift.height)/z,
                                width: width/z, height: frame.height/z)
          precondition(abs(viewport.midX - anchor.x) < 1e-8 && abs(viewport.midY - anchor.y) < 1e-8)
          precondition(a.visible(in: image, viewport: viewport) == b.visible(in: image, viewport: viewport))
        }
      }
    }
  }
  for level in tiles.levels {
    let rect = CGRect(x: 0, y: 0, width: level.width, height: level.height)
    let cells = level.visible(in: rect, viewport: rect)
    precondition(cells.count == level.rows * level.columns)
    // A sub-tile pan needs no layer updates. Crossing a boundary and
    // reversing must recover exactly the previous set of source pixels.
    let first = CGRect(x: 0, y: 0, width: level.side, height: level.side)
    let inside = first.insetBy(dx: 4, dy: 4)
    let original = level.window(in: rect, viewport: first)
    precondition(original.count == 1 && original == level.window(in: rect, viewport: inside))
    for delta in [1, level.side / 2, level.side, level.side / 2, 0] {
      let moved = first.offsetBy(dx: CGFloat(delta), dy: CGFloat(delta))
      let window = level.window(in: rect, viewport: moved)
      let matching = cells.filter { !$0.value.intersection(moved).isEmpty }
      precondition(window.count == matching.count)
      precondition(level.frames(in: rect, window: window) == matching)
    }
    let corner = CGRect(x: rect.maxX-1, y: rect.maxY-1, width: 10, height: 10)
    precondition(level.visible(in: rect, viewport: corner).count == 1)
    precondition(level.visible(in: rect, viewport: rect.offsetBy(dx: rect.width, dy: 0)).isEmpty)
    var decoded = 0
    for (i, cell) in cells where tiles.offsets[i] != tiles.offsets[i+1] {
      autoreleasepool {
        let src = CGImageSourceCreateWithData(tiles.jpeg(i) as CFData, nil)!
        let image = CGImageSourceCreateImageAtIndex(src, 0,
          [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)!
        precondition(image.width == Int(cell.width) && image.height == Int(cell.height))
      }
      decoded += 1
    }
    precondition(decoded > 0)
  }
}
print("All 188 photo pyramids and both preview sizes verified")

// The size chart must never fit the two specimens independently.
func checkMaterials() {
  let leaves = catalog.plants.flatMap { LeafMeasure.leaves($0.sku) }
  let samples = ThreadSample.all
  precondition(leaves.count == 43 && Set(leaves.map(\.id)).count == 43)
  precondition(samples.count == 85 && Set(samples.map(\.id)).count == 85)
  precondition(catalog.plants.filter(\.hasManualSize).count == 10)
  for p in catalog.plants {
    let study = ThreadSample.samples(p.sku)
    precondition(study.count == 5 && Set(study.map(\.hex)).count == 5)
    precondition(LeafMeasure.leaves(p.sku).count == p.leafCount)
    for s in study {
      precondition(p.singles.contains(s.path) && PlantArrangement(p).photoIndices.contains(s.photo))
      precondition(s.site.name.count == 3 && ["zh","en","it"].allSatisfy { s.site.name[$0]?.isEmpty == false })
      let adjacent = s.nearest
      precondition(adjacent.count == 3 && Set(adjacent.map(\.sku)).count == 3)
      precondition(adjacent.allSatisfy { $0.sku != s.sku })
      for zoom: CGFloat in [5.8, 10] {
        let inset = 0.5/zoom
        precondition((inset...1-inset).contains(s.centre.x) && (inset...1-inset).contains(s.centre.y))
      }
    }
  }
  precondition(LeafMeasure.largest("CAB01").size.height == 114)
  let long = LeafMeasure.leaves("ANA17")
  precondition((205...207).contains(long[0].size.height) && (163...165).contains(long[1].size.height))
  precondition(leaves.filter { $0.correction != 1 } == [long[0]])
  for a in leaves {
    precondition(a.size.width > 30 && a.size.height > 70)
    for b in leaves {
      for width: CGFloat in [112,156,228,281] {
        let cell = CGSize(width: width, height: width*1.35)
        let factor = LeafMeasure.fit([a,b], in: cell)
        precondition(factor > 0 && factor == LeafMeasure.fit([b,a], in: cell))
        for leaf in [a,b] {
          precondition(leaf.drawing.width * factor <= cell.width + 0.001)
          precondition(leaf.drawing.height * factor <= cell.height + 0.001)
        }
      }
    }
  }
  print("Materials 85 photo samples, 43 upright silhouettes, 1849 ordered pairs at four widths")
}
checkMaterials()
