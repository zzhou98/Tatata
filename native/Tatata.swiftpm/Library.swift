import CoreGraphics
import Foundation

typealias Translation = [String: String]
struct Message: Decodable {
  let name, symbolism, introduction, flowerMessage, dedication, designStory, fieldNote: String
}
// Photo numbers are the original album suffixes, not positions. Each photo
// observation describes the pictured reference, not a cultivar diagnosis.
struct BotanicalGuide {
  struct Note {
    let photo: String
    let body: Translation
  }
  let notes: [Note]
  let reference: String?
  let species: Bool

  func photoIndex(_ tab: Int, for plant: Plant) -> Int? {
    guard notes.indices.contains(tab) else { return nil }
    let path = "plants/" + plant.sku + "-" + notes[tab].photo + ".jpg"
    return plant.botanicalPhotos.firstIndex { $0.path == path }
  }

  private static func note(_ number: String, _ zh: String, _ en: String, _ it: String) -> Note {
    Note(photo: number, body: ["zh": zh, "en": en, "it": it])
  }
  private init(_ shape: Note, _ pattern: Note, _ habit: Note, _ link: String? = nil, species: Bool = false) {
    notes = [shape, pattern, habit]
    reference = link
    self.species = species
  }
  private static let wisconsin = "https://hort.extension.wisc.edu/articles/caladiums/"
  private static let florida = "https://gardeningsolutions.ifas.ufl.edu/plants/ornamentals/caladiums/"
  static let guides: [String: Self] = [
    "CAB01": Self(
      note("03", "从两片圆肩之间的凹口往下看，两侧先向外鼓，到了下半段才一起收向叶尖。",
           "Below the notch, both shoulders curve out before the lower half narrows to a point.",
           "Sotto l’incavo, i due lobi si allargano. Solo nella metà inferiore i margini convergono verso la punta."),
      note("04", "红斑跨过了绿与奶白的分界。靠近叶心的几笔拉得很长，越往外越像细碎的飞点。",
           "Red marks cross the green and cream boundary. Long strokes near the centre break into flecks farther out.",
           "Le macchie rosse attraversano il confine fra verde e crema. I tratti lunghi al centro diventano puntini verso il bordo."),
      note("01", "彩叶芋的长叶柄直接从地下块茎抽出。照片里托起两片叶子的细长部分，各属于一片叶。",
           "Caladium leaf stalks rise straight from an underground tuber. Each slender stalk in the photo carries its own blade.",
           "I piccioli del Caladium spuntano da un tubero sotterraneo. Nella foto ciascun picciolo sostiene una sola lamina."), wisconsin),
    "CAB02": Self(
      note("02", "上方两个圆叶耳之间留着一道窄缝。沿外缘往下走，最宽处在叶片的上半部。",
           "A narrow cleft divides two round lobes. The blade is broadest in its upper half.",
           "Una stretta fessura separa i due lobi arrotondati. La lamina è più larga nella metà superiore."),
      note("03", "把相邻两片叶放在一起看，粉色粗脉像伞骨一样向外撑开，末端却都止在细绿边以内。",
           "On neighbouring leaves, bold pink veins spread like umbrella ribs, ending just inside a narrow green rim.",
           "Sulle foglie vicine le nervature rosa si aprono a raggiera e si fermano appena prima del sottile bordo verde."),
      note("04", "园艺彩叶芋常分宽心叶和狭长叶两类。宽心叶型的叶柄通常更长，叶片能在不同高度展开。",
           "Broad, heart-shaped caladiums generally have longer stalks than narrow, strap-leaved forms. Their blades spread at different heights.",
           "I Caladium a foglia larga e cuoriforme hanno in genere piccioli più lunghi di quelli a foglia stretta. Le lamine si aprono a diverse altezze."), wisconsin),
    "CAC03": Self(
      note("01", "心形叶的下半部拉出一个细尖。对照后方的小叶，看看同样的轮廓怎样随大小改变。",
           "The lower half of the heart tapers to a fine tip. Compare its outline with the smaller leaf behind it.",
           "La parte inferiore del cuore si assottiglia in una punta fine. Confronta il profilo con la foglia più piccola dietro."),
      note("03", "绿色主脉在白底上分成细线。两根粗脉之间还能看见更细的横线，把白色分成小格。",
           "Look between two dark green veins. Fine cross veins divide the white ground into tiny compartments.",
           "Fra due nervature verde scuro, le venature trasversali suddividono il fondo bianco in piccole celle."),
      note("07", "彩叶芋偶尔也开花。短短的肉穗花序外包着一片佛焰苞，与照片里高高展开的白叶是两种结构。",
           "Caladiums sometimes flower. A spathe wraps around a short flower spike, quite distinct from these upright white leaves.",
           "Anche il Caladium può fiorire. Una spata avvolge un breve spadice, ben diverso dalle foglie bianche della foto."), wisconsin),
    "ALA04": Self(
      note("04", "叶缘在侧脉之间深深凹入，留下向外伸出的尖角。沿着中脉看，整片叶仍有清楚的箭头方向。",
           "Deep cuts between side veins leave pointed lobes. Follow the midrib to see the arrow shape of the whole blade.",
           "Le profonde incisioni fra le nervature lasciano lobi appuntiti. Segui la costa centrale per ritrovare il profilo a freccia."),
      note("02", "粉色有时铺满一侧，有时只沿着深色叶缘留下一条窄带。斑块的边界与叶片的外轮廓并不重合。",
           "Pink fills one side of some blades and traces a narrow strip on others. Its boundary cuts across the outline of the leaf.",
           "Il rosa copre un lato di alcune foglie e disegna una striscia sottile su altre. Le chiazze hanno un contorno tutto loro."),
      note("01", "海芋属是多年生草本。叶柄把叶片高高托起，开花时，细小的花密集生在佛焰苞包围的肉穗花序上。",
           "Alocasias are perennial herbs. Stalks hold the leaves aloft. At flowering, tiny flowers crowd a spike inside a hooded spathe.",
           "Le Alocasia sono erbacee perenni. I piccioli sollevano le foglie. In fioritura, minuscoli fiori rivestono lo spadice avvolto da una spata.")),
    "BEB05": Self(
      note("02", "叶尖向左下方伸出，叶基偏向右侧。想象沿中脉对折，两边的叶缘很难叠在一起。",
           "The tip points down and left, the base sits to the right. Fold it along the midrib in your mind and the margins barely match.",
           "La punta va in basso a sinistra, la base è spostata a destra. Piegando idealmente la foglia lungo la costa, i bordi non coincidono."),
      note("04", "深色放射纹越靠近外圈越细。两道纹路之间是浅色的楔形，宽窄交替，像烟花散开的空隙。",
           "Dark rays narrow near the rim. Pale wedges of different widths fill the gaps like spaces in a firework.",
           "I raggi scuri si assottigliano al bordo. Fra loro restano spicchi chiari di diversa ampiezza, come in un fuoco d’artificio."),
      note("05", "有些观叶秋海棠靠贴近地面横长的根茎扩展，叶柄从不同位置抽出。根茎是茎的一种。",
           "Some foliage begonias spread by a creeping stem called a rhizome. Leaf stalks emerge at intervals along it.",
           "Alcune begonie da foglia si espandono lungo un fusto strisciante, il rizoma. Da più punti del rizoma nascono i piccioli.")),
    "BEA06": Self(
      note("02", "一侧的叶肩宽圆，另一侧很快收窄，尖端向下垂。这样的偏斜轮廓很像一只展开的翅膀。",
           "One shoulder is round and broad, while the other narrows quickly towards a drooping tip. The outline resembles a wing.",
           "Una spalla è larga e tonda, l’altra si stringe presto verso la punta ricadente. Il profilo ricorda un’ala."),
      note("06", "看银白圆点经过叶面弯折处时的变化。正对镜头的近乎圆形，转到侧面便成了窄椭圆。",
           "Follow the white dots across a fold. Those facing you look round, while those seen at an angle become narrow ovals.",
           "Segui i punti bianchi lungo una piega. Visti di fronte sono rotondi, di scorcio diventano ovali sottili."),
      note("09", "鳟鱼秋海棠有直立的茎，叶片沿茎分层伸出。开花时，白色或淡粉色的小花成簇下垂。",
           "Begonia maculata has upright stems with leaves at several levels. Its white or pale pink flowers hang in clusters.",
           "La Begonia maculata ha fusti eretti e foglie a diverse altezze. I fiori bianchi o rosa pallido formano gruppi penduli."), species: true),
    "BEB07": Self(
      note("01", "较长的一侧叶缘绕出宽弧，另一侧转弯更急。叶尖偏离了两片叶肩的正中间。",
           "One margin sweeps in a long arc, the other turns more sharply. The tip sits off centre between the shoulders.",
           "Un margine disegna un arco ampio, l’altro curva più bruscamente. La punta è decentrata rispetto ai due lobi."),
      note("03", "叶心的粉色向外变浅，绿色从边缘反向伸入。两种颜色在交界处咬合成小锯齿。",
           "Pink fades outwards as green reaches in from the rim. Their boundary forms a row of tiny interlocking teeth.",
           "Il rosa sfuma verso l’esterno e il verde avanza dal bordo. Dove si incontrano si forma un piccolo zigzag."),
      note("02", "许多秋海棠原生于林下。仔细看这丛叶片，同一株上就有朝外伸展和被上层遮住的叶子。",
           "Many begonias grow beneath a forest canopy. Here some blades reach out into the open while others sit beneath a higher leaf.",
           "Molte begonie crescono nel sottobosco. Qui alcune foglie si protendono verso l’esterno, altre restano sotto quelle più alte.")),
    "BEB08": Self(
      note("03", "先沿叶尖往上找。叶缘有一连串很浅的起伏，到了叶基，一侧向内卷得更紧。",
           "Trace the shallow ripples from the tip back to the base. One side curls in more tightly than the other.",
           "Segui le lievi ondulazioni dalla punta alla base. Da un lato il margine si incurva più stretto verso l’interno."),
      note("01", "由内到外依次能看到酒红、浅色和绿色，最外沿又收回酒红。几圈色带的宽度各不相同。",
           "Burgundy gives way to a pale band, then green, then a burgundy rim. Notice how the bands vary in width.",
           "Dal centro si passa dal bordeaux a una fascia chiara, poi al verde e di nuovo al bordeaux. Le fasce cambiano spessore."),
      note("02", "秋海棠的株形差异很大，有的直立，有的横向铺展或垂下。看这盆叶尖朝向哪边，就能读出整丛的走势。",
           "Begonias may grow upright, spread sideways or trail. The direction of the tips reveals the silhouette of this group.",
           "Le begonie possono essere erette, espanse o ricadenti. Segui le punte per leggere il portamento di questo gruppo.")),
    "ANA09": Self(
      note("05", "两片叶耳在顶部围出一道深凹口，外侧圆鼓。向下看，饱满的弧线在末端收成短尖。",
           "Rounded lobes frame a deep notch at the top. Below, the broad curves meet in a short point.",
           "Due lobi tondi incorniciano un incavo profondo. In basso le ampie curve si uniscono in una breve punta."),
      note("03", "贴近外缘的一圈细脉把较粗的侧脉接起来。深绿叶面上，浅色脉线勾出了第二道心形轮廓。",
           "A fine vein near the margin links the larger side veins. Pale lines trace a second heart inside the dark blade.",
           "Una vena sottile vicino al margine collega le nervature laterali. Sul verde scuro si delinea un secondo cuore."),
      note("02", "克莱恩花烛是常绿多年生植物，也能附生在其他植物上。开花时可见浅绿色佛焰苞和带紫晕的肉穗花序。",
           "Anthurium clarinervium is evergreen and can grow on other plants. Its pale green spathe surrounds a spike tinged with purple.",
           "Anthurium clarinervium è sempreverde e può vivere su altre piante. La spata verde chiaro avvolge uno spadice sfumato di viola."), species: true),
    "BEC10": Self(
      note("01", "叶尖从宽大的叶身伸出，叶缘有细小的尖齿。顺着一片叶的外轮廓走一圈，能把它从叠叶中分出来。",
           "A pointed tip projects from a broad blade edged with tiny teeth. Trace the outline to separate one leaf from its neighbours.",
           "Da una lamina larga sporge una punta. Segui i dentini del margine per distinguere una foglia dalle altre sovrapposte."),
      note("02", "暗色脉线两旁布满浅斑。靠近叶心的斑点挤在一起，外圈却分成一粒粒独立的亮点。",
           "Pale marks cluster beside dark veins. Near the centre they run together, but at the rim they separate into dots.",
           "Le macchie chiare si addensano accanto alle venature scure. Al centro si fondono, sul bordo si separano in puntini."),
      note("03", "秋海棠中既有赏花的类型，也有以叶色见长的类型。根茎型秋海棠常把花梗举到叶丛上方。",
           "Begonias are grown for flowers as well as foliage. In rhizomatous forms, upright flower stalks often rise above the leaves.",
           "Le begonie si coltivano per i fiori e per le foglie. In quelle rizomatose gli steli fiorali spesso superano il fogliame.")),
    "BEA11": Self(
      note("02", "沿最下方一枚叶尖向上看，两侧弧线的长度不同。一侧叶肩靠近中脉，另一侧向外展开。",
           "Start at the lowest tip. The two margins follow unequal arcs, one shoulder close to the midrib and the other spreading out.",
           "Parti dalla punta più bassa. I due margini seguono archi diversi, con una spalla vicina alla costa e l’altra aperta verso l’esterno."),
      note("03", "把注意力放在中央的深色星形和外围的浅色带上。照片里的蓝色受成像影响，不能凭它判断品种。",
           "Look for a dark star surrounded by a pale band. The blue in this photograph alone cannot identify a cultivar.",
           "Cerca una stella scura circondata da una fascia chiara. Il blu della foto da solo non consente di identificare una cultivar."),
      note("01", "观叶秋海棠中有一类叫彩叶秋海棠（Rex），属于根茎型。许多不同的叶色组合都出现在这个园艺类群里。",
           "The Rex group of foliage begonias belongs to the rhizomatous types. Its many hybrids display a wide range of leaf colours.",
           "Le begonie del gruppo Rex fanno parte delle rizomatose. I loro numerosi ibridi mostrano una grande varietà di colori fogliari.")),
    "BEB12": Self(
      note("05", "叶基的一侧朝里回卷，另一侧展开成扇面。沿内弧往里看，能找到螺旋最紧的那一折。",
           "One side of the base curls in while the other fans out. Follow the inner curve to the tightest turn of the spiral.",
           "Un lato della base si avvolge, l’altro si apre a ventaglio. Segui la curva interna fino alla piega più stretta della spirale."),
      note("03", "银白叶面中央有一颗深色小星。最外圈的深色边带里，还夹着一串浅色小点。",
           "A dark star sits in a silvery field. A string of tiny pale dots runs through the dark outer band.",
           "Sul fondo argentato spicca una stella scura. Una fila di puntini chiari percorre la fascia esterna scura."),
      note("06", "有些秋海棠可以用叶片扦插繁殖，一片叶就有机会长出新株。另一些则常用茎段或分株繁殖。",
           "Some begonias can produce new plants from a leaf cutting. Other propagation methods include stem cuttings and division.",
           "Da una talea di foglia di alcune begonie può nascere una nuova pianta. Altri metodi sono la talea di fusto e la divisione.")),
    "BEB13": Self(
      note("04", "叶尖细长，向下伸出。几片叶子层层叠在一起，仍能从轮廓上看出一边宽、一边窄。",
           "Slender tips point downwards. Even in the overlapping foliage, one side of each blade looks broader than the other.",
           "Le punte sottili scendono verso il basso. Anche fra le foglie sovrapposte si distingue un lato più largo dell’altro."),
      note("05", "把左边的浅叶和右边的深粉叶对照着看。两者都有深色脉线，粉色在脉线两旁铺开的宽度却不同。",
           "Compare a pale leaf on the left with the deep pink one to the right. Pink spreads to different widths along their dark veins.",
           "Confronta una foglia chiara a sinistra con quella rosa intenso a destra. Il rosa si estende in fasce diverse ai lati delle venature."),
      note("02", "秋海棠既有单瓣花，也有重瓣花。叶色和花色各有变化，看到粉色叶片，还不能推断花会是什么颜色。",
           "Begonias can bear single or double flowers in many colours. Pink foliage alone gives no reliable indication of flower colour.",
           "Le begonie possono avere fiori semplici o doppi di molti colori. Le foglie rosa da sole non indicano il colore dei fiori.")),
    "CAB14": Self(
      note("01", "两片叶耳靠得很近，几乎合住上方的凹口。最宽处以下，两侧弧线平缓地收向下方的长尖。",
           "The upper lobes almost close the notch. Below the widest point the margins taper gradually to a long tip.",
           "I lobi superiori quasi chiudono l’incavo. Sotto il punto più largo i margini si restringono in una punta allungata."),
      note("03", "红点从叶心向外拉成长短不一的小划痕。白色区域到达叶缘前，先遇到一圈连续的绿色。",
           "Red flecks form short dashes radiating outwards. A continuous green rim separates the white field from the edge.",
           "I punti rossi si allungano in trattini disposti a raggiera. Una cornice verde continua delimita il campo bianco."),
      note("02", "彩叶芋有休眠期。季节转凉时，地上的叶片会逐渐枯去，地下的块茎可以在温暖时重新萌发。",
           "Caladium foliage dies back as the plant goes dormant in cooler months. The underground tuber can sprout again in warmth.",
           "Nei mesi freschi le foglie del Caladium seccano e la pianta entra in riposo. Con il caldo il tubero può germogliare di nuovo."), florida),
    "ANA15": Self(
      note("12", "叶基两侧像两道拱门，中间的缺口很窄。往下看，叶身逐渐变窄，尖端比圆肩长得多。",
           "Two arches frame a narrow notch at the base. The blade narrows gradually into a point much longer than its rounded shoulders.",
           "Alla base due archi incorniciano un incavo stretto. La lamina si restringe in una punta molto più lunga dei lobi arrotondati."),
      note("04", "放大叶脉交会处。细细的红色向外延伸，脉线两旁的反光一明一暗，叶面起伏便显出来了。",
           "Zoom in where the veins meet. Fine red lines radiate outwards, with light and shadow revealing ridges on either side.",
           "Ingrandisci il punto d’incontro delle nervature. Linee rosse si irradiano e il chiaroscuro rivela i rilievi della lamina."),
      note("06", "花烛属里既有扎根土壤的种类，也有附生在树上的种类。叶片的形状无法单独告诉我们根长在哪里。",
           "Some anthuriums root in the ground, others grow as epiphytes on trees. Leaf shape alone cannot tell you where the roots grow.",
           "Alcuni Anthurium radicano nel terreno, altri vivono da epifiti sugli alberi. La forma della foglia da sola non rivela dove crescono le radici.")),
    "CAB16": Self(
      note("02", "两片圆叶耳之间的凹口很深。最宽处贴近叶肩，下半片拉得很长，像一颗被轻轻拉长的心。",
           "A deep cleft divides two rounded lobes. The blade is widest at the shoulders, with a long lower half like a stretched heart.",
           "Una profonda insenatura separa due lobi tondi. La lamina è più larga alle spalle e si allunga come un cuore affusolato."),
      note("05", "从中脉追到叶缘，深绿色的侧脉把粉色叶面分成一格格细长的小窗，靠外的格子更小。",
           "Trace the dark green veins from the midrib. They divide the pink blade into long panes that get smaller near the rim.",
           "Segui le nervature verde scuro dalla costa al margine. Dividono il rosa in riquadri allungati, più piccoli verso il bordo."),
      note("08", "不同彩叶芋对光照的适应性有差别。多数适合晨光和午后半阴，也有经过选育、能适应更强日照的品种。",
           "Light tolerance varies among caladiums. Many suit morning sun and afternoon shade, while some cultivars tolerate stronger sunlight.",
           "La tolleranza alla luce varia. Molti Caladium preferiscono sole al mattino e mezz’ombra dopo, altri tollerano un sole più intenso."), florida),
    "ANA17": Self(
      note("02", "叶身狭长，两侧有很长一段近乎平行，到下端才慢慢收尖。把目光放在叶尖，就能看出下垂的方向。",
           "The long margins run almost parallel before tapering near the bottom. The tip shows how the blade hangs.",
           "I margini corrono quasi paralleli e si stringono solo verso il fondo. La punta mostra come ricade la lamina."),
      note("07", "浅色中脉像一条纵轴，两侧的细脉斜着伸向边缘，又在接近叶缘时弯出长弧。",
           "A pale midrib forms a long axis. Fine side veins run diagonally outwards, then curve near the margins.",
           "La costa chiara forma un lungo asse. Le venature laterali si allontanano in diagonale e si incurvano vicino al margine."),
      note("10", "花烛属并非都长成同一种姿态。有的直立，有的攀援。照片里向下悬的是叶片，要判断株形还得看茎。",
           "Anthuriums may be upright or climbing. Here a blade hangs down. To read the growth habit, look at the stem as well.",
           "Gli Anthurium possono essere eretti o rampicanti. Qui a ricadere è la foglia. Per capire il portamento osserva anche il fusto."))
  ]
}

struct BotanicalPhoto: Decodable {
  let path: String
  let caption: Translation
}
struct ThreadColor: Decodable {
  let rgb: Int
  let name: Translation
}
// Both percentages describe ivory over the gradient. One value update
// publishes both surfaces in the same frame, including on a linked drag.
struct GradientLevels {
  private static let key = "tatata.gradientLevels"
  private(set) var background: Double
  private(set) var card: Double
  private var offset: Double?
  var linked: Bool {
    get { offset != nil }
    set { offset = newValue ? card - background : nil }
  }
  private static func limit(_ value: Double) -> Double { min(100, max(0, value)) }

  init(defaults: UserDefaults) {
    let saved = defaults.dictionary(forKey: Self.key) as? [String: Double]
    let previous = defaults.object(forKey: "tatata.gradientTransparency") as? Double ?? 20
    background = Self.limit(saved?["background"] ?? previous)
    card = Self.limit(saved?["card"] ?? (background + 10))
    offset = saved?["offset"]
  }
  func save(to defaults: UserDefaults) {
    var values = ["background": background, "card": card]
    values["offset"] = offset
    defaults.set(values, forKey: Self.key)
  }

  // Retain the gap at the ends of the track. If the user takes over
  // the clamped thumb, start from the visible gap to avoid a jump.
  mutating func setBackground(_ value: Double, cardsEnabled: Bool) {
    let next = Self.limit(value)
    guard next != background else { return }
    if let gap = offset {
      if cardsEnabled {
        if Self.limit(background + gap) != card { offset = card - background }
        card = Self.limit(next + (offset ?? 0))
      } else {
        offset = card - next
      }
    }
    background = next
  }
  mutating func setCard(_ value: Double) {
    let next = Self.limit(value)
    guard next != card else { return }
    if let gap = offset {
      if Self.limit(card - gap) != background { offset = card - background }
      background = Self.limit(next - (offset ?? 0))
    }
    card = next
  }
}

// Only committed selections can roll a new field. Repainting, filtering,
// turning a card or opening a detail page must preserve its composition.
struct LeafLayouts {
  static let count = 4
  private var choices: [Int]
  init(count: Int) {
    choices = (0..<count).map { _ in Int.random(in: 0..<Self.count) }
  }
  subscript(_ i: Int) -> Int { choices[i] }
  mutating func change(_ i: Int) {
    choices[i] = (choices[i] + Int.random(in: 1..<Self.count)) % Self.count
  }
  mutating func shuffle() {
    for i in choices.indices { change(i) }
  }
}
struct Plant: Decodable, Identifiable {
  let palette: [ThreadColor]
  let motif: Translation
  let hasManualSize: Bool
  let id, sku, cover, collection, productUrl, scientificName, genus, family, source,
    reference: String
  let productImages: [String]
  let leafCount: Int
  func planter(_ color: String) -> String {
    "products/" + color + (leafCount == 2 ? "-2" : "") + "-small.webp"
  }
  let translations: [String: Message]
  let common, origin, botanicalDescription, careInformation: Translation
  let botanicalPhotos: [BotanicalPhoto]
  let comparisonImage: String
  func copy(_ lang: String) -> Message { translations[lang] ?? translations["en"]! }
  var searchableText: String {
    var fields = [sku, collection, scientificName, genus, family]
    fields += common.values
    fields += motif.values
    if let profile = PieceTraits.pieces[sku] {
      for form in profile.forms { fields += form.label.values }
      for thread in profile.threads { fields += thread.label.values }
    }
    for theme in StitchTheme.themes(for: sku) { fields += theme.label.values }
    for shade in palette { fields += shade.name.values }
    for copy in translations.values {
      fields += [copy.name, copy.symbolism, copy.dedication, copy.flowerMessage]
    }
    return SearchText.normalize(fields.joined(separator: " "))
  }
}
private enum SearchText {
  static func normalize(_ input: String) -> String {
    // All supported languages share the same index regardless of device locale.
    input.folding(
      options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
      locale: Locale(identifier: "en_US_POSIX")
    )
    .replacingOccurrences(of: "·", with: "")
    .replacingOccurrences(of: "・", with: "")
    .replacingOccurrences(of: "’", with: "'")
  }
}
struct Comparison: Equatable {
  static let limit = 3
  var active = false
  var viewing = false
  private(set) var order: [Int] = []
  var ready: Bool { order.count >= 2 }
  var full: Bool { order.count == Self.limit }

  mutating func toggle(_ i: Int) {
    if let slot = order.firstIndex(of: i) { order.remove(at: slot) }
    else if !full { order.append(i) }
  }
  mutating func replace(_ i: Int, with new: Int) {
    guard let slot = order.firstIndex(of: i), !order.contains(new) else { return }
    order[slot] = new
  }
}

// Keep permanent IDs rather than offsets. Ignore incomplete groups after a
// catalogue update instead of substituting a different work at the same index.
struct SavedComparisons: Equatable {
  struct Entry: Codable, Equatable, Identifiable {
    let ids: [String]
    var name = ""
    var pinned = false
    var id: [String] { ids }
  }

  private static let key = "tatata.savedComparisons"
  private(set) var entries: [Entry]
  var groups: [[String]] { entries.map(\.ids) }
  private var firstUnpinned: Int { entries.firstIndex { !$0.pinned } ?? entries.count }

  init(ids: [String], defaults: UserDefaults) {
    // 1.6.0 stored only ordered arrays of IDs. Migrate on the next edit.
    let rows: [Entry]
    if let data = defaults.data(forKey: Self.key) {
      rows = (try? PropertyListDecoder().decode([Entry].self, from: data)) ?? []
    } else {
      rows = (defaults.array(forKey: Self.key) as? [[String]] ?? []).map { Entry(ids: $0) }
    }
    let available = Set(ids)
    var seen = Set<[String]>()
    entries = rows.filter { item in
      let row = item.ids
      return (2...Comparison.limit).contains(row.count) && Set(row).count == row.count
        && available.isSuperset(of: row) && seen.insert(row).inserted
    }
  }
  mutating func toggle(_ ids: [String]) {
    guard (2...Comparison.limit).contains(ids.count), Set(ids).count == ids.count else { return }
    if let slot = groups.firstIndex(of: ids) { entries.remove(at: slot) }
    else { entries.insert(Entry(ids: ids), at: firstUnpinned) }
  }
  mutating func rename(_ ids: [String], to title: String) {
    guard let slot = groups.firstIndex(of: ids) else { return }
    entries[slot].name = title.trimmingCharacters(in: .whitespacesAndNewlines)
  }
  mutating func togglePin(_ ids: [String]) {
    guard let slot = groups.firstIndex(of: ids) else { return }
    var item = entries.remove(at: slot)
    item.pinned.toggle()
    entries.insert(item, at: item.pinned ? 0 : firstUnpinned)
  }
  func save(to defaults: UserDefaults) {
    if let data = try? PropertyListEncoder().encode(entries) {
      defaults.set(data, forKey: Self.key)
    }
  }
  func restore(_ group: [String], ids: [String]) -> Comparison? {
    guard groups.contains(group) else { return nil }
    var selection = Comparison(active: true, viewing: true)
    for id in group {
      guard let offset = ids.firstIndex(of: id) else { return nil }
      selection.toggle(offset)
    }
    return selection
  }
}

// Points are measured on the full 3:4 embroidery photographs. The second
// point follows the finished border, not the cast shadow behind the leaf.
struct StitchStudy {
  let motif, edge: CGPoint
  init(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) {
    motif = CGPoint(x: x, y: y)
    edge = CGPoint(x: u, y: v)
  }
  static let studies: [String: StitchStudy] = [
    "CAB01": .init(0.43, 0.53, 0.68, 0.61),
    "CAB02": .init(0.53, 0.45, 0.69, 0.55),
    "CAC03": .init(0.50, 0.48, 0.83, 0.57),
    "ALA04": .init(0.48, 0.48, 0.68, 0.45),
    "BEB05": .init(0.62, 0.40, 0.20, 0.65),
    "BEA06": .init(0.56, 0.46, 0.36, 0.53),
    "BEB07": .init(0.57, 0.40, 0.735, 0.50),
    "BEB08": .init(0.57, 0.42, 0.19, 0.55),
    "ANA09": .init(0.61, 0.40, 0.23, 0.68),
    "BEC10": .init(0.65, 0.47, 0.15, 0.60),
    "BEA11": .init(0.46, 0.44, 0.68, 0.53),
    "BEB12": .init(0.59, 0.46, 0.81, 0.52),
    "BEB13": .init(0.43, 0.46, 0.78, 0.40),
    "CAB14": .init(0.49, 0.44, 0.74, 0.54),
    "ANA15": .init(0.54, 0.39, 0.37, 0.52),
    "CAB16": .init(0.50, 0.40, 0.86, 0.53),
    "ANA17": .init(0.41, 0.36, 0.26, 0.69),
  ]
  static let zoom: CGFloat = 2.45
  static func project(_ point: CGPoint, in size: CGSize) -> CGPoint {
    let width = max(size.width, 0.75 * size.height)
    return CGPoint(x: size.width / 2 + width * (point.x - 0.5),
                   y: size.height / 2 + width / 0.75 * (point.y - 0.5))
  }
  static func offset(center: CGPoint, in size: CGSize, drag: CGSize = .zero) -> CGSize {
    let p = project(center, in: size)
    let base = clamped(CGSize(width: (size.width / 2 - p.x) * zoom,
                              height: (size.height / 2 - p.y) * zoom), in: size)
    return clamped(CGSize(width: base.width + drag.width, height: base.height + drag.height), in: size)
  }
  static func clamped(_ shift: CGSize, in size: CGSize, scale: CGFloat = zoom) -> CGSize {
    func axis(_ value: CGFloat, _ length: CGFloat) -> CGFloat {
      let limit = max(0, scale - 1) * length / 2
      return min(limit, max(-limit, value))
    }
    return CGSize(width: axis(shift.width, size.width), height: axis(shift.height, size.height))
  }
  // Keep the source pixel under the fingers as their centre moves.
  static func anchored(in size: CGSize, from anchor: CGPoint, to point: CGPoint,
                       shift: CGSize, scale: CGFloat, target: CGFloat) -> CGSize {
    let factor = target / scale
    let x = point.x - size.width / 2 - (anchor.x - size.width / 2 - shift.width) * factor
    let y = point.y - size.height / 2 - (anchor.y - size.height / 2 - shift.height) * factor
    return clamped(CGSize(width: x, height: y), in: size, scale: target)
  }
  static func split(_ x: CGFloat, width: CGFloat) -> CGFloat {
    min(1, max(0, x / max(1, width)))
  }
}

// Locations are fractions of the uncropped 3:4 embroidery plate. Each
// passage describes only the thread visible at that particular location.
enum StitchStop: Int, CaseIterable {
  case direction, colour, border
}

struct StitchSite: Equatable {
  static let zoom: CGFloat = 5.8
  let center: CGPoint
  let note: Translation

  init(_ x: CGFloat, _ y: CGFloat, _ zh: String, _ en: String, _ it: String) {
    center = CGPoint(x: x, y: y)
    note = ["zh": zh, "en": en, "it": it]
  }

  func offset(in size: CGSize) -> CGSize {
    let point = StitchStudy.project(center, in: size)
    return StitchStudy.anchored(in: size, from: point, to: CGPoint(x: size.width / 2, y: size.height / 2),
                                shift: .zero, scale: 1, target: Self.zoom)
  }
}

// A habitat is documented at the taxonomic level of the existing plant
// record. The two other passages refer to the displayed images only.
struct FieldStudy {
  enum Source: String {
    case caladium, alocasia, clarinervium, maculata, anthurium, wisconsin, sydney

    var provider: String {
      switch self {
      case .sydney: return "Botanic Gardens of Sydney"
      case .wisconsin: return "UW–Madison"
      default: return "Kew"
      }
    }

    var link: String {
      let base = "https://powo.science.kew.org/taxon/"
      func details(_ id: String) -> String {
        base + "urn%3Alsid%3Aipni.org%3Anames%3A" + id + "/general-information"
      }
      switch self {
      case .caladium: return details("30005919-2")
      case .alocasia: return details("1078078-2")
      case .clarinervium: return details("15185-2")
      case .maculata: return base + "105130-1"
      case .anthurium: return details("329747-2")
      case .wisconsin: return "https://hort.extension.wisc.edu/articles/caladiums/"
      case .sydney: return "https://www.botanicgardens.org.au/our-science/our-collections/plant-families/begonias"
      }
    }
  }

  let source: Source
  let photo: String
  let stop: StitchStop
  let habitat, design, craft: Translation

  func photoIndex(in plant: Plant) -> Int? {
    plant.botanicalPhotos.firstIndex { $0.path == "plants/\(plant.sku)-\(photo).jpg" }
  }

  // The reader and the locator use the same normalized frame, including
  // any displacement at the edge of a plate.
  static func window(_ site: StitchSite, in size: CGSize) -> CGRect {
    let shift = site.offset(in: size)
    let w = size.width / StitchSite.zoom, h = size.height / StitchSite.zoom
    return CGRect(x: (size.width - w) / 2 - shift.width / StitchSite.zoom,
                  y: (size.height - h) / 2 - shift.height / StitchSite.zoom,
                  width: w, height: h)
  }

  private static func copy(_ zh: String, _ en: String, _ it: String) -> Translation {
    ["zh": zh, "en": en, "it": it]
  }

  static let studies: [String: FieldStudy] = [
    "CAB01": FieldStudy(source: .caladium, photo: "04", stop: .colour,
      habitat: copy(
        "热带美洲的湿林里，彩叶芋可以从林地表层长出。落在上层树冠的阳光，只有一部分能照到这里。",
        "In the humid forests of tropical America, caladiums grow on the forest floor. Only part of the sunlight that reaches the canopy makes it down to the leaves.",
        "Nelle foreste umide dell’America tropicale i caladi crescono nel sottobosco. Solo parte della luce che raggiunge le chiome arriva fino alle foglie."),
      design: copy(
        "实拍里的红斑跨过绿白分界。绣叶把绿收向两侧，让中央的奶油白托住几笔长长的红。",
        "In the photo, red marks cross the divide between green and white. On the embroidered leaf the green draws back to the sides, leaving long red strokes on cream.",
        "Nella foto le macchie rosse attraversano il confine fra verde e bianco. Nel ricamo il verde si ritira ai lati, lasciando al centro lunghi tratti rossi sul fondo crema."),
      craft: copy(
        "一枚红斑里有两种边。密排的红线围出实边，另一侧几束粉线伸得更远，把斑点拉出尖尾。",
        "One red mark has two edges. Close red stitches give it a firm outline on one side. On the other, longer pink threads draw it out to a point.",
        "Una macchia rossa ha due margini diversi. Da un lato i punti rossi fitti disegnano un contorno netto. Dall’altro i fili rosa più lunghi formano una punta.")),
    "CAB02": FieldStudy(source: .caladium, photo: "03", stop: .direction,
      habitat: copy(
        "有些彩叶芋生在较开阔的疏林里。树冠之间留有空隙，一天中同一片叶也会经历直射光和树荫的交替。",
        "Some caladiums grow in open woodland. Gaps between the crowns allow patches of sun and shade to move over a single leaf during the day.",
        "Alcuni caladi crescono in boschi radi. Tra le chiome si aprono varchi e nel corso del giorno sole e ombra si alternano sulla stessa foglia."),
      design: copy(
        "实拍中粉色从叶脉晕进叶肉。绣面把粉色集中到分叉线上，几块浅色扇面由此显出轮廓。",
        "In the photograph, pink spreads from the veins into the blade. The embroidery gathers it along the forks, outlining a series of pale fans.",
        "Nella foto il rosa sfuma dalle nervature nella lamina. Il ricamo lo concentra lungo le biforcazioni e delinea una serie di ventagli chiari."),
      craft: copy(
        "看两条粉脉相接的地方。交点处的横针紧紧排在一起，分开后各自转向，白底的斜线从夹角里伸出来。",
        "At the junction, pink stitches sit tightly side by side. They turn with each branch, leaving a wedge of slanting white stitches between them.",
        "Alla giunzione i punti rosa si stringono l’uno all’altro. Seguono poi le due diramazioni e fra loro emerge un cuneo di punti bianchi obliqui.")),
    "CAC03": FieldStudy(source: .caladium, photo: "03", stop: .border,
      habitat: copy(
        "在热带美洲，河岸也是彩叶芋属的生境之一。从林地走到水边，树荫下仍有潮湿的土层可供扎根。",
        "River margins are another habitat for caladiums in tropical America. Where woodland meets the water, the soil under the trees can stay damp.",
        "Nell’America tropicale i caladi si incontrano anche lungo i fiumi. Dove il bosco arriva all’acqua, il suolo sotto gli alberi può restare umido."),
      design: copy(
        "照片里细绿脉把白叶分成小格。绣面拉开了粗脉和细脉的色差，主脉带着黄绿，最细的线却是深绿。",
        "Fine green veins divide the white leaf into small cells. The embroidery sets yellow-green main veins against much darker, finer lines.",
        "Nella foto sottili nervature verdi dividono il bianco in piccole celle. Nel ricamo il verde giallastro delle nervature principali contrasta con i fili più fini e scuri."),
      craft: copy(
        "浅绿包边的外沿很齐，内沿却伸出一排长短不同的小齿。白线嵌进齿缝，最细的绿脉从中穿过。",
        "The pale green rim is smooth on the outside. Uneven teeth of thread project inwards, with white stitches between them and a fine green vein running through.",
        "Il profilo esterno del bordo verde chiaro è regolare. Verso l’interno sporgono denti disuguali, fra cui si inseriscono punti bianchi e una fine nervatura verde.")),
    "ALA04": FieldStudy(source: .alocasia, photo: "04", stop: .border,
      habitat: copy(
        "海芋属分布从亚洲热带、亚热带延伸到澳大利亚东部。在湿林的浓荫里，有些海芋扎根于岩石上积存的腐殖质。",
        "Alocasia ranges from tropical and subtropical Asia to eastern Australia. In deep forest shade, some species root in pockets of humus on rocks.",
        "Il genere Alocasia si estende dall’Asia tropicale e subtropicale all’Australia orientale. Nell’ombra del bosco umido alcune specie radicano nell’humus accumulato sulle rocce."),
      design: copy(
        "沿实拍的深裂轮廓看，粉色有时只占一侧。绣叶把粉色连成窄边，最深的几道缺口也能一眼认出。",
        "Pink covers just one side of some lobes in the photograph. A continuous pink rim on the embroidery makes even the deepest notches easy to trace.",
        "Nella foto il rosa occupa a volte un solo lato dei lobi. Nel ricamo un sottile bordo rosa continuo rende leggibili anche le rientranze più profonde."),
      craft: copy(
        "两道粉边几乎碰到一起，缝里还看得见后叶的深绿短线。内角的线束收紧，绕过尖角又向外散开。",
        "Two pink rims almost touch. Short dark green stitches on the leaf behind are still visible in the gap. The edging gathers on the inside and fans around the point.",
        "I due bordi rosa quasi si toccano. Nella fessura si vedono i punti verde scuro della foglia dietro. I fili si stringono all’interno e si aprono a ventaglio sulla punta.")),
    "BEB05": FieldStudy(source: .sydney, photo: "02", stop: .direction,
      habitat: copy(
        "很多秋海棠生在热带或亚热带森林的底层。高处枝叶遮去大半日光，宽阔的叶面能接住穿过树冠的微光。",
        "Many begonias live on tropical or subtropical forest floors. Under a dense canopy, a broad blade helps collect the little light that filters through.",
        "Molte begonie vivono nel sottobosco tropicale o subtropicale. Sotto una fitta volta di rami, una lamina ampia raccoglie la poca luce che filtra."),
      design: copy(
        "实拍里深紫色从偏向一侧的叶心放射出去。绣叶把这些暗色分成尖角，再用细细的珊瑚色线标出每一道分叉。",
        "In the photo, dark purple rays spread from an off-centre point. The embroidery turns them into sharp wedges and traces the forks in fine coral thread.",
        "Nella foto raggi viola scuro partono da un punto decentrato. Nel ricamo diventano spicchi appuntiti, con le biforcazioni tracciate da sottili fili corallo."),
      craft: copy(
        "几根珊瑚色线在黑底上会合。贴近交点看，相邻浅色线束一长一短，在暗面里留下锯齿状的尖端。",
        "Coral threads meet on black. Near the junction, the pale bundles end at different lengths, making a sawtooth outline against the dark ground.",
        "I fili corallo si incontrano sul nero. Vicino all’incrocio i fasci chiari terminano a lunghezze diverse, formando un profilo dentellato sul fondo scuro.")),
    "BEA06": FieldStudy(source: .maculata, photo: "06", stop: .colour,
      habitat: copy(
        "鳟鱼秋海棠的原生分布记录在巴西里约热内卢州，主要生境为湿润热带。照片里的粉色斑块属于这株观赏植物的叶色。",
        "Begonia maculata is native to the Brazilian state of Rio de Janeiro, mainly in the wet tropics. The pink patches belong to the ornamental plant pictured here.",
        "Begonia maculata è originaria dello stato di Rio de Janeiro, in Brasile, dove vive soprattutto nei tropici umidi. Le chiazze rosa appartengono alla pianta ornamentale in foto."),
      design: copy(
        "照片里的白点散落在粉绿两色上。绣叶让浅色斑点越过色块边界，三片叶的底色不同，圆点却能把它们连起来。",
        "White spots scatter over pink and green in the photo. The embroidered spots continue across the colour changes, linking three leaves with different ground colours.",
        "Nella foto i puntini bianchi si spargono sul rosa e sul verde. Nel ricamo proseguono oltre i cambi di colore e legano le tre foglie dai fondi diversi."),
      craft: copy(
        "粉色底线斜斜铺过，米白圆点里的线却近乎竖直。两组线在圆周上换向，斑点因此显得微微隆起。",
        "The pink ground runs diagonally. Inside the cream spots the stitches stand almost upright. The abrupt turn at the rim makes each dot look slightly raised.",
        "I punti rosa del fondo sono obliqui. Nei pois color crema diventano quasi verticali. Il cambio di verso lungo il contorno dà ai puntini un lieve rilievo.")),
    "BEB07": FieldStudy(source: .sydney, photo: "01", stop: .border,
      habitat: copy(
        "在云雾林里，湿润的空气和稀疏的光线同时存在。这样的林下环境也是许多秋海棠的家。",
        "Cloud forests bring moist air and low light together. Many begonias find a home beneath this canopy.",
        "Nelle foreste nebulose l’aria è umida e la luce scarsa. Molte begonie trovano posto sotto questa volta di foglie."),
      design: copy(
        "照片里粉色从中心漫开，外圈是断续的绿。绣面用几道墨绿线贯穿浅色区域，又在边缘单独留下一粒粉。",
        "Pink spreads from the centre of the photographed blade towards a broken green margin. Dark green lines cross the pale embroidery, with a single pink fleck near the rim.",
        "Nella foto il rosa si allarga dal centro fino a un margine verde discontinuo. Nel ricamo linee verde scuro attraversano il fondo chiaro e una macchiolina rosa resta vicino al bordo."),
      craft: copy(
        "在叶缘找那颗粉斑。深色细脉绕着它分成两岔，一岔伸向包边，另一岔贴着旁边的浅绿针脚。",
        "Find the pink spot at the edge. A dark vein forks around it. One branch reaches the rim, the other runs beside the pale green stitches.",
        "Cerca il punto rosa sul margine. Una nervatura scura gli si divide attorno. Un ramo raggiunge il bordo, l’altro segue i punti verde chiaro.")),
    "BEB08": FieldStudy(source: .sydney, photo: "01", stop: .direction,
      habitat: copy(
        "有些喜湿的秋海棠长在溪流旁的陡坡上。沿坡向下，林地的腐叶层渐渐让位给水边的湿岩。",
        "Some moisture-loving begonias live on steep slopes beside streams. Their habitats extend from the forest floor to damp rocks by the water.",
        "Alcune begonie amanti dell’umidità vivono sui pendii ripidi lungo i ruscelli. I loro ambienti vanno dal sottobosco alle rocce umide sulla riva."),
      design: copy(
        "从叶心到叶缘，照片里有两道酒红，中间隔着一道亮绿。绣面把酒红换成暖棕，浅色斑块横跨两种底色。",
        "Two bands of burgundy enclose bright green in the photo. The embroidery shifts burgundy towards warm brown and lays pale patches across both colours.",
        "Nella foto due zone bordeaux racchiudono una fascia verde brillante. Nel ricamo il bordeaux vira al bruno caldo e le chiazze chiare attraversano entrambi i colori."),
      craft: copy(
        "同样的棕色，隔着一条细脉却有深浅之分。看交点右下方，平行线束在相邻两块扇面里换了倾角。",
        "The same brown looks lighter on one side of a fine vein. Just below and to the right of the junction, parallel threads change angle from one fan to the next.",
        "Lo stesso bruno appare più chiaro da un lato della nervatura. In basso a destra dell’incrocio i fili paralleli cambiano inclinazione da un ventaglio all’altro.")),
    "ANA09": FieldStudy(source: .clarinervium, photo: "05", stop: .direction,
      habitat: copy(
        "在墨西哥恰帕斯州，克莱恩花烛的野生记录集中在两条河之间的石灰岩露头。这里的岩层直接露出地表。",
        "In Chiapas, Mexico, wild Anthurium clarinervium has been recorded on limestone outcrops between two rivers, where the rock breaks through the soil.",
        "In Chiapas, in Messico, Anthurium clarinervium è stato osservato su affioramenti calcarei fra due fiumi, dove la roccia emerge dal terreno."),
      design: copy(
        "实拍里靠近叶缘的细脉连成第二颗心。绣面上最亮的是叶心和主脉，外圈的线逐渐融入墨绿色。",
        "Fine veins near the margin trace a second heart in the photo. On the embroidery the junction and midrib shine brightest, while the outer lines fade into dark green.",
        "Nella foto le venature vicino al margine disegnano un secondo cuore. Nel ricamo risaltano il centro e la nervatura mediana, mentre le linee esterne sfumano nel verde scuro."),
      craft: copy(
        "从叶心找最宽的一束白线。每针都横跨主脉，排到分叉处便分成几股。旁边深绿的短绒衬出白线整齐的边。",
        "At the centre, each white stitch spans the width of the midrib. The band divides at the fork, its crisp edges set off by the short dark green pile.",
        "Al centro ogni punto bianco attraversa la nervatura mediana. La fascia si divide alla biforcazione e il pelo corto verde scuro ne fa risaltare i contorni netti.")),
    "BEC10": FieldStudy(source: .sydney, photo: "02", stop: .direction,
      habitat: copy(
        "瀑布附近的石面也能长出秋海棠。飞散的水雾让岩面保持湿润，有些种类就在这样的地方扎根。",
        "Some begonias take root on rocks near waterfalls. Drifting spray helps keep the rock surface moist.",
        "Alcune begonie mettono radici sulle rocce vicino alle cascate. Le goccioline portate dall’aria mantengono umida la superficie della pietra."),
      design: copy(
        "照片里浅斑在脉线两旁聚成片，到了叶缘散成小点。绣叶保留这个疏密变化，几道酒红线从白斑之间穿过。",
        "Pale marks gather beside the veins and scatter into dots at the edge. The embroidery keeps this change of scale, with wine-red lines threading between the white patches.",
        "Nella foto i segni chiari si raccolgono lungo le nervature e diventano punti al margine. Il ricamo conserva il passaggio, con fili color vino fra le macchie bianche."),
      craft: copy(
        "顺着酒红细线旁的白点数过去。每个小点只有一小束横线，旁边的大斑则由几组转向的白线拼在一起。",
        "Follow the white dots beside the wine-red vein. Each dot is a small bundle of crosswise stitches. The larger patches combine several groups facing different ways.",
        "Segui i punti bianchi accanto alla nervatura vinaccia. Ognuno è un ciuffo di fili trasversali. Le macchie più grandi riuniscono gruppi di punti orientati in più direzioni.")),
    "BEA11": FieldStudy(source: .sydney, photo: "02", stop: .colour,
      habitat: copy(
        "秋海棠属的生境从潮湿林地延伸到洞穴。有些种类能在湿润而昏暗的洞中生长，那里能照到叶面的日光很少。",
        "Begonia habitats extend from damp forest floors to caves. Some species live in humid caves where little daylight reaches their leaves.",
        "Le begonie si incontrano nel sottobosco umido e persino nelle grotte. Alcune specie vivono in cavità umide dove alle foglie arriva poca luce."),
      design: copy(
        "实拍里的深浅分界像一颗星。看绣叶时先认这道轮廓，再看蓝线怎样围住白斑。浓蓝是这件作品的配色。",
        "Look for the star where light meets dark in the photo. Find its outline again where blue thread wraps around the white patches. The deep blue is a choice of yarn.",
        "Cerca la stella sul confine fra chiaro e scuro nella foto. Ritrovala dove il filo blu circonda le macchie bianche. Il blu intenso è una scelta del ricamo."),
      craft: copy(
        "两块白斑之间留着一条弯曲的蓝带。蓝线顺着弯道聚拢，白线却分成几簇短短的斜列，边界像细小的台阶。",
        "A blue channel curves between two white patches. Blue strands gather along the bend while short diagonal groups of white stitches form tiny steps at the edge.",
        "Fra due macchie bianche serpeggia una fascia blu. I fili blu si raccolgono lungo la curva, mentre brevi file oblique di punti bianchi formano piccoli gradini.")),
    "BEB12": FieldStudy(source: .sydney, photo: "03", stop: .border,
      habitat: copy(
        "秋海棠也能离开地面生长。部分种类附生在树干和枝条上，借树木支撑，在林中占据不同的高度。",
        "Some begonias grow above the forest floor. These epiphytes use trunks and branches for support, occupying different heights in the forest.",
        "Alcune begonie crescono lontano dal suolo. Queste epifite si appoggiano a tronchi e rami, occupando altezze diverse nel bosco."),
      design: copy(
        "实拍的银白叶面有一道带浅点的深边。绣叶把深边加宽成紫色波带，浅点沿一个个弯排开，中心留出一颗暗星。",
        "A dark rim dotted with pale marks surrounds the silver blade. The embroidery broadens it into a purple wave, with dots along the bends and a dark star at the centre.",
        "Un orlo scuro punteggiato di chiaro circonda la lamina argentata. Nel ricamo diventa una fascia viola ondulata, con puntini sulle curve e una stella scura al centro."),
      craft: copy(
        "沿最外侧看，包边像一根圆绳。往里几针，淡紫小点的线束忽然换向，圆点和深紫底便分出了高低。",
        "The outer rim looks like a rounded cord. A few stitches in, the thread turns sharply inside each lilac dot, lifting it visually above the purple ground.",
        "Il bordo esterno sembra un cordoncino. Poco più all’interno i punti cambiano direzione nei pois lilla, che sembrano sollevarsi dal fondo viola.")),
    "BEB13": FieldStudy(source: .sydney, photo: "05", stop: .direction,
      habitat: copy(
        "秋海棠常见于湿润的林下，同属也有适应较干或较冷环境的种类。只看这一抹粉色，无法推断它来自哪一种气候。",
        "Moist forest floors are typical begonia habitats, yet some species tolerate drier or colder climates. A flush of pink alone tells us little about the climate of origin.",
        "Molte begonie vivono nel sottobosco umido, ma alcune si adattano a climi più secchi o freddi. Una sfumatura rosa da sola dice poco sul clima d’origine."),
      design: copy(
        "照片中暗红的脉线从银粉色里透出。绣面把脉线拆成两种颜色，暖橙贴着深紫走，叶心的星形因此格外清楚。",
        "Dark red veins show through silvery pink in the photograph. In thread they become a pair of lines, warm orange beside deep purple, sharpening the star at the centre.",
        "Nella foto le venature rosso scuro emergono dal rosa argentato. Il ricamo le sdoppia in arancio caldo e viola intenso, rendendo più netta la stella centrale."),
      craft: copy(
        "交点附近，深紫色先铺成一个尖楔，橙线沿楔的一边伸出去。两色相贴的长度随每一道分叉而变。",
        "At the junction, purple stitches form a pointed wedge. An orange line runs along one side. The two colours stay together for a different distance at each fork.",
        "All’incrocio i punti viola formano un cuneo. Un filo arancione corre lungo un lato. A ogni biforcazione cambia il tratto in cui i colori restano affiancati.")),
    "CAB14": FieldStudy(source: .wisconsin, photo: "03", stop: .border,
      habitat: copy(
        "中南美洲有些森林的干湿季很分明。彩叶芋在湿季展叶，到了干季，地下的块茎能度过地上无叶的日子。",
        "Some forests of Central and South America have distinct wet and dry seasons. Caladiums leaf out in the rains and can survive the dry season underground as tubers.",
        "In alcune foreste dell’America centrale e meridionale le stagioni sono ben distinte. I caladi mettono foglie con le piogge e possono superare la siccità come tuberi sotterranei."),
      design: copy(
        "实拍里的深绿边包着一片白，细红点向外飞散。绣叶把深绿调成浅橄榄色，粉点一直排到绿边跟前。",
        "A dark green border encloses white scattered with red flecks. In the embroidery, pale olive replaces the dark rim and the pink marks reach right up to it.",
        "Nella foto un bordo verde scuro racchiude il bianco cosparso di puntini rossi. Nel ricamo l’orlo diventa verde oliva chiaro e le macchie rosa arrivano fin sul bordo."),
      craft: copy(
        "看叶缘内弯的地方。贴着外弧的是一列齐整的短针，朝内的绿线长短交错，奶白色从它们之间透出来。",
        "Look at the inward curve. Short stitches line the rim evenly. On the inside, green threads of different lengths leave slivers of cream between them.",
        "Osserva la rientranza. Punti corti e regolari seguono il profilo esterno. All’interno fili verdi di lunghezze diverse lasciano intravedere tratti color crema.")),
    "ANA15": FieldStudy(source: .anthurium, photo: "04", stop: .border,
      habitat: copy(
        "在热带美洲的湿林里，花烛属植物的根可以落在林地，也能附着于岩面。云雾林中尤其能见到丰富的花烛种类。",
        "In the humid forests of tropical America, anthuriums may root in the forest floor or cling to rock. Cloud forests are particularly rich in species.",
        "Nelle foreste umide dell’America tropicale gli anturi possono radicare nel suolo o aderire alle rocce. Le foreste nebulose sono particolarmente ricche di specie."),
      design: copy(
        "照片里光线沿红脉两侧的起伏移动。绣叶把绿色压到近黑，心形轮廓靠叶肩的一线反光和暗红脉络显现。",
        "Light catches the folds beside the red veins in the photo. The embroidered green deepens almost to black. A glint on the shoulders and dark red veins reveal the heart shape.",
        "Nella foto la luce segue le pieghe ai lati delle venature rosse. Nel ricamo il verde si fa quasi nero. Un riflesso sulle spalle e le nervature scure rivelano il cuore."),
      craft: copy(
        "两片近黑的叶子在这里相叠。窄窄的紫黑包边横过后叶的一道红脉，边上的细横针比两旁的绒面更亮。",
        "Two almost black leaves overlap here. A purple-black rim crosses a red vein on the leaf behind. Its fine crosswise stitches look brighter than the pile on either side.",
        "Qui si sovrappongono due foglie quasi nere. Un bordo viola scuro attraversa una vena rossa della foglia dietro. I punti trasversali brillano più del pelo ai lati.")),
    "CAB16": FieldStudy(source: .caladium, photo: "05", stop: .colour,
      habitat: copy(
        "彩叶芋属在热带美洲既能见于湿林，也能见于开阔林地。林冠疏密不同，落到叶面上的光也随之变化。",
        "Caladiums occur in both humid forests and open woodland in tropical America. The amount of light reaching a blade varies with the cover overhead.",
        "Nell’America tropicale i caladi vivono sia nelle foreste umide sia nei boschi radi. La quantità di luce che raggiunge la foglia varia con la densità delle chiome."),
      design: copy(
        "实拍的深绿脉线把粉色分成一扇扇长窗。绣面让最粗的脉发亮，只用细绿线在粉色之间接起小格。",
        "In the photo, dark veins divide the pink blade into tall panes. The embroidery makes the main ribs pale and leaves the smaller cells to fine green lines.",
        "Nella foto le venature scure dividono il rosa in riquadri allungati. Il ricamo schiarisce le nervature principali e affida le piccole celle a sottili fili verdi."),
      craft: copy(
        "把目光停在绿线分叉处。每个小格里的粉红针脚都有自己的倾角，几束奶白线夹在中间，把一块粉色分出明暗。",
        "Pause at a green fork. The pink stitches tilt differently in each cell. Small bundles of cream break a single pink area into light and shade.",
        "Fermati a una biforcazione verde. I punti rosa cambiano inclinazione da una cella all’altra. Ciuffi color crema dividono il rosa in zone di luce e ombra.")),
    "ANA17": FieldStudy(source: .anthurium, photo: "02", stop: .direction,
      habitat: copy(
        "热带湿林里的部分花烛附生在树上，也有种类沿树干向上攀。观察时可以分开看根附着的位置和叶尖垂落的方向。",
        "Some anthuriums in humid tropical forests live on trees, while others climb trunks. Look separately at where the roots attach and where the leaf tips hang.",
        "Nelle foreste tropicali umide alcuni anturi vivono sugli alberi, altri si arrampicano sui tronchi. Osserva dove si fissano le radici e in che direzione pendono le punte."),
      design: copy(
        "照片中长叶几乎平行垂下。两片绣叶从叶肩向外分开，浅色中脉各自画出一条长弧，叶尖之间留出空隙。",
        "The long leaves hang almost parallel in the photograph. The embroidered pair opens out from the shoulders. Each pale midrib traces an arc, leaving space between the tips.",
        "Nella foto le foglie lunghe pendono quasi parallele. Le due foglie ricamate si aprono dalle spalle. Ogni nervatura chiara disegna un arco e le punte restano distanti."),
      craft: copy(
        "白色中脉看似一根长线，放大才看出它由一排排横针接成。到了侧脉分出的地方，横针向一侧拉长，随后又收窄。",
        "The white midrib looks like a single long thread. Up close it resolves into rows of crosswise stitches. At each side vein they lengthen on one side, then narrow again.",
        "La nervatura centrale sembra un unico lungo filo bianco. Da vicino si distinguono file di punti trasversali. Alle diramazioni si allungano da un lato, poi si accorciano.")),
  ]
}

struct StitchTour {
  let direction, colour, border: StitchSite
  subscript(_ stop: StitchStop) -> StitchSite {
    switch stop {
    case .direction: return direction
    case .colour: return colour
    case .border: return border
    }
  }

  static let tours: [String: StitchTour] = [
    "CAB01": .init(
      direction: .init(0.536, 0.489,
        "沿红脉走到交点。绣线横跨每条叶脉，在分叉处换了方向。",
        "Follow the red veins to the junction. The stitches cross each vein and turn at the fork.",
        "Segui le nervature rosse fino all’incrocio. I punti le attraversano e cambiano verso alla biforcazione."),
      colour: .init(0.428, 0.534,
        "红斑的尖端夹着几针粉色，象牙白的底色从针脚之间透出来。",
        "Look for pink stitches at the tips of the red marks. Ivory shows through the gaps.",
        "Tra le punte delle macchie rosse cerca qualche punto rosa. Negli intervalli affiora l’avorio."),
      border: .init(0.669, 0.605,
        "看米色包边怎样贴着弧线转弯。内侧的红斑和绿线都在这道窄边前收住。",
        "Trace the beige rim around the curve. Red and green stitches stop just inside it.",
        "Segui il bordo beige lungo la curva. I punti rossi e verdi si fermano appena prima del margine.")),
    "CAB02": .init(
      direction: .init(0.548, 0.452,
        "顺着粉色主脉向外看。宽脉上的横针渐渐缩短，细脉只剩一道粉线。",
        "Follow a pink vein outwards. The stitches across it shorten until only a fine pink line remains.",
        "Segui una nervatura rosa verso l’esterno. I punti trasversali si accorciano fino a lasciare una linea sottile."),
      colour: .init(0.480, 0.518,
        "粉脉两侧交错着白线和浅绿线。缓缓移动光线，看哪一侧先亮起来。",
        "White and pale green stitches alternate beside the pink veins. Move the light slowly. Which side brightens first?",
        "Ai lati delle nervature rosa si alternano bianco e verde chiaro. Muovi la luce. Quale lato si illumina per primo?"),
      border: .init(0.697, 0.530,
        "两片叶在这里交叠。近处的绿边由一排紧密的短针围成，挡住了后面的粉脉。",
        "A row of close green stitches edges the nearer leaf, hiding part of the pink vein behind it.",
        "Una fila di punti verdi ravvicinati orla la foglia in primo piano e copre parte della nervatura rosa sul retro.")),
    "CAC03": .init(
      direction: .init(0.514, 0.452,
        "看两条绿脉之间的白线。每到下一个扇形区域，针脚就转向另一侧。",
        "Look at the white stitches between green veins. Their angle changes from one fan to the next.",
        "Osserva i punti bianchi tra le nervature verdi. La loro inclinazione cambia da un ventaglio all’altro."),
      colour: .init(0.447, 0.506,
        "深绿细线在乳白底上分叉，旁边几针黄绿把粗脉的颜色带进叶面。",
        "Dark green lines fork over cream. Yellow-green stitches carry the colour of the thicker vein into the leaf.",
        "Sull’avorio si biforcano linee verde scuro. I punti verde lime riprendono il colore della nervatura più larga."),
      border: .init(0.778, 0.564,
        "两道浅绿边渐渐靠拢。沿下缘看，绿线一长一短地伸进白色针脚。",
        "Two pale green borders converge. Along the lower one, green stitches reach into the white at uneven lengths.",
        "I due bordi verde chiaro si avvicinano. In basso i punti verdi entrano nel bianco a lunghezze diverse.")),
    "ALA04": .init(
      direction: .init(0.470, 0.464,
        "从灰绿叶脉看向粉色叶面。脉旁的线顺着弧度走，粉色短针则斜斜排开。",
        "Follow the grey-green vein into the pink. The threads by the vein curve with it, while the pink stitches lie at an angle.",
        "Segui la nervatura grigioverde verso il rosa. I fili vicini seguono la curva, i punti rosa si dispongono in diagonale."),
      colour: .init(0.582, 0.551,
        "深绿斑纹的两端渐细。放大看，粉色针脚从几束深线之间穿过。",
        "The dark green marks taper at both ends. Zoom in to find pink stitches between the dark strands.",
        "Le chiazze verde scuro si assottigliano alle estremità. Ingrandisci per trovare i punti rosa tra i fili scuri."),
      border: .init(0.669, 0.466,
        "沿粉色凹口转一圈。内弯的针脚挤得很近，到了圆角外侧又呈扇形散开。",
        "Trace the pink notch. Stitches crowd together on the inside bend and fan out around the rounded tip.",
        "Segui l’incavo rosa. I punti si stringono nella curva interna e si aprono a ventaglio attorno alla punta.")),
    "BEB05": .init(
      direction: .init(0.601, 0.407,
        "细细的珊瑚色线从一点向外放射。沿其中一条看，浅色针脚在两侧斜着排开。",
        "Coral lines radiate from a single point. Follow one and compare the slant of the pale stitches on either side.",
        "Da un punto si irradiano linee corallo. Seguine una e confronta l’inclinazione dei punti chiari sui due lati."),
      colour: .init(0.353, 0.553,
        "黑色底上留着尖尖的缺口。浅蓝和淡粉的线束在尖端交错，远看连成一片。",
        "Pointed gaps reveal the black ground. Pale blue and blush stitches mingle at their tips and merge from a distance.",
        "Negli spazi appuntiti affiora il fondo nero. I punti azzurri e rosa si mescolano alle estremità e da lontano si fondono."),
      border: .init(0.230, 0.616,
        "贴着边看，黑色细段夹在粉色包边之间，和叶面的深色缺口相接。",
        "Look along the rim for short black sections between pink stitches, aligned with the dark gaps inside.",
        "Lungo il bordo rosa cerca i brevi tratti neri in corrispondenza degli spazi scuri sulla foglia.")),
    "BEA06": .init(
      direction: .init(0.540, 0.441,
        "黄绿主脉在交点处分开。跟着一条细脉走，留意深绿底上的线束怎样随它转向。",
        "Follow a yellow-green vein from the fork. Notice how the dark green threads beside it change direction.",
        "Segui una nervatura verde lime dalla biforcazione. Nota come cambiano direzione i fili verde scuro accanto."),
      colour: .init(0.404, 0.476,
        "看粉色针脚之间露出的深绿色细缝，再找找米白圆斑里紧密并排的短线。",
        "Find the dark green slivers between pink stitches, then the close rows of ivory inside each spot.",
        "Cerca le fessure verde scuro tra i punti rosa, poi le file compatte di fili avorio dentro le macchie."),
      border: .init(0.626, 0.583,
        "两片叶的夹角处，前叶的包边从深绿突然转成粉色，针脚仍紧贴着同一条弧线。",
        "Where the leaves meet, the front rim switches from dark green to pink. Both colours follow the same curve.",
        "All’incrocio delle foglie il bordo anteriore passa dal verde scuro al rosa. I punti seguono la stessa curva.")),
    "BEB07": .init(
      direction: .init(0.595, 0.415,
        "沿墨绿色脉络从叶心往外看。两侧浅色针脚的倾角不同，移动光线看明暗如何交替。",
        "Follow a dark vein out from the centre. Move the light across the angled stitches on either side to see the highlights shift.",
        "Segui una nervatura scura dal centro. Muovi la luce sui punti inclinati ai due lati e osserva come cambiano i riflessi."),
      colour: .init(0.438, 0.534,
        "粉色从叶心向外渐淡，米白和嫩绿的短线夹在中间。边缘还有一颗饱满的粉斑。",
        "Pink fades out from the centre among ivory and lime stitches. Look for a deeper pink spot near the edge.",
        "Il rosa sfuma dal centro tra punti avorio e verde chiaro. Cerca una macchia rosa più intensa vicino al bordo."),
      border: .init(0.715, 0.493,
        "看叶缘两个小波峰之间。深色细脉伸到凹处，把粉色短针分成一簇一簇。",
        "Look between two scallops. Thin dark veins reach the dips, dividing the pink stitches into clusters.",
        "Guarda tra due ondulazioni. Le nervature scure arrivano agli incavi e separano i punti rosa in ciuffi.")),
    "BEB08": .init(
      direction: .init(0.591, 0.453,
        "从可可色叶心沿细脉看出去。每块扇形里的棕色针脚都朝着不同方向铺开。",
        "Trace a fine vein from the cocoa centre. Brown stitches spread in a different direction in each wedge.",
        "Segui una nervatura dal centro color cacao. I punti marroni si aprono in direzioni diverse in ogni spicchio."),
      colour: .init(0.577, 0.526,
        "乳白色斑块跨过棕色和黄绿色的交界。看白线在深浅两边显出怎样的轮廓。",
        "Cream patches cross the boundary between brown and lime. Compare their outlines against the two colours.",
        "Le chiazze color crema attraversano il confine tra marrone e verde lime. Confronta i contorni sui due colori."),
      border: .init(0.208, 0.552,
        "顺着起伏的棕边，看细脉在哪里接入包边。黄绿色绣线在接点两侧逐渐变短。",
        "Follow the wavy brown edge to a vein. Yellow-green stitches shorten on either side of the junction.",
        "Segui il bordo marrone ondulato fino a una nervatura. I punti verde lime si accorciano ai lati dell’incrocio.")),
    "ANA09": .init(
      direction: .init(0.603, 0.418,
        "看叶心下方的白色主脉。短针一排排横跨主脉，向两侧分出的细线越来越窄。",
        "Under the notch, short stitches run across the white midrib. The lines branching off it grow finer.",
        "Sotto l’incavo i punti corti attraversano la nervatura bianca. Le ramificazioni laterali si fanno più sottili."),
      colour: .init(0.344, 0.570,
        "从象牙白的粗脉沿支脉看，亮线渐渐隐入深绿绒面。斜着打光再找一次。",
        "Follow the pale side veins as they fade into the deep green nap. Try finding them again with light from the side.",
        "Segui le nervature chiare mentre sfumano sulla superficie vellutata verde scuro. Cercale di nuovo con la luce di lato."),
      border: .init(0.246, 0.658,
        "看叶尖两侧的深绿包边。它与叶面同色，移动光线就能分辨出细密的一圈横针。",
        "The dark green rim matches the leaf. Move the light along the tip to pick out a fine row of crosswise stitches.",
        "Il bordo ha lo stesso verde scuro della foglia. Muovi la luce lungo la punta per distinguere i punti trasversali.")),
    "BEC10": .init(
      direction: .init(0.655, 0.458,
        "酒红细脉两侧有一串白色短线。顺着它们看，短线和旁边成片的白斑方向不同。",
        "Follow the short white dashes along a burgundy vein. Compare their direction with the stitches in the larger spots.",
        "Segui i trattini bianchi lungo una nervatura bordeaux. Confronta la loro direzione con i punti delle macchie più grandi."),
      colour: .init(0.312, 0.560,
        "同一片银白色斑纹，从深紫底延伸到绿色区域。放大看，斑纹之间还留着细细的底色。",
        "Silvery marks spread from purple into green. Zoom in to find narrow strips of both colours between the spots.",
        "Le macchie argentee passano dal viola al verde. Ingrandisci per vedere i sottili intervalli di colore tra le macchie."),
      border: .init(0.177, 0.588,
        "紧挨酒红包边，白斑变成几粒小点。看边缘的短针怎样贴着每个小弯转向。",
        "Beside the burgundy rim, white patches become tiny dots. Follow the short edge stitches around each bend.",
        "Accanto al bordo bordeaux le chiazze diventano puntini bianchi. Segui i punti corti lungo ogni curva.")),
    "BEA11": .init(
      direction: .init(0.495, 0.431,
        "沿暗红细脉向下看。蓝线顺着叶脉斜铺，旁边的白色针脚却朝另一边倾斜。",
        "Follow the dark red vein downwards. Blue stitches slant along the vein, while the white ones lean the other way.",
        "Segui verso il basso la nervatura rosso scuro. I punti blu si inclinano lungo la vena, quelli bianchi nel verso opposto."),
      colour: .init(0.552, 0.512,
        "白斑之间的蓝色通道一会儿窄、一会儿宽。移动光线，看蓝色线束在哪儿最亮。",
        "The blue channel between the white patches narrows and widens. Move the light to see where the blue threads gleam.",
        "Tra le macchie bianche la fascia blu si allarga e si restringe. Muovi la luce per vedere dove brillano i fili blu."),
      border: .init(0.605, 0.564,
        "蓝色针脚到边缘逐渐变暗。顺着近黑色的细边，找两处向外突出的尖角。",
        "Blue stitches darken towards the edge. Trace the nearly black rim to find two small projecting points.",
        "I punti blu si scuriscono verso il margine. Segui il bordo quasi nero e cerca due piccole punte sporgenti.")),
    "BEB12": .init(
      direction: .init(0.579, 0.463,
        "橙色细线从中心向外分开。放大看，白色针脚顺着每个缺口斜向深紫色叶心。",
        "Orange lines radiate from the centre. Look at the white stitches angling into each notch in the dark purple star.",
        "Dal centro si aprono linee arancioni. Osserva i punti bianchi inclinati verso gli incavi della stella viola scuro."),
      colour: .init(0.396, 0.525,
        "橙色线从深紫穿进白色时，旁边仍跟着一线深色。沿这条细线找找分叉。",
        "As orange crosses from purple into white, a dark line runs beside it. Follow it to a fork.",
        "Nel passaggio dal viola al bianco una linea scura affianca il filo arancione. Seguila fino a una biforcazione."),
      border: .init(0.788, 0.520,
        "淡紫圆点和深紫包边只隔几针。挪动光线，比较圆点和弧形边缘的反光。",
        "Only a few stitches separate the lilac dots from the purple rim. Move the light and compare their reflections.",
        "Pochi punti separano le macchie lilla dal bordo viola. Muovi la luce e confronta i riflessi sui due ricami.")),
    "BEB13": .init(
      direction: .init(0.452, 0.458,
        "沿橙色细脉看向叶心。深紫针脚贴着它转折，在交点附近收成尖角。",
        "Trace an orange vein towards the centre. Dark purple stitches turn alongside it and form sharp points near the junction.",
        "Segui una nervatura arancione verso il centro. I punti viola scuro la affiancano e formano punte vicino all’incrocio."),
      colour: .init(0.630, 0.402,
        "从粉色叶心走向外侧，长短不同的白线逐渐增多，粉色仍从线束之间露出来。",
        "White stitches of different lengths grow more frequent away from the pink centre. Pink still shows between them.",
        "Dal centro rosa verso l’esterno aumentano i punti bianchi di lunghezze diverse. Tra i fili affiora ancora il rosa."),
      border: .init(0.771, 0.434,
        "深紫包边顺着波浪起伏。每处粉点旁都有一小片深色，留意它与绿线的交界。",
        "The purple rim follows each wave. Beside each pink dot, look for a dark patch where it meets the green stitches.",
        "Il bordo viola segue le onde. Accanto a ogni punto rosa cerca la zona scura che incontra i fili verdi.")),
    "CAB14": .init(
      direction: .init(0.515, 0.469,
        "从叶心沿奶白色主脉向下看。旁边几排淡粉针脚顺着分叉转向，排成窄窄的扇形。",
        "Follow the cream midrib down from the centre. Rows of pale pink stitches turn at the forks and form narrow fans.",
        "Dal centro segui la nervatura crema verso il basso. Le file rosa pallido cambiano verso ai bivi e formano ventagli stretti."),
      colour: .init(0.439, 0.512,
        "深粉短线散落在浅粉和白色之间。放大看，一块粉斑里也夹着几针白色。",
        "Deep pink dashes lie among pale pink and white. Zoom in to find white stitches inside a pink spot.",
        "Trattini rosa intenso spiccano tra rosa chiaro e bianco. Ingrandisci e cerca i punti bianchi dentro una macchia rosa."),
      border: .init(0.708, 0.548,
        "浅绿包边在凹处转向。长短相间的绿色针脚从边缘伸进白底，像一排细齿。",
        "The pale green rim turns at the notch. Long and short green stitches extend into the white like tiny teeth.",
        "Il bordo verde chiaro curva nell’incavo. Punti verdi lunghi e corti entrano nel bianco come piccoli denti.")),
    "ANA15": .init(
      direction: .init(0.535, 0.404,
        "在叶心下方找酒红色主脉。横向的短针一排紧挨一排，到了支脉上就窄了许多。",
        "Find the burgundy midrib below the notch. Its dense rows of crosswise stitches narrow sharply on the side veins.",
        "Cerca la nervatura bordeaux sotto l’incavo. Le file fitte di punti trasversali si restringono sulle vene laterali."),
      colour: .init(0.403, 0.491,
        "从暗红的细脉看到近黑的叶面。转动光线，留意脉旁绒面上浮现的浅灰亮带。",
        "Move the light from the red vein across the almost black leaf. Look for soft grey highlights in the nap.",
        "Sposta la luce dalla nervatura rossa sulla foglia quasi nera. Cerca i riflessi grigi sulla superficie vellutata."),
      border: .init(0.362, 0.539,
        "两片叶在这里交叠。跟着偏紫的窄边往下看，它把前后两层近黑色的叶面分开。",
        "Follow the narrow violet rim downwards. It separates the two overlapping surfaces that are almost black.",
        "Segui verso il basso il sottile bordo violaceo. Separa le superfici quasi nere delle due foglie sovrapposte.")),
    "CAB16": .init(
      direction: .init(0.508, 0.402,
        "几条浅色叶脉在顶端汇合。夹在中间的粉色针脚顺着各自的扇面向外展开。",
        "Pale veins meet at the top. Pink stitches between them fan out in slightly different directions.",
        "Le nervature chiare si incontrano in alto. I punti rosa tra loro si aprono a ventaglio in direzioni diverse."),
      colour: .init(0.507, 0.534,
        "看绿线划出的细小格子。每一格里都有深粉、浅粉和奶白色的短线相互交错。",
        "Look inside the small cells outlined in green. Deep pink, blush and cream stitches mingle in each one.",
        "Guarda nelle piccole celle delineate in verde. In ognuna si intrecciano punti rosa intenso, rosa pallido e crema."),
      border: .init(0.848, 0.541,
        "顺着粉色波浪边向下看，贴在旁边的绿线时而靠近包边，时而分叉伸向叶脉。",
        "Trace the pink waves downwards. A fine green line follows the rim, then branches towards the veins.",
        "Segui le onde rosa verso il basso. Una linea verde costeggia il bordo e poi si ramifica verso le nervature.")),
    "ANA17": .init(
      direction: .init(0.414, 0.349,
        "沿长叶的白色中脉往下看。横针在分叉口向两侧伸出，细脉沿弧线逐渐变窄。",
        "Follow the white midrib down the long leaf. Stitches reach out at the forks and the side veins taper as they curve.",
        "Segui la nervatura bianca lungo la foglia. I punti si allargano alle biforcazioni e le vene laterali si assottigliano in curva."),
      colour: .init(0.622, 0.435,
        "顺着白色侧脉找几段黄绿色短线。深绿底色从短线之间透出，让细脉看起来时断时续。",
        "Find yellow-green dashes along the white veins. Deep green shows through the gaps, breaking the fine lines into segments.",
        "Cerca i trattini gialloverdi sulle vene bianche. Il verde scuro affiora negli intervalli e divide le linee in segmenti."),
      border: .init(0.282, 0.680,
        "沿长弧看那道同色包边。把光移到一侧，比较窄边和深绿叶面的亮度。",
        "Trace the matching green rim along the long curve. Move the light to one side and compare the rim with the leaf surface.",
        "Segui il bordo verde lungo la curva. Sposta la luce di lato e confronta la luminosità del bordo con quella della foglia.")),
  ]
}

// Visual observations from the approved embroidery plates. An entry belongs
// to one view of a piece, not to the botanical species or a manufacturing recipe.
struct StitchSample: Identifiable {
  let id: String
  let note: Translation
  init(_ sku: String, _ zh: String, _ en: String, _ it: String) {
    id = sku
    note = ["zh": zh, "en": en, "it": it]
  }
}

enum StitchTheme: Int, CaseIterable, Identifiable, Codable {
  // These values are persisted only when a themed exhibition is chosen.
  case spots = 0, veins = 1, rays = 2, edges = 3, blocks = 4
  var id: Int { rawValue }
  var label: Translation {
    switch self {
    case .spots: ["zh":"斑点", "en":"Spots", "it":"Macchie"]
    case .veins: ["zh":"叶脉", "en":"Veins", "it":"Venature"]
    case .rays: ["zh":"放射纹", "en":"Rays", "it":"Raggi"]
    case .edges: ["zh":"叶缘", "en":"Edges", "it":"Bordi"]
    case .blocks: ["zh":"色块", "en":"Blocks", "it":"Blocchi"]
    }
  }

  // Order the neighbours deliberately, e.g. two different scales of red
  // flecks, or the same pale thread against a heart and an elongated leaf.
  private static let plates: [Self:[StitchSample]] = [
    .spots: [
      .init("CAB01", "绯红的短线凑成一簇，尖端散进象牙白的底色里。",
            "Short scarlet stitches form tufts. Their tips scatter into the ivory ground.",
            "I punti scarlatti si raccolgono in ciuffi. Le punte si disperdono sul fondo avorio."),
      .init("CAB14", "沿浅色叶脉往外看，粉斑之间露着细细的白线。",
            "Follow a pale vein outwards. Fine white threads show between the pink flecks.",
            "Segui una venatura chiara verso il bordo. Tra le macchie rosa affiorano sottili fili bianchi."),
      .init("BEA06", "浅色圆点横跨粉绿两侧，在深绿底上尤其清楚。",
            "Pale dots cross from pink to green. They stand out most on the dark green.",
            "I pois chiari passano dal rosa al verde. Sul verde scuro risaltano di più."),
      .init("BEC10", "银白小点有的挨在一起，有的被深色叶脉隔开。",
            "Some silver dots touch. Dark veins separate others into small groups.",
            "Alcuni puntini argentei si toccano. Le venature scure ne separano altri in piccoli gruppi."),
      .init("BEA11", "白斑的边界随针脚起伏，几处已经连成一片。",
            "Stitches give the white spots uneven contours. Several spots run together.",
            "I punti danno alle macchie bianche un profilo irregolare. Alcune si fondono tra loro.")
    ],
    .veins: [
      .init("CAB02", "粉线从叶心分叉，越靠近绿色包边，分支越细。",
            "Pink veins fork at the centre and taper as they approach the green border.",
            "Le venature rosa si diramano dal centro e si assottigliano verso il bordo verde."),
      .init("CAC03", "绿色支脉彼此相接，把浅色绣面分成小格。",
            "Green branches meet to divide the pale stitching into little cells.",
            "Le ramificazioni verdi si incontrano e dividono il ricamo chiaro in piccole celle."),
      .init("BEB07", "深色叶脉从一点向外伸展，浅粉色藏在分叉之间。",
            "Dark veins spread from one point. Look for pale pink between the forks.",
            "Le venature scure partono da un punto. Tra le biforcazioni si intravede il rosa chiaro."),
      .init("BEB13", "深色线从叶心伸出，向外渐渐换成粉红细线。",
            "Dark lines leave the centre and give way to fine pink threads further out.",
            "Dal centro partono linee scure che lasciano spazio a sottili fili rosa."),
      .init("CAB16", "浅色主脉在粉底上展开，细小的支脉连起相邻两道线。",
            "Pale veins fan across the pink ground. Fine branches bridge the gaps.",
            "Le venature chiare si aprono sul fondo rosa. I rametti sottili collegano le linee vicine."),
      .init("ANA15", "酒红线贴着近黑的绣面。侧脉拐弯处，黑线的光泽也跟着变。",
            "Wine-red veins cross nearly black stitching. The sheen shifts where a side vein bends.",
            "Le venature bordeaux attraversano il fondo quasi nero. La lucentezza cambia nelle curve."),
      .init("ANA09", "宽白脉从心形凹口向下延伸，左右两侧伸出弧形小枝。",
            "A broad white vein runs down from the notch. Curved branches reach to either side.",
            "Una larga venatura bianca scende dall’incavo. I rami si incurvano ai due lati."),
      .init("ANA17", "浅色主脉沿长叶一路向下，细支脉斜着伸向两边。",
            "A pale vein runs down the long blade. Fine branches angle out to either side.",
            "Una venatura chiara percorre la lunga foglia. I rami sottili si allungano in diagonale.")
    ],
    .rays: [
      .init("BEB05", "从细线交会处向外看，深棕色条纹在银灰色之间展开。",
            "Start where the fine lines meet. Dark brown rays spread between silver-grey panels.",
            "Parti dall’incrocio dei fili sottili. Raggi marrone scuro si aprono tra zone grigio argento."),
      .init("BEB13", "叶心像一颗小星。每道深色尖角都嵌进粉色针脚里。",
            "The centre forms a small star. Each dark point slips into the pink stitches.",
            "Al centro si forma una stella. Ogni punta scura si inserisce tra i punti rosa."),
      .init("BEB12", "橙色细线穿过深紫色叶心，尖端停在银白色里。",
            "Fine orange lines cross the deep purple centre and end in the silvery white.",
            "Linee arancioni attraversano il centro viola scuro e si perdono nel bianco argenteo."),
      .init("BEB07", "沿着深色线绕叶心看一圈，每两道线之间的开口都不同。",
            "Trace the dark rays around the centre. The gap between each pair varies.",
            "Segui i raggi scuri intorno al centro. La distanza cambia da una coppia all’altra."),
      .init("CAB16", "叶心靠近上方凹口，浅色线从这里向下铺成一把扇。",
            "The rays start near the upper notch and fan down in pale threads.",
            "I fili chiari partono vicino all’incavo superiore e si aprono a ventaglio verso il basso.")
    ],
    .edges: [
      .init("ALA04", "沿浅粉色包边走过深凹口，看细线怎样绕过尖角。",
            "Follow the pink edging into a deep notch and around the sharp turns.",
            "Segui il bordo rosa dentro un’incisione profonda e intorno alle punte."),
      .init("BEB08", "可可色包边贴着波浪起伏，长短不一的深色针脚探入嫩绿。",
            "Cocoa edging follows the waves. Dark stitches of uneven length reach into the green.",
            "Il bordo cacao segue le onde. Punti scuri di lunghezza diversa entrano nel verde chiaro."),
      .init("BEB12", "深紫色的波浪边上，浅粉线一小簇一小簇地隆起。",
            "Small tufts of pale pink rise along the wavy purple border.",
            "Sul bordo viola ondulato spuntano piccoli ciuffi di filo rosa chiaro."),
      .init("BEB13", "一圈深线围着浅粉绣面，粉色小点落在叶缘的转弯处。",
            "Dark thread outlines the pale pink stitching. Pink dots mark turns in the border.",
            "Un filo scuro contorna il ricamo rosa chiaro. I puntini rosa segnano le curve del bordo."),
      .init("BEB05", "粉色针脚排在外沿，深色尖角从里面穿插进来。",
            "Pink stitches line the rim. Dark points cut into them from inside.",
            "I punti rosa corrono lungo il bordo. Punte scure si insinuano tra loro dall’interno."),
      .init("BEB07", "叶脉一直伸到起伏的绿边，粉点落在相邻两道脉之间。",
            "The veins reach the rippled green edge. Pink dots sit between them.",
            "Le venature arrivano al bordo verde ondulato. Negli intervalli si vedono puntini rosa."),
      .init("CAB14", "绿色细边拐入浅弯，一排长短交错的绿线接上白底。",
            "A fine green rim curves inwards. Stitches of different lengths meet the white ground.",
            "Un sottile bordo verde si incurva. Punti di lunghezza diversa incontrano il fondo bianco.")
    ],
    .blocks: [
      .init("ALA04", "主脉一侧铺满浅粉，另一侧露出深绿和粉色交错的细线。",
            "Solid pink fills one side of the main vein. On the other, green and pink threads mingle.",
            "Il rosa riempie un lato della venatura principale. Sull’altro si alternano fili verdi e rosa."),
      .init("BEA06", "粉绿两块在叶心相遇，浅色圆点把两侧连了起来。",
            "Pink meets green at the centre. Pale dots carry the pattern across the divide.",
            "Il rosa incontra il verde al centro. I pois chiari uniscono le due zone."),
      .init("BEA11", "浓蓝底上留出大片白色，交界处能看见一针针蓝线。",
            "Broad white patches break up the blue. Look for individual blue stitches at the join.",
            "Grandi zone bianche interrompono il blu. Sul confine si distinguono i singoli punti blu."),
      .init("BEC10", "沿酒红色叶脉往外看，成片的梅紫色逐渐让位给银绿斑块。",
            "Follow the wine-red veins outwards as plum gives way to patches of silvery green.",
            "Segui le venature bordeaux verso l’esterno. Il viola prugna lascia spazio al verde argenteo."),
      .init("BEB08", "叶心的红褐色伸进黄绿底色，交界处夹着几块奶白。",
            "Russet reaches from the centre into yellow-green, with flecks of cream at the join.",
            "Il bruno rossastro si allunga dal centro nel verde giallo, tra piccole chiazze color crema.")
    ]
  ]
  var exhibitionTitle: Translation {
    switch self {
    case .spots: ["zh":"星点之间", "en":"Between the Dots", "it":"Tra i puntini"]
    case .veins: ["zh":"叶脉的路径", "en":"Paths of the Veins", "it":"Sentieri di venature"]
    case .rays: ["zh":"从叶心出发", "en":"From the Centre", "it":"Dal centro della foglia"]
    case .edges: ["zh":"沿着叶缘", "en":"Along the Edge", "it":"Lungo il bordo"]
    case .blocks: ["zh":"色彩相遇处", "en":"Where Colours Meet", "it":"Dove i colori si incontrano"]
    }
  }

  // The atlas and the exhibition follow the same sequence of embroidered
  // works. Resolve by product code, independent of catalogue position.
  func sequence(skus: [String]) -> [Int] {
    samples.compactMap { skus.firstIndex(of: $0.id) }
  }
  var samples: [StitchSample] { Self.plates[self] ?? [] }
  func sample(_ sku: String) -> StitchSample? { samples.first { $0.id == sku } }
  static func themes(for sku: String) -> [Self] { allCases.filter { $0.sample(sku) != nil } }
}

// A topic keeps its pair during a visit. Only the right plate changes on
// thumbnail selection. Swapping the pair makes the other work the reference.
struct StitchPair: Equatable {
  let theme: StitchTheme
  private(set) var left, right: String
  init(_ theme: StitchTheme, anchor: String) {
    self.theme = theme
    let ids = theme.samples.map(\.id)
    let i = ids.firstIndex(of: anchor) ?? 0
    left = ids[i]
    right = ids[(i + 1) % ids.count]
  }
  mutating func select(_ sku: String) {
    guard sku != left, theme.sample(sku) != nil else { return }
    right = sku
  }
  mutating func step(_ direction: Int) {
    let ids = theme.samples.map(\.id).filter { $0 != left }
    guard let i = ids.firstIndex(of: right), direction == 1 || direction == -1 else { return }
    right = ids[(i + direction + ids.count) % ids.count]
  }
  mutating func exchange() { (left, right) = (right, left) }
}

// These tags describe the pictured leaves and embroidery. They are visual
// cues, independent of species identification and manufacturing methods.
enum LeafForm: CaseIterable {
  case heart, offset, narrow, lobed, wavy, curled
  var label: Translation {
    switch self {
    case .heart: ["zh":"心形叶", "en":"Heart-shaped", "it":"Cuoriforme"]
    case .offset: ["zh":"偏心叶", "en":"Asymmetric", "it":"Asimmetrica"]
    case .narrow: ["zh":"狭长叶", "en":"Elongated", "it":"Allungata"]
    case .lobed: ["zh":"深裂叶", "en":"Deep lobes", "it":"Lobi profondi"]
    case .wavy: ["zh":"波浪边", "en":"Wavy edge", "it":"Bordo ondulato"]
    case .curled: ["zh":"卷曲叶基", "en":"Curled base", "it":"Base avvolta"]
    }
  }
}

enum ThreadTrait: CaseIterable {
  case across, fork, turn, blend, dot, rim
  var label: Translation {
    switch self {
    case .across: ["zh":"横针绣脉", "en":"Across veins", "it":"Punti trasversali"]
    case .fork: ["zh":"细线分枝", "en":"Fine branches", "it":"Rami sottili"]
    case .turn: ["zh":"分区转向", "en":"Shifting angles", "it":"Cambi di verso"]
    case .blend: ["zh":"交错配色", "en":"Interlaced hues", "it":"Colori intrecciati"]
    case .dot: ["zh":"点状绣纹", "en":"Stitched dots", "it":"Pois ricamati"]
    case .rim: ["zh":"随形包边", "en":"Shaped edging", "it":"Bordo sagomato"]
    }
  }
  var lesson: Translation {
    switch self {
    case .across:
      ["zh":"沿主脉看，短针一排排横跨脉线。每针跨得越短，叶脉就显得越细。",
       "en":"Look across the midrib. Rows of stitches span its width. As each stitch shortens, the vein tapers.",
       "it":"I punti attraversano la nervatura centrale in file serrate. Dove si accorciano, la nervatura si assottiglia."]
    case .fork:
      ["zh":"在交点选一根细线往外追。分枝的角度和间距，决定了两道叶脉之间能容下多宽的色块。",
       "en":"Follow one fine thread out of a fork. The angle and spacing of the branches frame the patches of colour between them.",
       "it":"Segui un filo sottile dalla biforcazione. L’angolo e la distanza fra i rami delimitano le zone di colore."]
    case .turn:
      ["zh":"隔着一条叶脉比较两边的针脚。绣线的倾角一变，接住光的那一面也会变。",
       "en":"Compare the stitches on either side of a vein. A change in the angle of the threads shifts the patch that catches the light.",
       "it":"Confronta i punti ai lati di una nervatura. Quando cambia l’inclinazione dei fili, cambia anche la zona che riflette la luce."]
    case .blend:
      ["zh":"找两种颜色交接的地方。长短不同的线头伸进对方的色块，远看像一层柔和的过渡。",
       "en":"Look where two colours meet. Threads of unequal length reach into the neighbouring colour and soften the boundary from a distance.",
       "it":"Osserva dove si incontrano due colori. I fili di lunghezza diversa entrano nella zona vicina e da lontano sfumano il confine."]
    case .dot:
      ["zh":"从小点看到大斑。几针就能围出一个亮点，线束增多、方向改变，轮廓也随之展开。",
       "en":"Move from a dot to a patch. A few stitches make a pinprick of light. More groups of stitches at different angles broaden the outline.",
       "it":"Passa da un puntino a una macchia. Bastano pochi punti per un tocco di luce. Gruppi di fili con inclinazioni diverse ne ampliano il profilo."]
    case .rim:
      ["zh":"顺着包边绕过一个转角。短针内侧挨得紧，外侧逐渐散开，一条窄边就能沿着叶形转弯。",
       "en":"Trace the edging around a bend. Short stitches sit close together inside the curve and spread out along the outer arc.",
       "it":"Segui il bordo lungo una curva. I punti corti si stringono all’interno della piega e si aprono a ventaglio verso l’esterno."]
    }
  }
}

struct PieceTraits {
  let forms: [LeafForm]
  let threads: [ThreadTrait]
  let cue: Translation
  private let stops: [ThreadTrait: StitchStop]
  func stop(for trait: ThreadTrait) -> StitchStop? { stops[trait] }
  private init(_ forms: [LeafForm], _ a: (ThreadTrait, StitchStop), _ b: (ThreadTrait, StitchStop),
               _ zh: String, _ en: String, _ it: String) {
    self.forms = forms
    threads = [a.0,b.0]
    stops = [a.0:a.1, b.0:b.1]
    cue = ["zh":zh, "en":en, "it":it]
  }

  // The cue identifies the finished piece. The leaf-form tab separately
  // points to the numbered photograph in the original botanical album.
  static let pieces: [String: Self] = [
    "CAB01": Self([.heart], (.across,.direction), (.blend,.colour),
      "先看奶白叶心。红脉像一把撑开的伞，散落的红斑则一路越过绿白分界。",
      "Start at the ivory centre. Red veins open like umbrella ribs, while scarlet flecks spill across the green and white.",
      "Parti dal centro avorio. Le nervature si aprono come stecche di un ombrello e gli spruzzi rossi attraversano il confine fra verde e bianco."),
    "CAB02": Self([.heart], (.across,.direction), (.rim,.border),
      "同样是浅底红脉，这一款把粉色留在叶脉上，脉间的白一直铺到浅绿窄边。",
      "Here the pink stays on the veins. The white between them reaches almost to the narrow green rim.",
      "Qui il rosa segue le nervature. Fra una e l’altra il bianco arriva quasi al sottile margine verde."),
    "CAC03": Self([.heart], (.turn,.direction), (.fork,.colour),
      "沿尖端往回找，细绿线把乳白底分成小格。越靠近叶心，格子的边线越粗。",
      "Work back from the tip. Green lines divide the creamy ground into cells with thicker sides towards the centre.",
      "Risali dalla punta. Le linee verdi dividono il fondo crema in celle dai contorni più spessi verso il centro."),
    "ALA04": Self([.lobed], (.rim,.border), (.blend,.colour),
      "沿粉边走一圈，最深的几道凹口指向中脉。后叶的深绿从缺口间露出来。",
      "Follow the pink rim. The deepest cuts point towards the midrib and reveal dark green on the leaf behind.",
      "Segui il bordo rosa. Le incisioni più profonde puntano verso la costa centrale e lasciano intravedere il verde scuro della foglia dietro."),
    "BEB05": Self([.offset], (.fork,.direction), (.blend,.colour),
      "从细线相遇处向外看，银灰色的尖楔插进深色放射纹，外圈才浮出一圈粉。",
      "Silver-grey wedges cut into the dark rays around the meeting point of the fine threads. Pink appears along the outer ring.",
      "Intorno all’incrocio dei fili sottili, spicchi grigio argento si insinuano fra i raggi scuri. Il rosa affiora sul bordo esterno."),
    "BEA06": Self([.offset,.narrow], (.dot,.colour), (.rim,.border),
      "三片斜垂的叶子上，深绿和粉色各占的面积不同。米白圆点跨过粉绿两色，把三片叶连在一起。",
      "The balance of pink and dark green varies across the three slanting leaves. Cream dots run across both pink and green, linking the three.",
      "Le proporzioni di rosa e verde scuro variano fra le tre foglie inclinate. I pois crema attraversano il rosa e il verde e le collegano."),
    "BEB07": Self([.offset], (.turn,.direction), (.blend,.colour),
      "从粉色叶心往外，深绿脉线把颜色分成几束。浅绿边里还藏着几枚小粉斑。",
      "Dark veins split the pink centre into fans. A few small pink flecks hide in the pale green margin.",
      "Le nervature scure dividono il centro rosa in ventagli. Nel margine verde chiaro si nascondono piccole macchie rosa."),
    "BEB08": Self([.wavy,.curled,.offset], (.turn,.direction), (.rim,.border),
      "可可色占了叶心，也绕回最外圈。夹在中间的抹茶绿沿着起伏的边缘忽宽忽窄。",
      "Cocoa brown fills the centre and returns at the rim. The band of matcha green between them widens and narrows with each wave.",
      "Il marrone cacao riempie il centro e ritorna sul bordo. La fascia verde matcha fra i due si allarga e si restringe a ogni onda."),
    "ANA09": Self([.heart], (.across,.direction), (.rim,.border),
      "宽圆的双叶上，白色主脉最亮。外侧几道细脉在深绿绒面里连出第二颗心。",
      "White midribs stand out on the two broad leaves. Fine outer veins trace a second heart in the dark green pile.",
      "Le coste bianche spiccano sulle due foglie larghe. Le vene esterne disegnano un secondo cuore nel velluto verde scuro."),
    "BEC10": Self([.offset,.wavy], (.dot,.border), (.turn,.direction),
      "两片叶上的银白色从大片碎成小点。靠近叶缘时，酒红细线在点与点之间穿行。",
      "Silver-white patches break into dots on both leaves. Near the edge, wine-red lines pass between the dots.",
      "Sulle due foglie le macchie bianco argento si dividono in puntini. Vicino al bordo scorrono sottili linee bordeaux fra un punto e l’altro."),
    "BEA11": Self([.offset], (.turn,.direction), (.dot,.colour),
      "先找两块白斑之间的蓝。越靠近细尖，蓝色越深，最后与外缘的深色连成一线。",
      "Find the blue between two white patches. Towards the slender tip it deepens and merges with the dark rim.",
      "Cerca il blu fra due macchie bianche. Verso la punta sottile si fa più intenso e si unisce al margine scuro."),
    "BEB12": Self([.curled,.offset], (.fork,.colour), (.dot,.border),
      "橙色细脉从紫色星心伸出，穿过大片银白。深紫边上的小圆点排成断续的一圈。",
      "Orange veins cross the silver ground from a purple star. Tiny dots form a broken ring along the deep violet rim.",
      "Da una stella viola le vene arancioni attraversano il fondo argentato. Piccoli pois formano un anello interrotto sul bordo viola scuro."),
    "BEB13": Self([.offset,.wavy], (.blend,.colour), (.rim,.border),
      "粉色星心向外渐渐变白。细看叶缘，深紫窄边与粉点之间还隔着一小段绿色。",
      "The pink star fades to white towards the outside. Look for touches of green between the pink dots and the thin purple rim.",
      "La stella rosa sfuma verso il bianco. Cerca i tocchi di verde fra i puntini rosa e il sottile margine viola."),
    "CAB14": Self([.heart], (.blend,.colour), (.rim,.border),
      "浅脉和奶白底几乎融在一起，粉红短斑因此格外醒目。叶肩之间留着细长的空隙。",
      "Pale veins nearly disappear into ivory, bringing out the short pink marks. A narrow gap separates the rounded lobes.",
      "Le venature chiare quasi scompaiono nell’avorio e risaltano i brevi tratti rosa. Una fessura sottile separa i lobi arrotondati."),
    "ANA15": Self([.heart], (.across,.direction), (.rim,.border),
      "近黑色的三片叶从酒红脉线处分出层次。找一找紫黑窄边盖住后叶红脉的地方。",
      "Wine-red veins distinguish the three nearly black leaves. Find the violet-black rim crossing a red vein on the leaf behind.",
      "Le vene bordeaux distinguono le tre foglie quasi nere. Cerca il bordo viola scuro che attraversa una vena rossa della foglia dietro."),
    "CAB16": Self([.heart], (.turn,.direction), (.blend,.colour),
      "奶白色从叶心向下铺成扇面。两道浅脉之间，绿色小格里填满深浅不同的粉色。",
      "Cream veins open downwards like a fan. Between them, tiny green cells hold several shades of pink.",
      "Le vene crema si aprono a ventaglio verso il basso. Fra loro, piccole celle verdi racchiudono diverse sfumature di rosa."),
    "ANA17": Self([.narrow], (.across,.direction), (.fork,.colour),
      "先看双叶之间的长缝。两道白脉顺着长弧落向叶尖，侧脉只伸出几根浅色细线。",
      "Find the long gap between the leaves. Two pale midribs curve down to the tips with just a few fine branches on either side.",
      "Cerca la lunga fessura fra le foglie. Le due coste chiare si incurvano verso le punte con poche sottili ramificazioni ai lati.")
  ]
}

enum TraitGroup: Int, CaseIterable {
  case form, pattern, thread
  var label: Translation {
    switch self {
    case .form: ["zh":"叶形", "en":"Shape", "it":"Forma"]
    case .pattern: ["zh":"纹样", "en":"Pattern", "it":"Motivo"]
    case .thread: ["zh":"工艺", "en":"Stitches", "it":"Ricamo"]
    }
  }
  var options: [PieceTag] {
    switch self {
    case .form: LeafForm.allCases.map(PieceTag.form)
    case .pattern: StitchTheme.allCases.map(PieceTag.pattern)
    case .thread: ThreadTrait.allCases.map(PieceTag.thread)
    }
  }
}

enum PieceTag: Hashable, Identifiable {
  case form(LeafForm), pattern(StitchTheme), thread(ThreadTrait)
  var id: Self { self }
  var group: TraitGroup {
    switch self {
    case .form: .form
    case .pattern: .pattern
    case .thread: .thread
    }
  }
  var label: Translation {
    switch self {
    case .form(let form): form.label
    case .pattern(let theme): theme.label
    case .thread(let thread): thread.label
    }
  }
  func matches(_ sku: String) -> Bool {
    switch self {
    case .form(let form): PieceTraits.pieces[sku]?.forms.contains(form) == true
    case .pattern(let theme): theme.sample(sku) != nil
    case .thread(let thread): PieceTraits.pieces[sku]?.stop(for: thread) != nil
    }
  }
}

// One choice per group. Counts for a replacement ignore only its own group.
// Work with indices so comparison and gallery identities stay unchanged.
struct TraitSelection: Equatable {
  private var values: [TraitGroup: PieceTag] = [:]
  init(_ tag: PieceTag? = nil) {
    if let tag { values[tag.group] = tag }
  }
  subscript(_ group: TraitGroup) -> PieceTag? { values[group] }
  var ordered: [PieceTag] { TraitGroup.allCases.compactMap { self[$0] } }
  mutating func toggle(_ tag: PieceTag) {
    values[tag.group] = self[tag.group] == tag ? nil : tag
  }
  func matches(_ sku: String) -> Bool { values.values.allSatisfy { $0.matches(sku) } }
  func replacing(with tag: PieceTag) -> Self {
    var next = self
    next.values[tag.group] = tag
    return next
  }
}

extension PieceTag {
  // A way of looking at the photograph, not a botanical diagnosis.
  var lesson: Translation {
    switch self {
    case let .thread(value): value.lesson
    case .form(.heart):
      ["zh":"先找两侧叶肩之间的凹口，再沿两道弧线走向叶尖。比较叶片从哪里开始收窄。",
       "en":"Start at the notch between the shoulders. Trace both curves towards the tip and notice where the blade begins to narrow.",
       "it":"Parti dall’incavo fra i lobi. Segui le curve verso la punta e osserva dove la lamina comincia a restringersi."]
    case .form(.offset):
      ["zh":"把中脉想成一道折痕。比较两边的叶肩，哪一边更宽，哪一边先收向叶尖？",
       "en":"Imagine folding the leaf along its midrib. Which shoulder is wider, and which side narrows first?",
       "it":"Immagina di piegare la foglia lungo la costa centrale. Quale lato è più ampio e quale si restringe prima?"]
    case .form(.narrow):
      ["zh":"从叶片中段沿两侧向下看。两条边保持相近的距离走了多远，才一起收成尖端？",
       "en":"Start halfway down the blade. How far do the edges run almost parallel before they meet at the tip?",
       "it":"Parti da metà foglia. Per quanto tratto i margini restano quasi paralleli prima di incontrarsi sulla punta?"]
    case .form(.lobed):
      ["zh":"从一处凹口向中脉看，再沿邻近的侧脉走回叶缘，找出两道凹口之间完整的叶瓣。",
       "en":"Look inwards from a notch, then follow a side vein back to the edge. Trace the entire lobe between two cuts.",
       "it":"Guarda dall’incavo verso la costa, poi segui una nervatura laterale fino al margine. Delinea il lobo fra le due incisioni."]
    case .form(.wavy):
      ["zh":"沿同一侧找相邻的两个波峰，再看它们之间的凹处。比较浅浪和大弯各自占了多长一段叶缘。",
       "en":"Find two neighbouring crests and the dip between them. Compare the length of a small ripple with that of a broad bend.",
       "it":"Trova due creste vicine e l’incavo che le separa. Confronta la lunghezza di una piccola onda con quella di una curva ampia."]
    case .form(.curled):
      ["zh":"从叶柄附近沿内侧的弧线找起，看看叶基在哪里转回叶面上方，再对照另一侧展开的宽度。",
       "en":"Trace the inner curve by the stalk. Where does the base turn back over the blade, and how far does the other side open?",
       "it":"Segui la curva interna vicino al picciolo. Dove si ripiega la base sulla lamina e quanto si apre l’altro lato?"]
    case .pattern(.spots):
      ["zh":"先看斑点之间露出的底色。空隙逐渐变窄时，几粒分开的点会在远处连成一块。",
       "en":"Look at the ground between spots. Where the gaps narrow, separate dots merge into a patch at a distance.",
       "it":"Guarda il fondo fra le macchie. Dove gli spazi si restringono, da lontano i puntini si fondono in una chiazza."]
    case .pattern(.veins):
      ["zh":"从主脉上选一道分叉，追到最细的一根线。它停在叶缘之前，还是与隔壁的支脉相接？",
       "en":"Pick a branch of the midrib and trace its finest line. Does it end short of the rim or join a neighbouring vein?",
       "it":"Scegli una diramazione e segui la linea più fine. Si ferma prima del bordo o si unisce a una venatura vicina?"]
    case .pattern(.rays):
      ["zh":"从叶心沿两道相邻的射线向外看。它们之间的扇面渐渐变宽，留意第一处换色的位置。",
       "en":"Follow two neighbouring rays from the centre. Find the first change of colour in the widening fan between them.",
       "it":"Segui due raggi vicini dal centro. Cerca il primo cambio di colore nel ventaglio che si allarga fra loro."]
    case .pattern(.edges):
      ["zh":"沿包边内侧走过一道弯。看看叶面上的色带在哪里贴近外缘，又从哪里退回去。",
       "en":"Trace the inside of a bend in the edging. Where does the band of colour approach the rim and where does it recede?",
       "it":"Segui l’interno di una curva del bordo. Dove si avvicina la fascia di colore al margine e dove se ne allontana?"]
    case .pattern(.blocks):
      ["zh":"找两种主色相接的地方。沿交界看过去，哪些地方由叶脉隔开，哪些地方有小色块跨到另一侧？",
       "en":"Find the meeting of two colours. Where does a vein separate them, and where do small patches cross the boundary?",
       "it":"Trova il confine fra due colori. Dove li separa una venatura e dove piccole macchie passano dall’altra parte?"]
    }
  }
}

// Each entry points to one visible detail shared by the two pictured works.
// The text names both pieces, so reversing the images never reverses the claim.
struct PairGuide {
  let other: String
  let tag: PieceTag
  let note: Translation

  private init(_ other: String, _ tag: PieceTag, _ zh: String, _ en: String, _ it: String) {
    self.other = other
    self.tag = tag
    note = ["zh": zh, "en": en, "it": it]
  }

  static let suggestions: [String: Self] = [
    "CAB01": Self("CAB02", .thread(.across),
      "在红脉分叉处停一下。铠甲的横针随着支脉转向，苹果花的粉脉则一针比一针短，最后收成一根细线。",
      "Pause at a fork. On CAB01 the stitches turn with each red branch. On CAB02 they shorten until the pink vein is a single line.",
      "Fermati a una biforcazione. In CAB01 i punti seguono la svolta dei rami rossi. In CAB02 si accorciano finché resta un solo filo rosa."),
    "CAB02": Self("CAC03", .pattern(.veins),
      "沿白底上的细脉往外看。苹果花的粉线向边缘散开，白色恋人的绿线却彼此相接，围出小格。",
      "Follow a fine vein across the white ground. On CAB02 pink lines fan out towards the rim. On CAC03 green lines meet to enclose tiny cells.",
      "Segui una venatura sul fondo bianco. In CAB02 le linee rosa si aprono verso il bordo. In CAC03 quelle verdi si uniscono formando piccole celle."),
    "CAC03": Self("CAB16", .thread(.turn),
      "看两道叶脉之间的针脚。白色恋人的白线在绿脉两侧换向，粉丝和声的粉线沿扇面向外展开。",
      "Look between two veins. The white stitches on CAC03 change direction across each green vein. The pink stitches on CAB16 spread like an open fan.",
      "Guarda fra due nervature. In CAC03 i punti bianchi cambiano verso ai lati delle venature verdi. In CAB16 i punti rosa si aprono a ventaglio."),
    "ALA04": Self("BEB08", .thread(.rim),
      "一处是急弯，一处是浅浪。粉锦诺比的粉线在凹口里挤紧，抹茶巧克力的黄绿线在细脉接入棕边时渐渐变短。",
      "Compare a tight bend with a gentle wave. Pink stitches crowd the notch on ALA04. On BEB08 lime stitches shorten where a vein meets the brown rim.",
      "Confronta una curva stretta con un’onda lieve. In ALA04 i punti rosa si addensano nell’incavo. In BEB08 quelli verde lime si accorciano vicino al bordo bruno."),
    "BEB05": Self("BEB12", .thread(.fork),
      "追一根暖色细线。焰火的珊瑚线从同一点散开，多尔切比塔的橙线穿进白底时，旁边还跟着一线深紫。",
      "Trace a warm thread. Coral lines radiate from a single point on BEB05. On BEB12 a dark line follows the orange thread into the white.",
      "Segui un filo di colore caldo. In BEB05 le linee corallo si irradiano da un punto. In BEB12 un filo scuro accompagna quello arancio fin dentro il bianco."),
    "BEA06": Self("BEA11", .thread(.dot),
      "先找斑点之间的底色。粉锦鳟鱼的米白圆点各自分开，路西法的白斑有几处快要连起来，只留下一道窄蓝。",
      "Look at the gaps. Cream dots stand apart on BEA06. Some white patches on BEA11 nearly touch, leaving only a sliver of blue.",
      "Osserva gli intervalli. In BEA06 i pois crema restano separati. In BEA11 alcune macchie bianche quasi si toccano, divise da un filo di blu."),
    "BEB07": Self("BEB13", .thread(.blend),
      "一月和二月的粉色都从叶心向外渐淡。一月的粉线里穿插着嫩绿，二月则用长短不一的白线逐渐盖过粉色。",
      "Both pink centres fade outwards. Pale green breaks through the pink on BEB07. On BEB13 white stitches of varying lengths gradually take over.",
      "In entrambe il rosa sfuma verso l’esterno. In BEB07 affiora il verde chiaro. In BEB13 prevalgono a poco a poco punti bianchi di lunghezze diverse."),
    "BEB08": Self("BEB13", .form(.wavy),
      "从叶尖沿着同一侧往回看。抹茶巧克力的起伏一路延伸到内卷的叶基，二月先伸出一截细长的叶尖，两侧才渐渐拉开。",
      "Trace one side back from the tip. On BEB08 gentle waves lead into a curl at the base. On BEB13 a long fine point opens into two unequal halves.",
      "Risali un margine dalla punta. In BEB08 le ondulazioni portano alla base arrotolata. In BEB13 la punta lunga e sottile si allarga in due metà disuguali."),
    "ANA09": Self("ANA15", .thread(.across),
      "同样是横跨主脉的短针，克莱恩用白线把主脉从深绿中提出来，黑桃的酒红线贴近暗底，分叉处才看得出粗细变化。",
      "Both midribs are built from short crosswise stitches. White stands out against green on ANA09. Follow the burgundy line on ANA15 to a fork to see it taper.",
      "In entrambe i punti attraversano la costa centrale. In ANA09 il bianco spicca sul verde. Segui il bordeaux di ANA15 fino alla biforcazione per vederlo assottigliarsi."),
    "BEC10": Self("BEA06", .pattern(.spots),
      "用一条深色线作分界。童话故事的银点被叶脉隔成小簇，粉锦鳟鱼的浅色圆点则从粉底一直跨到绿底。",
      "Use a dark line as a boundary. Veins divide the silver spots on BEC10 into clusters. On BEA06 the pale dots continue from pink into green.",
      "Prendi una linea scura come confine. In BEC10 le nervature dividono i puntini argento in gruppi. In BEA06 i pois chiari proseguono dal rosa al verde."),
    "BEA11": Self("BEC10", .thread(.turn),
      "两款都有暗红细脉。路西法用斜向相反的蓝线和白线区分两侧，童话故事则让一串白色短针从大块银白中显出来。",
      "Look beside a dark red vein. Blue and white stitches slant in opposite directions on BEA11. On BEC10 a row of short white stitches stands out from a silver patch.",
      "Accanto a una venatura rosso scuro, i fili blu e bianchi di BEA11 si inclinano in versi opposti. In BEC10 una fila di punti bianchi risalta sulla chiazza argentea."),
    "BEB12": Self("BEB08", .form(.curled),
      "从叶基向里找最紧的那一折。多尔切比塔的一侧卷成螺旋，另一侧像扇子打开。抹茶巧克力的卷口接着一连串浅浪。",
      "Find the tightest fold at the base. On BEB12 one side spirals in as the other fans out. On BEB08 the curl leads into a series of shallow waves.",
      "Cerca la piega più stretta alla base. In BEB12 un lato si avvolge a spirale e l’altro si apre a ventaglio. In BEB08 il ricciolo continua in una serie di onde leggere."),
    "BEB13": Self("BEB05", .pattern(.rays),
      "先找放射纹的起点。二月的深色尖角嵌进粉色星心，焰火则让银灰色的尖楔插进深色的射线之间。",
      "Find the centre of the rays. Dark points cut into a pink star on BEB13. On BEB05 silver-grey wedges reach between the dark rays.",
      "Trova il centro dei raggi. In BEB13 le punte scure entrano nella stella rosa. In BEB05 spicchi grigio argento si insinuano fra i raggi scuri."),
    "CAB14": Self("CAB01", .pattern(.spots),
      "在红斑之间找叶脉。白日梦的浅脉几乎隐在奶白底里，铠甲的红脉则和短促的红斑同时映入眼帘。",
      "Find the veins between the flecks. On CAB14 pale veins almost disappear into the cream. On CAB01 the red veins stand out as clearly as the scarlet marks.",
      "Cerca le venature fra le macchie. In CAB14 quasi scompaiono nel fondo crema. In CAB01 le nervature rosse risaltano quanto gli spruzzi scarlatti."),
    "ANA15": Self("CAB02", .thread(.rim),
      "顺着前叶的窄边找后叶。黑桃靠一线偏紫的包边分开两层暗色，苹果花的绿边则截住了后叶的粉脉。",
      "Trace the overlap. A narrow purple rim separates two dark layers on ANA15. On CAB02 the green rim cuts across a pink vein on the leaf behind.",
      "Segui la sovrapposizione. In ANA15 un sottile bordo violaceo separa due superfici scure. In CAB02 il bordo verde interrompe una venatura rosa della foglia dietro."),
    "CAB16": Self("CAB14", .thread(.blend),
      "看粉色里夹着的奶白线。粉丝和声把几种线色收进绿线围出的小格里，白日梦的白线则直接穿进一块块粉斑。",
      "Look for cream stitches in the pink. On CAB16 green outlines contain a mix of colours in small cells. On CAB14 white threads run right into the pink flecks.",
      "Cerca i punti crema nel rosa. In CAB16 le linee verdi racchiudono più colori in piccole celle. In CAB14 i fili bianchi entrano direttamente nelle macchie rosa."),
    "ANA17": Self("ANA09", .pattern(.veins),
      "从白色主脉看向两侧。火鹤后的细脉沿长叶向下延伸，克莱恩的侧脉顺着宽圆的叶肩弯成弧线。",
      "Follow the white midrib out to the sides. Fine veins run down the long blade of ANA17. On ANA09 the branches curve around broad, rounded shoulders.",
      "Segui le ramificazioni della costa bianca. In ANA17 le venature sottili scendono lungo la lamina. In ANA09 si incurvano intorno ai lobi ampi e arrotondati.")
  ]
}

// A temporary reading never changes the catalogue filters or saved comparison.
// Remember the last choice in each group for each of the two visible pieces.
struct PairedReading: Equatable, Identifiable {
  var id: String { left }
  private(set) var left: String
  private(set) var right: String
  private(set) var group: TraitGroup
  private var choices: [String: TraitSelection] = [:]
  let candidates: [String]

  init?(_ anchor: String, among ids: [String], focus: PieceTag? = nil) {
    let valid = ids.filter { PieceTraits.pieces[$0] != nil }
    guard valid.contains(anchor) else { return nil }
    let suggested = PairGuide.suggestions[anchor]?.other
    let others = valid.filter { $0 != anchor }
    guard let peer = others.first(where: { $0 == suggested }) ?? others.first else { return nil }
    left = anchor
    right = peer
    candidates = valid
    group = .form
    let first = focus.flatMap { $0.matches(anchor) && $0.matches(peer) ? $0 : nil } ?? guide?.tag
    group = first?.group ?? .form
    if let first { choose(first, for: anchor) }
  }

  var guide: PairGuide? {
    if let item = PairGuide.suggestions[left], item.other == right { return item }
    if let item = PairGuide.suggestions[right], item.other == left { return item }
    return nil
  }
  var common: [PieceTag] {
    TraitGroup.allCases.flatMap(\.options).filter { $0.matches(left) && $0.matches(right) }
  }
  func tags(for sku: String) -> [PieceTag] {
    group.options.filter { $0.matches(sku) }
  }
  func selected(for sku: String) -> PieceTag? {
    choices[sku]?[group] ?? common.first { $0.group == group } ?? tags(for: sku).first
  }
  mutating func show(_ group: TraitGroup) { self.group = group }
  mutating func choose(_ tag: PieceTag, for sku: String) {
    guard (sku == left || sku == right), tag.matches(sku) else { return }
    group = tag.group
    for id in [left, right] where tag.matches(id) {
      choices[id] = (choices[id] ?? TraitSelection()).replacing(with: tag)
    }
  }
  mutating func replace(with sku: String) {
    guard sku != left, sku != right, candidates.contains(sku) else { return }
    let keep = TraitGroup.allCases.compactMap { g in
      choices[left]?[g] ?? common.first { $0.group == g } ?? g.options.first { $0.matches(left) }
    }
    choices[right] = nil
    right = sku
    for tag in keep {
      choices[left] = (choices[left] ?? TraitSelection()).replacing(with: tag)
      if tag.matches(right) {
        choices[right] = (choices[right] ?? TraitSelection()).replacing(with: tag)
      }
    }
  }
  mutating func exchange() { (left, right) = (right, left) }
}

struct BrowseFilter: Equatable {
  var query = ""
  var collection = ""
  var count = 0
  var savedOnly = false
  var shade: Int?
  var traits = TraitSelection()

  func indices(in catalog: Catalog, saved: Set<String>) -> [Int] {
    let plants = catalog.plants
    let tokens =
      query.isEmpty
      ? []
      : SearchText.normalize(query)
        .split(whereSeparator: { $0.isWhitespace || "-‐‑–—".contains($0) || $0 == "_" }).map(
          String.init)
    return plants.indices.filter { i in
      let plant = plants[i]
      guard collection.isEmpty || collection == plant.collection,
        count == 0 || count == plant.leafCount, !savedOnly || saved.contains(plant.id)
      else { return false }
      if let shade, !plant.palette.contains(where: { $0.rgb == shade }) { return false }
      guard traits.matches(plant.sku) else { return false }
      if tokens.isEmpty { return true }
      let text = catalog.searchText[i]
      return tokens.allSatisfy { text.contains($0) }
    }
  }
}
struct Catalog: Decodable {
  let plants: [Plant]
  let ui: [String: Translation]
  // Build once, outside the grid's layout and language animations.
  fileprivate let searchText: [String]
  private enum CodingKeys: String, CodingKey { case plants, ui }
  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    plants = try values.decode([Plant].self, forKey: .plants)
    ui = try values.decode([String: Translation].self, forKey: .ui)
    searchText = plants.map(\.searchableText)
  }
  static func load(at url: URL) throws -> Catalog {
    let book = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    guard !book.plants.isEmpty,
      book.plants.allSatisfy({
        (2...3).contains($0.leafCount) && !$0.productImages.isEmpty && $0.translations["en"] != nil
      })
    else { throw CocoaError(.fileReadCorruptFile) }
    return book
  }
}
func wrap(_ value: Int, _ count: Int) -> Int { (value % count + count) % count }
// Position stays unbounded across the 17/01 seam. Only the two neighbours
// contribute to the page colour and the navigation ticks.
struct CoverSample: Equatable {
  let left, right, nearest: Int
  let fraction: Double
  init(_ position: Double, count: Int) {
    let base = position.rounded(.down)
    left = wrap(Int(base), count)
    right = (left + 1) % count
    fraction = position - base
    nearest = wrap(Int(position.rounded()), count)
  }
  func weight(_ i: Int) -> Double {
    i == left ? 1 - fraction : (i == right ? fraction : 0)
  }
  var displacement: Double { nearest == left ? -fraction : 1 - fraction }
}

enum DetailFade {
  static func duration(opening: Bool) -> Double { opening ? 0.46 : 0.40 }
}

// Use the same slope for the card's centre and the finger's travel.
// Keep this pitch fixed throughout a pan, including a split-view resize.
struct CoverDrag {
  static let pitch = 0.92
  let origin, span: Double
  init(position: Double, width: Double) {
    origin = position
    span = max(1, width * Self.pitch)
  }
  func position(_ translation: Double) -> Double { origin - translation / span }
  private var lastTranslation = 0.0
  private var turn = 0.0
  // Require a few points of travel before overriding a stale UIKit velocity.
  mutating func observe(_ translation: Double) {
    let step = translation - lastTranslation
    lastTranslation = translation
    if step * turn < 0 && abs(step) >= 0.5 { turn = 0 }
    turn += step
  }
  func speed(_ pointsPerSecond: Double, pause: Double) -> Double {
    if abs(turn) >= 4 && turn * pointsPerSecond < 0 { return 0 }
    // Don't fling on an old velocity sample after a deliberate hold.
    let freshness = max(0, min(1, (0.095 - pause) / 0.055))
    return max(-12, min(12, -pointsPerSecond / span)) * freshness
  }
}

// Taps travel on a time curve. Drags, releases and keyboard steps retain
// their spring. The derivative lets a second tap inherit the current motion.
struct SideSelection {
  let from, to, speed: Double
  var duration: Double { 0.78 + 0.115 * min(3, max(0, abs(to - from) - 1)) }
  func sample(_ seconds: Double) -> (Double, Double) {
    if seconds >= duration { return (to, 0) }
    let t = max(0, seconds / duration)
    let u = t + 0.48 * t * (1 - t)
    let delta = to - from
    let amount = u * u * u * (10 + u * (6 * u - 15))
    let slope = 30 * u * u * (1 - u) * (1 - u) * (1.48 - 0.96 * t)
    let v = min(4, max(-4, speed))
    let r = 1 - t
    let carry = v * r * r * r * r
    return (from + delta * amount + carry * seconds * r,
            delta * slope / duration + carry * (1 - 6 * t))
  }
}

struct Glide {
  var position = 0.0
  var velocity = 0.0
  var target = 0.0
  var automatic = false

  private(set) var coast = 0.0
  static let flickDuration = 2.0
  private var flick: (distance: Double, rate: Double, extra: Double, budget: Double)?
  private var acceleration = 0.0
  private var released = false
  private var tap: SideSelection?
  private var elapsed = 0.0

  init(position: Double = 0, velocity: Double = 0, target: Double = 0, automatic: Bool = false) {
    self.position = position
    self.velocity = velocity
    self.target = target
    self.automatic = automatic
  }

  mutating func retarget(_ goal: Double, speed: Double, automatic: Bool, release: Bool,
                         sideTap: Bool = false, decayPerMillisecond: Double = 0.998) {
    tap = nil
    elapsed = 0
    target = goal.rounded()
    self.automatic = automatic
    released = release
    coast = 0
    flick = nil
    acceleration = 0
    let distance = abs(target - position)
    // At a nearly aligned detent, residual speed should only produce a
    // small give, even if the lift happens exactly over the centre.
    let limit = min(14.0, (release ? 0.55 : 2.0) + distance * 14)
    velocity = min(limit, max(-limit, speed))
    if sideTap {
      tap = SideSelection(from: position, to: target, speed: velocity)
      return
    }
    guard release, velocity * (target - position) > 0 else { return }
    // A flick carries its momentum across the intermediate covers. Blend
    // out the coast for a slow drag or a target already under the finger.
    let travel = distance / abs(velocity)
    if abs(velocity) >= 4 {
      // Convert UIKit's per-ms multiplier to continuous decay. The original
      // rounded destination constrains travel, so absorb excess lift speed
      // gradually without changing the derivative at release.
      coast = Self.flickDuration
      let rate = min(1 / travel, -1000 * log(decayPerMillisecond))
      let extra = 1 / travel - rate
      flick = (target - position, rate, extra, 0.44 + 0.042 * extra)
      return
    }
    let handoff = 0.080
    let duration = min(0.24, 1.6 * (travel - handoff), distance * 0.20)
    coast = max(0, duration) * min(1, abs(velocity) / 1.6)
    guard coast > 0 else { return }
    // Aim for 80 ms of travel left at handoff. If rounding up to the next
    // cover requires a pull, limit it so a light flick won't suddenly race.
    let pull = (distance - abs(velocity) * (coast + handoff)) / (coast * (coast / 2 + handoff))
    acceleration = (velocity > 0 ? 1 : -1) * min(34, pull)
  }

  // Closed-form damped spring. Changes of target retain the current momentum.
  mutating func advance(_ interval: Double) -> Bool {
    var dt = min(0.08, max(0, interval))
    if let tap {
      elapsed += dt
      (position, velocity) = tap.sample(elapsed)
      if elapsed < tap.duration { return false }
      self.tap = nil
      return true
    }
    if let flick {
      coast = coast - dt < 1e-9 ? 0 : coast - dt
      let t = Self.flickDuration - coast
      let u = t / Self.flickDuration
      let r = coast / Self.flickDuration
      // Wheel-like glide: match the release speed, then converge to
      // UIKit's exponential rate without re-timing the gesture midway.
      let z = 2 * flick.extra * t / flick.budget
      let decay = exp(-z)
      let friction = flick.rate * t + flick.budget * (1 - (1 + z / 2) * decay)
      let rate = flick.rate + flick.extra * (1 + z) * decay
      // Cancel the first five log terms. The remaining distance falls as
      // r^4 at rest, so velocity, acceleration and jerk all end at zero.
      let compensation = 4 * u * (1 + u * (0.5 + u * (1.0 / 3 + u * (0.25 + 0.2 * u))))
      let scale = flick.distance * exp(compensation - friction) * r * r * r
      position = target - scale * r
      velocity = scale * (rate * r + 4 * u * u * u * u * u / Self.flickDuration)
      if coast == 0 { self.flick = nil; return true }
      return false
    }
    if coast > 0 {
      let slice = min(coast, dt)
      position += (velocity + 0.5 * acceleration * slice) * slice
      velocity += acceleration * slice
      coast -= slice
      dt -= slice
      if dt == 0 { return false }
    }
    let omega = automatic ? 5.6 : (released ? 20.0 : 17.8)
    let decay = omega * (automatic ? 0.96 : (released ? 0.84 : 0.86))
    let frequency = sqrt(omega * omega - decay * decay)
    let x = position - target
    let attenuation = exp(-decay * dt)
    let a = cos(frequency * dt)
    let b = sin(frequency * dt) / frequency
    position = target + attenuation * (x * a + (velocity + decay * x) * b)
    velocity = attenuation * (velocity * a - (decay * velocity + omega * omega * x) * b)
    if abs(target - position) < 0.00055 && abs(velocity) < 0.013 {
      position = target
      velocity = 0
      return true
    }
    return false
  }

  static func landing(position: Double, velocity: Double) -> Double {
    // Keep a short flick effective despite the full-size drag pitch.
    // Saturation limits travel on a 17-item loop.
    let momentum = 2.45 * tanh(velocity * 0.107)
    return (position + momentum).rounded()
  }
}

// Match the slope on both sides of each slot, including at the centre.
struct CoverPose {
  let shift, angle, scale, seal, opacity: Double

  init(distance: Double, spread: Double) {
    let a = abs(distance)
    let t = min(a, 1)
    let side = distance < 0 ? -1.0 : 1.0
    let u = t * t * (3 - 2 * t)
    let f = max(0, a - 1)
    let s = min(f, 1)
    let taper = s * s * (0.16 - 0.08 * s) + 0.08 * max(0, f - 1)
    let front = 0.84 * u + t * (1 - t) * (CoverDrag.pitch * (1 - t) - spread * t)
    shift = side * (front + spread * f - taper)
    angle = -side * (37 * u + t * (1 - t) * (55 * (1 - t) - 6 * t) + 6 * min(f, 2)) * .pi / 180
    scale = 1 - 0.19 * u + 0.09 * t * t * (1 - t) - 0.09 * f + 0.03 * max(f - 2, 0)
    let fade = min(1, max(0, (a - 0.06) / 0.55))
    seal = 1 - fade * fade * (3 - 2 * fade)
    opacity = min(1, max(0, 4.5 - a))
  }
}

extension Plant {
  var foliage: String { "foliage-" + sku + ".jpg" }
  var singles: [String] { (1...leafCount).map { "foliage-\(sku)-\($0).jpg" } }
  func photo(_ leaves: Bool) -> String { leaves ? foliage : productImages[0] }
  func preview(_ leaves: Bool) -> String { leaves ? foliage : cover }
}

// A card swaps faces only at the edge-on position. Express time in seconds so
// reversing mid-turn and rendering at 60/120 Hz use the same path.
struct CardTurn {
  static let duration = 0.62
  static func lag(_ slot: Int) -> Double { Double(min(4, abs(slot))) * 0.105 }
  private(set) var progress: Double
  private var target: Double
  private var delay = 0.0
  private var boost = 0.0
  var active: Bool { progress != target }
  var showsLeaves: Bool { progress >= 0.5 }
  init(leaves: Bool) {
    progress = leaves ? 1 : 0
    target = progress
  }
  mutating func turn(to leaves: Bool, slot: Int) {
    if !active { boost = 0 }
    delay = active ? 0 : Self.lag(slot)
    target = leaves ? 1 : 0
  }
  mutating func advance(_ dt: Double, ready: Bool, opening: Bool = false) {
    guard active else { return }
    // Ease into a quicker turn on tap and back out on cancellation.
    // Integrating the midpoint keeps 60 and 120 Hz on the same timeline.
    let next = min(1, max(0, boost + (opening ? dt : -dt) / 0.10))
    let midpoint = (boost + next) / 2
    let delta = dt * (1 + midpoint * midpoint * (3 - 2 * midpoint))
    boost = next
    let remaining = max(0, delta - delay)
    delay = max(0, delay - delta)
    let step = remaining / Self.duration
    if target == 1 {
      progress = min(ready ? 1 : max(progress, 0.499), progress + step)
    } else {
      progress = max(ready ? 0 : min(progress, 0.501), progress - step)
    }
  }
  static func angle(at progress: Double, side: Double) -> Double {
    let phase = Double.pi * (1 - cos(.pi * progress)) / 2
    return (side < 0 ? 1 : -1) * (progress < 0.5 ? phase : phase - .pi)
  }

  // Rotate inside the resting projection. The tilt must not get undone
  // on the way back from edge-on, or a side card opens wider than its slot.
  static func projection(at progress: Double, tilt: Double, side: Double) -> TurnProjection {
    let turn = angle(at: progress, side: side)
    let edge = sin(turn)
    let face = cos(turn)
    return TurnProjection(
      width: cos(tilt) * face, depth: sin(tilt) * face + edge * 0.58,
      scale: 1 - 0.115 * abs(edge), face: face)
  }
}

struct TurnProjection {
  static let cameraDistance = 2.7
  let width, depth, scale, face: Double
}

// Seconds from revealHome, shared with the deck. Clear the paper before
// the central card is opaque, leaving the wordmark to lift independently.
struct BrandDeparture {
  let lift, shrink, ink, paper, wipe: Double
  init(_ seconds: Double, portraitPhone: Bool) {
    func curve(_ start: Double, _ end: Double) -> Double {
      let t = min(1, max(0, (seconds - start) / (end - start)))
      return t * t * (3 - 2 * t)
    }
    if portraitPhone {
      // On a narrow screen the mark sits over the pot. Let the lettering
      // clear before the leaves reach full contrast.
      let move = curve(0, 0.30)
      lift = move * 0.044
      shrink = 1 - move * 0.13
      ink = 1 - curve(0.012, 0.224)
      paper = 1 - curve(0, 0.162)
      wipe = curve(0.035, 0.205)
      return
    }
    let move = curve(0, StudioPose.fade)
    lift = move * 0.098
    shrink = 1 - move * 0.17
    ink = 1 - curve(0.055, 0.355)
    paper = 1 - curve(0, 0.285)
    wipe = curve(0.075, 0.345)
  }
}

struct Arrival {
  // Only dismissing the grid without choosing a plant replays the centre dip.
  static func photoStart(flight:Double) -> Double {
    0.21 - flight * 0.36
  }
  static func scrub(_ progress:Double) -> Double {
    max(0,min(1,progress)) * 0.48
  }
  static let duration = 1.44
  let opacity, rise, spread, scale, seal: Double
  init(_ seconds: Double, _ slot: Double, fixedCentre: Bool = false) {
    let a = abs(slot)
    let delay = a < 0.5 ? 0 : 0.21 + 0.135 * (a - 1)
    let t = max(0, min(1, (seconds - delay) / 0.82))
    let fade = min(1, t / 0.55)
    let stamp = min(1, max(0, (t - 0.24) / 0.56))
    seal = stamp * stamp * (3 - 2 * stamp)
    opacity = fade * fade * (3 - 2 * fade)
    let settle = fixedCentre && a < 0.5 ? 0 : pow(1 - t, 3) * (1 - 2.05 * t)
    rise = (0.24 + 0.026 * a) * settle
    spread = 1 - (0.22 + 0.05 * a) * settle
    scale = 1 - 0.09 * settle
  }
}

// Keep stable plant IDs so renaming or pinning a comparison cannot change its order.
struct ExhibitionList: Equatable {
  static let key = "tatata.exhibitionList"
  private(set) var ids: [String]
  init(_ selection: [String], available: [String]) {
    var remaining = Set(available)
    ids = selection.filter { remaining.remove($0) != nil }
  }
  mutating func toggle(_ id: String) {
    if let i = ids.firstIndex(of: id) { ids.remove(at: i) }
    else { ids.append(id) }
  }
  mutating func shift(_ id: String, by step: Int) {
    guard let i = ids.firstIndex(of: id), ids.indices.contains(i + step) else { return }
    ids.swapAt(i, i + step)
  }
}

enum ExhibitionSource: Codable, Hashable {
  case all, favorites, collection(String), comparison([String]), custom([String]), themed(StitchTheme)

  var theme: StitchTheme? {
    if case .themed(let value) = self { return value }
    return nil
  }
  private static let key = "tatata.exhibitionSource"

  static func load(_ defaults: UserDefaults) -> Self {
    guard let data = defaults.data(forKey: key) else { return .all }
    return (try? PropertyListDecoder().decode(Self.self, from: data)) ?? .all
  }
  func save(_ defaults: UserDefaults) {
    if let data = try? PropertyListEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
  }
  func indices(ids: [String], saved: Set<String>, library: SavedComparisons,
               collections: [String] = [], skus: [String]? = nil) -> [Int] {
    switch self {
    case .all: return Array(ids.indices)
    case .favorites: return ids.indices.filter { saved.contains(ids[$0]) }
    case .collection(let name): return ids.indices.filter { collections.indices.contains($0) && collections[$0] == name }
    case .themed(let theme):
      return theme.sequence(skus: skus ?? ids.map { $0.uppercased() }).filter { ids.indices.contains($0) }
    case .custom(let selection):
      return ExhibitionList(selection, available: ids).ids.compactMap { ids.firstIndex(of: $0) }
    case .comparison(let group): return library.restore(group, ids: ids)?.order ?? []
    }
  }
  static func next(after current: Int, in order: [Int]) -> Int? {
    guard order.count > 1 else { return nil }
    guard let slot = order.firstIndex(of: current) else { return order.first }
    return order[(slot + 1) % order.count]
  }
}

// Consume a full shuffled pass before drawing another. Exclude the last
// displayed work only at a cycle boundary, without losing it from the pass.
struct ExhibitionQueue {
  private var remaining: [Int] = []
  mutating func next(in order: [Int], after current: Int, shuffled: Bool, restart: Bool) -> Int? {
    guard !order.isEmpty else { return nil }
    if order.count == 1 { return order.first }
    if !shuffled { return restart ? order.first : ExhibitionSource.next(after: current, in: order) }
    if remaining.isEmpty {
      remaining = order.shuffled()
      if remaining.last == current { remaining.swapAt(0, remaining.count - 1) }
    }
    return remaining.popLast()
  }
}
// Shared by the article reader and the automatic opening. The source order
// of StudioPose.photos is also used by the original full-resolution album.
enum StudioMoment: Int, CaseIterable {
  case needle, hands, window, shelf, market

  static let seconds = 5.0
  var next: Self? { Self(rawValue: rawValue + 1) }
  var path: String {
    let name = ["needle", "hands", "window", "shelf", "market"][rawValue]
    return "studio-\(name).webp"
  }
  var title: Translation {
    switch self {
    case .needle: ["zh":"名字里的三拍", "en":"Three beats in a name", "it":"Tre battiti in un nome"]
    case .hands: ["zh":"在掌心成形", "en":"Shaped by hand", "it":"Tra le mani"]
    case .window: ["zh":"窗边的光", "en":"By the window", "it":"Alla finestra"]
    case .shelf: ["zh":"书架上的花园", "en":"A garden on a shelf", "it":"Un giardino fra i libri"]
    case .market: ["zh":"在市集相遇", "en":"At the market", "it":"Al mercato"]
    }
  }
  var caption: Translation {
    switch self {
    case .needle:
      ["zh":"哒、哒、哒。绣花机的针一起一落，敲出了 Tatata 的名字。",
       "en":"Ta, ta, ta. The rise and fall of the embroidery needle gave Tatata its name.",
       "it":"Ta, ta, ta. Dal ritmo dell’ago che sale e scende è nato il nome Tatata."]
    case .hands:
      ["zh":"在米兰的工作室，我们用手修整每片绣叶的边缘，再轻轻弯出弧度。",
       "en":"In our Milan studio, we trim the edge of each embroidered leaf and gently shape it by hand.",
       "it":"Nel nostro studio a Milano rifiniamo a mano il bordo di ogni foglia ricamata e le diamo una lieve curva."]
    case .window:
      ["zh":"把花盆转一点。窗边的光顺着绣线走，叶脉一根根亮起来。",
       "en":"Turn the pot a little. Light from the window catches the threads, one vein at a time.",
       "it":"Ruota appena il vaso. La luce della finestra sfiora i fili e accende una venatura alla volta."]
    case .shelf:
      ["zh":"书架上，连光线照不到的角落，也能放下一座小花园。",
       "en":"Even the shadiest corner of a bookshelf has room for a little garden.",
       "it":"Anche l’angolo più in ombra della libreria può ospitare un piccolo giardino."]
    case .market:
      ["zh":"把小花园带到市集。走近一点，你最先注意到哪一片叶子？",
       "en":"We’ve brought our little garden to the market. Which leaf catches your eye first?",
       "it":"Abbiamo portato il nostro giardino al mercato. Quale foglia noti per prima?"]
    }
  }
}

// An official exhibition owns its sequence and pace. Only its optional idle
// selection is stored, separately from the visitor's editable exhibition.
enum OfficialShow: String, CaseIterable {
  case first, nature, light, meanings, studio
  static let key = "tatata.officialShow"
  static func saved(_ defaults: UserDefaults) -> Self? {
    defaults.string(forKey: key).flatMap(Self.init(rawValue:))
  }
  static func save(_ show: Self?, to defaults: UserDefaults) {
    if let show { defaults.set(show.rawValue, forKey: key) }
    else { defaults.removeObject(forKey: key) }
  }
  private static func copy(_ zh: String, _ en: String, _ it: String) -> Translation {
    ["zh": zh, "en": en, "it": it]
  }
  static let heading = copy("官方主题展", "Tatata exhibitions", "Mostre Tatata")
  var tab: Translation {
    switch self {
    case .first: Self.copy("初见", "Meet", "Inizio")
    case .nature: Self.copy("自然", "Nature", "Natura")
    case .light: Self.copy("光影", "Light", "Luce")
    case .meanings: Self.copy("花语", "Notes", "Dediche")
    case .studio: Self.copy("工作室", "Studio", "Studio")
    }
  }
  var title: Translation {
    switch self {
    case .first: Self.copy("初见 Tatata", "Meet Tatata", "Incontra Tatata")
    case .nature: Self.copy("从自然到刺绣", "From nature to embroidery", "Dalla natura al ricamo")
    case .light: Self.copy("光落在丝线上", "Light on the threads", "La luce sui fili")
    case .meanings: Self.copy("十七种叶子的性格", "Seventeen leaf personalities", "Diciassette foglie, diciassette caratteri")
    case .studio: Self.copy("意大利工作室", "The Italian studio", "Lo studio in Italia")
    }
  }
  var works: [OfficialScene] {
    switch self {
    case .first:
      [.studio(.needle), .piece("CAB01", .pot), .piece("CAB01", .detail),
       .studio(.hands), .piece("BEA06", .pot), .piece("ANA09", .light),
       .piece("ANA17", .pot), .studio(.shelf)]
    case .nature:
      ["CAB01","CAB02","ALA04","BEA06","BEB08","ANA09","ANA17"].map { .piece($0, .comparison) }
    case .light:
      [.studio(.window), .piece("CAB02", .light), .piece("BEB05", .light),
       .piece("BEC10", .light), .piece("ANA15", .light), .piece("ANA17", .light)]
    case .meanings:
      // From the hope of January to the calm of the last long leaf.
      ["BEB07","BEB13","CAB02","CAB16","BEA06","BEB08","BEC10","CAB14","BEB12",
       "ALA04","BEB05","BEA11","CAB01","ANA15","ANA09","CAC03","ANA17"].map { .piece($0, .message) }
    case .studio:
      [.studio(.needle), .piece("CAB01", .detail), .studio(.hands), .piece("BEB08", .detail),
       .studio(.window), .piece("ANA09", .light), .studio(.shelf), .piece("BEB13", .pot), .studio(.market)]
    }
  }
  // Offsets refer to original works. Title cards never occupy a work's
  // reading time or change the plant selected when a visitor leaves.
  struct Chapter {
    let start: Int
    let name: Translation
  }
  var chapters: [Chapter] {
    func part(_ start: Int, _ zh: String, _ en: String, _ it: String) -> Chapter {
      Chapter(start: start, name: Self.copy(zh, en, it))
    }
    switch self {
    case .first:
      return [part(0, "名字里的三拍", "Three beats in a name", "Tre battiti in un nome"),
              part(3, "在掌心成形", "Shaped by hand", "Tra le mani"),
              part(6, "一片叶的归处", "A home for a leaf", "Una casa per una foglia")]
    case .nature:
      return [part(0, "从叶脉起针", "The first stitch on a vein", "Il primo punto sulla nervatura"),
              part(3, "斑点与色块", "Spots and patches", "Puntini e macchie"),
              part(5, "沿着花烛的轮廓", "Tracing anthuriums", "I profili degli anthurium")]
    case .light:
      return [part(0, "窗边的一缕光", "Window light", "Luce alla finestra"),
              part(2, "亮起的绣纹", "Patterns catch the light", "Disegni in luce"),
              part(4, "暗处的丝光", "A glint in the dark", "Un riflesso nel buio")]
    case .meanings:
      return [part(0, "写给新的开始", "For new beginnings", "Per i nuovi inizi"),
              part(4, "日常的小欢喜", "Small joys", "Le piccole gioie"),
              part(9, "照自己的步子走", "At your own pace", "Al tuo passo")]
    case .studio:
      return [part(0, "针与手", "Needle and hand", "Ago e mani"),
              part(4, "窗边看绣线", "Thread by the window", "Fili alla finestra"),
              part(6, "从书架到市集", "From shelf to market", "Dallo scaffale al mercato")]
    }
  }
  var farewell: Translation {
    switch self {
    case .first: Self.copy("愿这片叶，也在你家安顿下来。", "May this leaf find a home with you.", "Che questa foglia trovi casa con te.")
    case .nature: Self.copy("一片叶的纹路，留在一针一线里。", "Each stitch remembers a vein.", "Ogni punto ricorda una nervatura.")
    case .light: Self.copy("明天的光，会照亮另一根线。", "Tomorrow’s light will catch another thread.", "Domani la luce troverà un altro filo.")
    case .meanings: Self.copy("哪一片叶，说出了你的心意？", "Which leaf spoke for you?", "Quale foglia ha parlato per te?")
    case .studio: Self.copy("从米兰的工作台，来到你身边。", "From our worktable in Milan to you.", "Dal nostro tavolo a Milano fino a te.")
    }
  }
  static let sections = [copy("第一章","Part I","Parte I"), copy("第二章","Part II","Parte II"),
                         copy("第三章","Part III","Parte III"), copy("落幕","Finale","Finale")]

  private struct Programme {
    let scenes: [OfficialScene]
    let starts: [Int]
    let seconds: Int
    init(_ show: OfficialShow) {
      var order = show.works
      var indices: [Int] = []
      for (i, chapter) in show.chapters.enumerated() {
        let start = chapter.start + i
        order.insert(.chapter(i), at: start)
        indices.append(start)
      }
      indices.append(order.count)
      order.append(.farewell)
      scenes = order
      starts = indices
      seconds = order.reduce(0) { $0 + Int($1.seconds) }
    }
  }
  private static let programmes = Dictionary(uniqueKeysWithValues: allCases.map { ($0, Programme($0)) })
  var scenes: [OfficialScene] { Self.programmes[self]!.scenes }
  var starts: [Int] { Self.programmes[self]!.starts }
  var seconds: Int { Self.programmes[self]!.seconds }
  func section(at slot: Int) -> Int { starts.lastIndex { $0 <= slot } ?? 0 }

  // Bookend each cut with actual embroidery from the neighbouring chapters.
  // A studio photograph may separate the two works.
  func motifs(at slot: Int) -> (incoming: String, outgoing: String?)? {
    guard scenes.indices.contains(slot) else { return nil }
    switch scenes[slot] {
    case .chapter:
      guard let next = scenes.dropFirst(slot).compactMap(\.sku).first else { return nil }
      return (next, scenes.prefix(slot).compactMap(\.sku).last)
    case .farewell:
      return scenes.compactMap(\.sku).last.map { ($0, nil) }
    default: return nil
    }
  }

}

// Keep the editable order separate from both the running loop and the
// idle snapshot. A single programme still uses the original string key.
struct OfficialRun: Hashable {
  private static let orderKey = "tatata.officialOrder"
  private(set) var shows: [OfficialShow]
  static let all = Self(shows: OfficialShow.allCases)
  static func single(_ show: OfficialShow) -> Self { Self(shows: [show]) }
  private init(shows: [OfficialShow]) { self.shows = shows }

  var first: OfficialShow { shows[0] }
  var isSeries: Bool { shows.count > 1 }
  var duration: Int { shows.reduce(0) { $0 + $1.seconds } }
  var durationText: String { String(format: "%d:%02d", duration / 60, duration % 60) }
  var title: Translation {
    guard isSeries else { return first.title }
    let count = shows.count
    return ["zh":"联展 · \(count) 套 · \(durationText)",
            "en":"\(count) exhibitions · \(durationText)",
            "it":"\(count) mostre · \(durationText)"]
  }
  var rows: [OfficialShow] { shows + OfficialShow.allCases.filter { !shows.contains($0) } }
  func next(after show: OfficialShow) -> OfficialShow {
    guard let i = shows.firstIndex(of: show) else { return first }
    return shows[(i + 1) % shows.count]
  }
  func previous(before show: OfficialShow) -> OfficialShow {
    guard let i = shows.firstIndex(of: show) else { return first }
    return shows[(i + shows.count - 1) % shows.count]
  }
  mutating func toggle(_ show: OfficialShow) {
    if let i = shows.firstIndex(of: show) {
      if shows.count > 2 { shows.remove(at: i) }
    } else { shows.append(show) }
  }
  mutating func move(_ show: OfficialShow, by delta: Int) {
    guard delta == 1 || delta == -1, let i = shows.firstIndex(of: show),
          shows.indices.contains(i + delta) else { return }
    shows.swapAt(i, i + delta)
  }
  private static func series(_ keys: [String]?) -> Self? {
    var seen = Set<OfficialShow>()
    let items = (keys ?? []).compactMap(OfficialShow.init(rawValue:)).filter { seen.insert($0).inserted }
    return items.count >= 2 ? Self(shows: items) : nil
  }
  static func draft(_ defaults: UserDefaults) -> Self {
    series(defaults.stringArray(forKey: orderKey)) ?? .all
  }
  func saveDraft(_ defaults: UserDefaults) {
    if isSeries { defaults.set(shows.map(\.rawValue), forKey: Self.orderKey) }
  }
  static func idle(_ defaults: UserDefaults) -> Self? {
    if let saved = OfficialShow.saved(defaults) { return .single(saved) }
    return series(defaults.stringArray(forKey: OfficialShow.key))
  }
  static func setIdle(_ run: Self?, _ defaults: UserDefaults) {
    if let run, run.isSeries {
      defaults.set(run.shows.map(\.rawValue), forKey: OfficialShow.key)
    } else { OfficialShow.save(run?.first, to: defaults) }
  }
}

enum OfficialScene: Equatable {
  enum Lens: String { case pot, detail, comparison, light, message }
  case studio(StudioMoment)
  case piece(String, Lens)
  case chapter(Int)
  case farewell
  var seconds: Double {
    switch self {
    case .chapter(0), .farewell: 4
    case .chapter: 3
    case .studio: 7
    case .piece(_, .light): LightPrelude.seconds
    case .piece(_, .comparison): 10
    case .piece(_, .message), .piece(_, .pot): 6
    case .piece(_, .detail): 8
    }
  }
  var sku: String? {
    if case .piece(let sku, _) = self { return sku }
    return nil
  }
  // Hold the opening and final views so the movement has a readable endpoint.
  static func ease(_ fraction: Double, from: Double, to: Double) -> Double {
    let t = min(1, max(0, (fraction - from) / (to - from)))
    return t * t * (3 - 2 * t)
  }
  static func reveal(_ fraction: Double, reduce: Bool) -> Double {
    reduce ? ease(fraction, from: 0.47, to: 0.53) : ease(fraction, from: 0.23, to: 0.77)
  }
  func camera(at fraction: Double, size: CGSize, reduce: Bool) -> (scale: CGFloat, shift: CGSize) {
    let u = CGFloat(reduce ? 0 : Self.ease(fraction, from: 0.08, to: 0.94))
    switch self {
    case .piece(let sku, .detail):
      guard let target = StitchStudy.studies[sku]?.motif else { return (1, .zero) }
      let progress: CGFloat = reduce ? 1 : u
      let scale = 1 + (StitchStudy.zoom - 1) * progress
      let offset = StitchStudy.offset(center: target, in: size)
      return (scale, CGSize(width: offset.width * progress, height: offset.height * progress))
    case .chapter, .farewell, .piece(_, .comparison), .piece(_, .light): return (1, .zero)
    case .studio: return (1 + 0.045 * u, .zero)
    case .piece(_, .pot), .piece(_, .message): return (1 + 0.065 * u, .zero)
    }
  }
}

// Preview loops inside its own programme. A visitor browsing a series
// can step back through its opening into the preceding finale.
struct ShowPage: Hashable {
  let show: OfficialShow
  let slot: Int
  var scene: OfficialScene { show.scenes[slot] }
  var count: Int { show.scenes.count }
  func advanced(by delta: Int, in run: OfficialRun? = nil) -> Self {
    guard delta == 1 || delta == -1 else { return self }
    if let run, slot + delta == count { return Self(show: run.next(after: show), slot: 0) }
    if let run, slot + delta < 0 {
      let prior = run.previous(before: show)
      return Self(show: prior, slot: prior.scenes.count - 1)
    }
    return Self(show: show, slot: (slot + delta + count) % count)
  }
}

// Keep the visitor's place separate from the playing scene. A plant
// appearing twice is two stops, each with its own destination.
struct ShowGuide: Equatable {
  let pages: [ShowPage]
  private(set) var index: Int
  var choice: StitchStop?
  var page: ShowPage { pages[index] }
  var stop: StitchStop {
    choice ?? page.scene.sku.flatMap { FieldStudy.studies[$0]?.stop } ?? .direction
  }
  init?(from start: ShowPage, in run: OfficialRun?) {
    let order = run?.shows ?? [start.show]
    let entries = order.flatMap { show in
      show.scenes.indices.compactMap { i -> ShowPage? in
        switch show.scenes[i] {
        case .piece, .studio: return ShowPage(show: show, slot: i)
        case .chapter, .farewell: return nil
        }
      }
    }
    guard start.show.scenes.indices.contains(start.slot),
          let selected = entries.firstIndex(where: { $0.show == start.show && $0.slot >= start.slot })
            ?? entries.lastIndex(where: { $0.show == start.show }) else { return nil }
    pages = entries
    index = selected
  }
  mutating func move(_ step: Int) {
    index = (index + (step % pages.count) + pages.count) % pages.count
  }
}

// Keep the programme and its actual slot. A piece can occur twice in
// one show and the visitor may have opened a page outside the paused show.
struct ShowTicket: Equatable {
  let page: ShowPage
  let path, code: String
  var stop: StitchStop?
  fileprivate(set) var day: String
  var green = true
  var dated = true

  init?(_ guide: ShowGuide, plants: [Plant], now: Date = Date(), zone: TimeZone = .current) {
    page = guide.page
    switch guide.page.scene {
    case let .piece(sku, _):
      guard let plant = plants.first(where: { $0.sku == sku }),
            StitchTour.tours[sku] != nil else { return nil }
      path = plant.foliage
      code = sku
      stop = guide.stop
    case let .studio(moment):
      path = moment.path
      code = String(format: "MI%02d", moment.rawValue + 1)
      stop = nil
    case .chapter, .farewell: return nil
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let fields = calendar.dateComponents([.year, .month, .day], from: now)
    day = String(format: "%04d.%02d.%02d", fields.year!, fields.month!, fields.day!)
  }

  var number: String {
    let series = OfficialShow.allCases.firstIndex(of: page.show)! + 1
    return String(format: "%02d · %02d", series, page.slot + 1)
  }

  var detail: CGRect? {
    guard let stop, let tour = StitchTour.tours[code] else { return nil }
    return FieldStudy.window(tour[stop], in: CGSize(width: 3, height: 4))
  }

  func name(_ lang: String) -> String {
    let focus = stop.map { ["thread", "colour", "edge"][$0.rawValue] } ?? "studio"
    let style = green ? "verde" : "avorio"
    let date = dated ? "-" + day : ""
    return "Tatata-" + page.show.rawValue + "-" + String(page.slot + 1) + "-" + code
      + "-" + focus + "-" + style + "-" + lang + date
  }
}

// Keep only explicit souvenirs. A stored ticket describes the print,
// not a visit, and an undated ticket contains no timestamp.
struct CollectedTicket: Codable, Hashable, Identifiable {
  let programme, subject, language: String
  let focus: Int?
  let green: Bool
  let date: String?
  var id: Self { self }
  var isStudio: Bool { focus == nil }

  private static func key(_ scene: OfficialScene) -> String? {
    switch scene {
    case let .piece(code, lens): return code + "/" + lens.rawValue
    case let .studio(moment): return moment.path
    case .chapter, .farewell: return nil
    }
  }

  init(_ ticket: ShowTicket, language: String) {
    programme = ticket.page.show.rawValue
    subject = Self.key(ticket.page.scene)!
    focus = ticket.stop?.rawValue
    green = ticket.green
    date = ticket.dated ? ticket.day : nil
    self.language = language
  }

  // Resolve by scene identity, never by the old position of a chapter.
  func restore(_ plants: [Plant], now: Date = Date(), zone: TimeZone = .current) -> ShowTicket? {
    guard ["zh", "en", "it"].contains(language),
          let show = OfficialShow(rawValue: programme) else { return nil }
    let indices = show.scenes.indices.filter { Self.key(show.scenes[$0]) == subject }
    guard indices.count == 1, let slot = indices.first,
          var guide = ShowGuide(from: ShowPage(show: show, slot: slot), in: nil) else { return nil }
    if let focus {
      guard let stop = StitchStop(rawValue: focus) else { return nil }
      guide.choice = stop
    }
    guard var result = ShowTicket(guide, plants: plants, now: now, zone: zone),
          result.stop?.rawValue == focus else { return nil }
    result.green = green
    result.dated = date != nil
    if let date {
      // The date will also be part of a suggested export filename.
      guard date.utf8.count == 10, date.utf8.enumerated().allSatisfy({ index, byte in
        index == 4 || index == 7 ? byte == 46 : (48...57).contains(byte)
      }) else { return nil }
      result.day = date
    }
    return result
  }
}

struct TicketBook {
  static let key = "tatata.ticketBook.v1"
  private let defaults: UserDefaults
  private(set) var tickets: [CollectedTicket] = []
  private(set) var readable = true

  init(_ defaults: UserDefaults) {
    self.defaults = defaults
    guard defaults.object(forKey: Self.key) != nil else { return }
    guard let data = defaults.data(forKey: Self.key),
          let saved = try? PropertyListDecoder().decode([CollectedTicket].self, from: data),
          Set(saved).count == saved.count else { readable = false; return }
    tickets = saved
  }
  func filtered(_ index: Int) -> [CollectedTicket] {
    tickets.filter { index == 0 || $0.isStudio == (index == 2) }
  }
  mutating func refresh() { self = Self(defaults) }

  // Other windows may have collected or removed tickets. Merge this one
  // explicit change into the latest book. Do not rewrite an unreadable book.
  @discardableResult
  mutating func set(_ record: CollectedTicket, collected: Bool) -> Bool {
    refresh()
    guard readable else { return false }
    if tickets.contains(record) == collected { return true }
    var next = tickets
    if collected { next.insert(record, at: 0) }
    else { next.removeAll { $0 == record } }
    guard let bytes = try? PropertyListEncoder().encode(next) else { return false }
    defaults.set(bytes, forKey: Self.key)
    tickets = next
    return true
  }
}

// Selection belongs to the open shelf. Changing category never changes the
// order, and playing a category never writes an implicit selection.
struct TicketOrder: Equatable {
  private(set) var chosen: [CollectedTicket] = []

  mutating func toggle(_ record: CollectedTicket) {
    if let index = chosen.firstIndex(of: record) { chosen.remove(at: index) }
    else { chosen.append(record) }
  }
  mutating func retain(_ available: [CollectedTicket]) {
    let saved = Set(available)
    chosen.removeAll { !saved.contains($0) }
  }

  func programme(in book: TicketBook, filter: Int, plants: [Plant]) -> TicketProgramme? {
    guard book.readable else { return nil }
    if chosen.isEmpty { return TicketProgramme(book.filtered(filter), plants: plants) }
    var order = self
    order.retain(book.tickets)
    return TicketProgramme(order.chosen, plants: plants)
  }
}

// A screening is a snapshot of the prints, not an OfficialRun. Two editions
// of one scene may have different languages, papers or stitch details.
struct TicketProgramme {
  struct Entry {
    let print: CollectedTicket
    let ticket: ShowTicket
  }
  let entries: [Entry]
  private(set) var index = 0
  private(set) var detail = false
  var current: Entry { entries[index] }
  var seconds: Double { detail ? 8 : current.ticket.page.scene.seconds }

  fileprivate init?(_ records: [CollectedTicket], plants: [Plant]) {
    entries = records.compactMap { record in
      record.restore(plants).map { Entry(print: record, ticket: $0) }
    }
    guard !entries.isEmpty else { return nil }
  }

  mutating func move(_ step: Int) {
    index = (index + step % entries.count + entries.count) % entries.count
    detail = false
  }
  mutating func showDetail(_ value: Bool) { detail = value }
  mutating func advance() {
    if detail { move(1) } else { detail = true }
  }
}

extension StudioMoment {
  // The five photographs are also stops in the exhibition guide.
  var behindTheScenes: Translation {
    switch self {
    case .needle:
      ["zh":"听绣花针落下的声音。我们把这段熟悉的节奏念成三个音节，用它给工作室取了名字。试着跟着读一遍，Ta · ta · ta。",
       "en":"Listen for the beat of the needle. We gave that familiar sound three syllables and made them our name. Try saying them aloud. Ta · ta · ta.",
       "it":"Ascolta il ritmo dell’ago. Abbiamo dato a quel suono familiare tre sillabe e ne abbiamo fatto il nostro nome. Prova a dirle a voce alta. Ta · ta · ta."]
    case .hands:
      ["zh":"绣好以后，我们用手修整叶缘，轻轻弯出弧度。叶片靠一枚小磁铁吸在花杆上。只换一片叶，整盆的轮廓就变了。",
       "en":"Once the embroidery is finished, we trim the edge and curve each leaf by hand. A small magnet holds it to the stem. Changing one leaf changes the silhouette of the whole plant.",
       "it":"Dopo il ricamo rifiniamo il bordo e incurviamo ogni foglia a mano. Un piccolo magnete la fissa allo stelo. Basta cambiarne una per dare alla pianta un altro profilo."]
    case .window:
      ["zh":"把一片叶子迎向窗户，慢慢转动。沿着叶脉，针脚在分叉处转向，同一种颜色的绣线也会一段亮、一段暗。",
       "en":"Face a leaf towards the window and turn it slowly. Where the veins fork, the stitches change direction. Even a single thread colour catches the light in patches.",
       "it":"Gira lentamente una foglia verso la finestra. I punti cambiano direzione dove le venature si dividono. Anche un filo di un solo colore alterna tratti di luce e di ombra."]
    case .shelf:
      ["zh":"我们喜欢热带植物，却总拿不准每一盆需要多少光和水。把喜欢的叶子绣在布上，书架上最背光的一角也有了小花园。",
       "en":"We love tropical plants, but it was hard to get the light and water right for each one. We stitched our favourite leaves onto cloth. Even the darkest corner of the bookshelf could have a garden.",
       "it":"Amiamo le piante tropicali, ma era difficile dosare luce e acqua per ciascuna. Abbiamo ricamato le foglie preferite sul tessuto, così anche l’angolo più buio della libreria ha un giardino."]
    case .market:
      ["zh":"市集上，这些小花园摆到了一起。我们是两对设计师伴侣，在米兰一起做 Tatata。平面、纺织与景观设计，都藏在叶片的留白、绣线和高低之间。",
       "en":"Our little gardens meet at the market. We’re two couples working together in Milan. Look for traces of graphic, textile and landscape design in the spaces between leaves, the stitches and the varying heights.",
       "it":"Al mercato i nostri giardini si incontrano. Siamo due coppie di designer a Milano. Tra gli spazi delle foglie, i punti e le diverse altezze si vedono la grafica, il tessile e il paesaggio."]
    }
  }
}

// The preview and full-screen show use the same monotonic clock. Decoding
// a new plate does not consume any of its allotted reading time.
struct OfficialClock: Equatable {
  private(set) var started: Double?
  private var held = 0.0
  func elapsed(at now: Double) -> Double { held + max(0, now - (started ?? now)) }
  mutating func resume(at now: Double) { if started == nil { started = now } }
  mutating func pause(at now: Double) { held = elapsed(at: now); started = nil }
  mutating func seek(to fraction: Double, in scene: OfficialScene) {
    guard fraction.isFinite else { return }
    started = nil
    held = min(1, max(0, fraction)) * scene.seconds
  }
}

enum ExhibitionOpening: Equatable {
  case greeting
  case studio(StudioMoment)
  case light
  var seconds: Double {
    switch self {
    case .greeting: 5
    case .studio: StudioMoment.seconds
    case .light: LightPrelude.seconds
    }
  }
}

// A single pass along the upper arc. Use the same time for the lamp and
// the progress indicator. Start and finish at rest, leaving time to read.
struct LightPrelude {
  static let seconds = 8.0
  static let title: Translation = ["zh":"光影序章", "en":"Opening in light", "it":"Preludio di luce"]
  static let caption: Translation = [
    "zh":"在米兰的工作室，我们用手弯出每片绣叶的弧度。光从一侧移到另一侧，细看叶缘下的影子。",
    "en":"In our Milan studio, we curve each embroidered leaf by hand. Watch its shadow as the light moves across the threads.",
    "it":"Nel nostro studio a Milano curviamo a mano ogni foglia ricamata. Segui la sua ombra mentre la luce scorre sui fili."
  ]
  static func lamp(at elapsed: Double) -> (position: Double, degrees: Double) {
    let t = min(1, max(0, (elapsed - 0.6) / (seconds - 1.3)))
    let u = t * t * (3 - 2 * t)
    return (0.06 + 0.88 * u, 28 + 29 * sin(.pi * u))
  }
}

// A paused reader holds the remainder of this page. Manual page changes
// stop autoplay, so readers can study the photo and change languages.
struct StudioPlayback: Equatable {
  private(set) var page = StudioMoment.needle
  private(set) var started: Double?
  private var held = 0.0
  var playing: Bool { started != nil }
  var ended: Bool { held >= StudioMoment.seconds && page.next == nil }
  func elapsed(at time: Double) -> Double {
    min(StudioMoment.seconds, held + max(0, time - (started ?? time)))
  }
  mutating func select(_ moment: StudioMoment) {
    page = moment
    held = 0
    started = nil
  }
  mutating func pause(at time: Double) {
    held = elapsed(at: time)
    started = nil
  }
  mutating func play(at time: Double) {
    guard !playing else { return }
    if ended { select(.needle) }
    started = time
  }
  mutating func advance(at time: Double) {
    guard playing, elapsed(at: time) >= StudioMoment.seconds else { return }
    pause(at: time)
    if let next = page.next {
      select(next)
      play(at: time)
    }
  }
}

// Keep the short exhibition copy separate from the longer close-up guides.
// These lines describe visible features of the finished embroidery.
enum ExhibitionLabel: String, CaseIterable {
  case original, form, stitch, paired, title

  private static func words(_ zh: String, _ en: String, _ it: String) -> Translation {
    ["zh": zh, "en": en, "it": it]
  }
  static let heading = words("沉浸展签", "Exhibition labels", "Didascalie")
  var name: Translation {
    switch self {
    case .original: return Self.words("原有", "Classic", "Base")
    case .form: return Self.words("叶形", "Leaf", "Foglia")
    case .stitch: return Self.words("绣线", "Thread", "Filo")
    case .paired: return Self.words("双面", "Paired", "Doppia")
    case .title: return Self.words("极简", "Title", "Titolo")
    }
  }
  var hint: Translation {
    switch self {
    case .original: return Self.words("显示花语，主题展沿用各自的观察提示。", "Show the symbolism or the note for the current theme.", "Mostra il significato o la nota della mostra tematica.")
    case .form: return Self.words("从叶形、叶脉和斑纹辨认每一款。", "Look for a distinctive shape, vein or marking.", "Osserva la forma, le nervature e le macchie di ogni foglia.")
    case .stitch: return Self.words("看绣线怎样转向、交色和收边。", "Follow a change of stitch direction, colour or edging.", "Segui i punti che cambiano verso, sfumano o disegnano il bordo.")
    case .paired: return Self.words("盆栽面看叶形，叶片面看绣线。开启交替可轮流展示两面。", "Read the leaf on the pot side and the stitches on the leaf side. Alternate to show both.", "Forma sul lato del vaso, punti sul lato delle foglie. Alterna i lati per vederli entrambi.")
    case .title: return Self.words("只保留系列或主题、作品编号和名称。", "Keep only the series or theme, work number and title.", "Mostra solo la serie o il tema, il codice e il titolo.")
    }
  }

  func caption(for plant: Plant, theme: StitchTheme?, leaves: Bool, language: String) -> String? {
    if self == .title { return nil }
    if self != .original, let pair = Self.notes[plant.sku] {
      let line = self == .stitch || (self == .paired && leaves) ? pair.thread : pair.leaf
      return line[language] ?? line["en"]
    }
    return theme?.sample(plant.sku)?.note[language] ?? plant.copy(language).symbolism
  }

  private static let notes: [String: (leaf: Translation, thread: Translation)] = [
    "CAB01": (
      words("红斑越过奶白叶心，洒进绿边。", "Scarlet flecks spill from the ivory centre into the green rim.", "Le macchie rosse dal centro avorio raggiungono il margine verde."),
      words("绣线横跨红脉，在分叉处转向。", "Stitches cross the red veins and turn at each fork.", "I punti attraversano le nervature rosse e girano a ogni bivio.")),
    "CAB02": (
      words("粉色沿着叶脉走，白色一直铺到浅绿窄边。", "Pink follows the veins. White reaches the pale green rim.", "Il rosa segue le nervature. Il bianco arriva al bordo verde chiaro."),
      words("粉脉越细，横跨其上的针脚越短。", "The pink veins taper as the stitches across them shorten.", "I punti si accorciano dove le nervature rosa si assottigliano.")),
    "CAC03": (
      words("深绿细脉把乳白的叶面分成小格。", "Fine green veins divide the creamy leaf into tiny cells.", "Sottili nervature verdi dividono la foglia color crema in piccole celle."),
      words("两道绿脉之间，白线逐扇变换方向。", "White stitches change direction from one green wedge to the next.", "Tra le nervature verdi, i punti bianchi cambiano verso a ogni spicchio.")),
    "ALA04": (
      words("粉边深深凹入，露出后叶的深绿。", "Deep notches in the pink rim reveal the green leaf behind.", "Gli incavi del bordo rosa rivelano il verde della foglia sul retro."),
      words("弯内的短针挤在一起，弯外散成小扇。", "Stitches crowd the inner curve and fan out around the bend.", "I punti si stringono nella curva interna e si aprono a ventaglio fuori.")),
    "BEB05": (
      words("银灰的尖角嵌进深色放射纹。", "Silver-grey points fit between the dark rays.", "Punte grigio argento si incastrano tra i raggi scuri."),
      words("尖角处，浅蓝和淡粉的线束交错。", "Pale blue and pink threads meet at the tips of the wedges.", "Fili azzurri e rosa pallido si intrecciano sulle punte.")),
    "BEA06": (
      words("米白圆点从粉色一路排到深绿。", "Cream dots travel across patches of pink and deep green.", "Pois color crema attraversano il rosa e il verde scuro."),
      words("一颗米白圆点里，短针紧密并排。", "Short stitches sit side by side inside each cream dot.", "Dentro ogni pois color crema i punti brevi corrono affiancati.")),
    "BEB07": (
      words("墨绿细脉把粉色叶心分成几束。", "Dark green veins divide the pink centre into fans.", "Nervature verde scuro dividono il centro rosa in ventagli."),
      words("深脉两侧的浅色针脚朝不同方向倾斜。", "Pale stitches slant differently on either side of a dark vein.", "Ai lati della nervatura scura i punti chiari cambiano inclinazione.")),
    "BEB08": (
      words("抹茶绿沿着可可色波边忽宽忽窄。", "A band of matcha green narrows along the rippling cocoa rim.", "La fascia verde matcha si stringe lungo le onde del bordo color cacao."),
      words("细脉接入棕边，旁边的黄绿针脚渐短。", "Lime stitches shorten where the veins meet the brown rim.", "I punti verde lime si accorciano dove le nervature toccano il bordo bruno.")),
    "ANA09": (
      words("外侧的细白脉在深绿里勾出第二颗心。", "Fine white veins trace a second heart in deep green.", "Sottili nervature bianche disegnano un secondo cuore nel verde scuro."),
      words("一排排白色短针横过主脉，向两侧收细。", "Rows of white stitches narrow as the main vein branches.", "Le file di punti bianchi si assottigliano dove la costa si ramifica.")),
    "BEC10": (
      words("银白色块临近酒红叶缘时碎成小点。", "Silver patches break into dots near the burgundy edge.", "Le macchie argentee si dividono in puntini vicino al bordo bordeaux."),
      words("沿着酒红包边，短针贴着每个小弯转向。", "Short stitches turn with each curve of the burgundy rim.", "I punti brevi seguono ogni curva del bordo bordeaux.")),
    "BEA11": (
      words("白斑之间的蓝色，越近叶尖越深。", "Between white spots, the blue deepens towards the tip.", "Tra le macchie bianche il blu si fa più intenso verso la punta."),
      words("蓝线顺脉斜铺，白色针脚倒向另一侧。", "Blue threads follow the vein. White stitches lean the other way.", "I fili blu seguono la nervatura. I punti bianchi inclinano dall’altra parte.")),
    "BEB12": (
      words("橙色细脉从紫色星心伸进银白叶面。", "Orange veins radiate from a purple star into silver.", "Nervature arancioni partono da una stella viola e attraversano l’argento."),
      words("淡紫圆点离深紫包边只有几针。", "Just a few stitches separate lilac dots from the purple rim.", "Pochi punti separano i pois lilla dal bordo viola scuro.")),
    "BEB13": (
      words("粉色星心向外渐白，叶缘留着深紫细边。", "The pink star fades to white inside a fine purple rim.", "La stella rosa sfuma nel bianco entro un sottile bordo viola."),
      words("白线渐密，粉色仍从长短针之间透出来。", "Pink peeks through white stitches of different lengths.", "Il rosa affiora tra punti bianchi di lunghezze diverse.")),
    "CAB14": (
      words("奶白叶面上，粉红短斑比浅脉更醒目。", "Pink dashes stand out against faint veins on ivory.", "Brevi tratti rosa spiccano tra le nervature chiare sul fondo avorio."),
      words("长短相间的绿针从叶缘伸入白底。", "Green stitches of uneven length reach into the white ground.", "Dal margine, punti verdi di diversa lunghezza entrano nel bianco.")),
    "ANA15": (
      words("酒红脉线分开三片近黑的心形叶。", "Burgundy veins define three nearly black hearts.", "Nervature bordeaux delineano tre cuori quasi neri."),
      words("交叠处，一道紫黑包边分出前后两层。", "A narrow plum border separates the overlapping leaves.", "Un sottile bordo color prugna distingue le foglie sovrapposte.")),
    "CAB16": (
      words("两道浅脉之间，深浅粉色填满绿色小格。", "Shades of pink fill little green cells between pale veins.", "Toni di rosa riempiono piccole celle verdi fra le nervature chiare."),
      words("粉色针脚从叶心沿着各自的扇面铺开。", "Pink stitches fan out in groups from the centre.", "I punti rosa si aprono a ventagli dal centro della foglia.")),
    "ANA17": (
      words("两道白脉顺着长弧落向叶尖。", "Two white midribs curve down to the long leaf tips.", "Due coste bianche si incurvano verso la punta delle lunghe foglie."),
      words("横针在白脉分叉处向两侧伸展。", "Crosswise stitches spread where the white midrib forks.", "I punti trasversali si aprono dove la costa bianca si biforca."))
  ]
}

struct ExhibitionOptions: Codable, Equatable {
  var shuffled = false
  var alternate = false
  var focus = true
  // Store only the preference. Captions follow the work and language at playback.
  private var labelKey: String?
  var label: ExhibitionLabel {
    get { labelKey.flatMap(ExhibitionLabel.init(rawValue:)) ?? .original }
    set { labelKey = newValue == .original ? nil : newValue.rawValue }
  }
  // Missing in older property lists. Preserve all existing exhibition choices.
  var greeting: String? = nil
  // Keep the 1.7.79 keys readable when either channel was previously enabled.
  var webPair: Bool {
    get { website || instagram }
    set { website = newValue; instagram = newValue }
  }
  private var messagingEnabled: Bool? = nil
  var messagingPair: Bool {
    get { messagingEnabled ?? false }
    set { messagingEnabled = newValue ? true : nil }
  }
  enum Channel: CaseIterable { case website, instagram, wechat, rednote }
  var exhibitionCodes: [Channel] {
    guard focus else { return [] }
    return (webPair ? [Channel.website, .instagram] : []) + (messagingPair ? [.wechat, .rednote] : [])
  }
  private var instagramEnabled: Bool? = nil
  var instagram: Bool {
    get { instagramEnabled ?? false }
    set { instagramEnabled = newValue ? true : nil }
  }
  private var websiteEnabled: Bool? = nil
  var website: Bool {
    get { websiteEnabled ?? false }
    set { websiteEnabled = newValue ? true : nil }
  }
  private var showsStudio: Bool? = nil
  var studioOpening: Bool {
    get { showsStudio ?? false }
    set { showsStudio = newValue ? true : nil }
  }
  private var showsLight: Bool? = nil
  var lightOpening: Bool {
    get { showsLight ?? false }
    set { showsLight = newValue ? true : nil }
  }
  func nextOpening(after current: ExhibitionOpening?) -> ExhibitionOpening? {
    if current == nil && welcome { return .greeting }
    guard current != .light else { return nil }
    if studioOpening {
      if case .studio(let moment) = current {
        if let page = moment.next { return .studio(page) }
      } else {
        return .studio(.needle)
      }
    }
    return lightOpening ? .light : nil
  }
  private var showsGreeting: Bool? = nil
  var welcome: Bool {
    get { showsGreeting ?? false }
    set { showsGreeting = newValue ? true : nil }
  }
  init(shuffled: Bool = false, alternate: Bool = false, focus: Bool = true) {
    self.shuffled = shuffled
    self.alternate = alternate
    self.focus = focus
  }
  private static let key = "tatata.exhibitionOptions"
  static func load(_ defaults: UserDefaults) -> Self {
    guard let data = defaults.data(forKey: key),
          let result = try? PropertyListDecoder().decode(Self.self, from: data) else { return Self() }
    return result
  }
  func save(_ defaults: UserDefaults) {
    if let data = try? PropertyListEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
  }
}

// Keep the selection itself. Favourites and comparisons can change after a
// show is saved, and the same work can have several different themed notes.
struct ExhibitionPlan: Codable, Equatable {
  let ids: [String]
  let theme: StitchTheme?
  let options: ExhibitionOptions
  let delay: Int
  let dwell: Double
  let cover: String

  var openingSeconds: Int {
    (options.welcome ? 5 : 0) +
      (options.studioOpening ? Int(StudioMoment.seconds) * StudioMoment.allCases.count : 0) +
      (options.lightOpening ? Int(LightPrelude.seconds) : 0)
  }
  var valid: Bool {
    !ids.isEmpty && Set(ids).count == ids.count && !ids.contains("") &&
      Exhibition.delays.contains(delay) && dwell == Exhibition.savedDwell(dwell)
  }
  func order(in plants: [Plant]) -> [Int] {
    ids.compactMap { id in plants.firstIndex { $0.id == id } }
  }
  func source(in plants: [Plant]) -> ExhibitionSource? {
    guard valid, order(in: plants).count == ids.count else { return nil }
    if let theme {
      let sequence = theme.sequence(skus: plants.map(\.sku))
      guard sequence.map({ plants[$0].id }) == ids else { return nil }
      return .themed(theme)
    }
    return .custom(ids)
  }
  func coverID(in arrangements: [PlantArrangement]) -> String {
    arrangements.contains { $0.id == cover } ? cover : ""
  }
}

struct SavedExhibition: Codable, Identifiable, Equatable {
  let id: UUID
  var name: String
  var plan: ExhibitionPlan
}

struct ExhibitionArchive {
  static let key = "tatata.exhibitions.v1"
  private let defaults: UserDefaults
  private(set) var shows = [SavedExhibition]()
  private(set) var readable = true

  init(_ defaults: UserDefaults) {
    self.defaults = defaults
    guard defaults.object(forKey: Self.key) != nil else { return }
    guard let data = defaults.data(forKey: Self.key),
          let stored = try? PropertyListDecoder().decode([SavedExhibition].self, from: data),
          Set(stored.map(\.id)).count == stored.count else {
      readable = false
      return
    }
    shows = stored
  }

  static func title(_ text: String) -> String {
    String(text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").prefix(40))
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
  private mutating func commit(_ updated: [SavedExhibition]) -> Bool {
    guard readable, let data = try? PropertyListEncoder().encode(updated) else { return false }
    // A second scene may have edited the shelf since this one was opened.
    let latest = Self(defaults)
    guard latest.readable, latest.shows == shows else { return false }
    defaults.set(data, forKey: Self.key)
    shows = updated
    return true
  }
  mutating func save(_ plan: ExhibitionPlan, named text: String) -> UUID? {
    let name = Self.title(text)
    guard !name.isEmpty, plan.valid else { return nil }
    let item = SavedExhibition(id: UUID(), name: name, plan: plan)
    return commit([item] + shows) ? item.id : nil
  }
  mutating func rename(_ id: UUID, to text: String) -> Bool {
    let name = Self.title(text)
    guard !name.isEmpty, let i = shows.firstIndex(where: { $0.id == id }) else { return false }
    var items = shows
    items[i].name = name
    return commit(items)
  }
  mutating func replace(_ id: UUID, with plan: ExhibitionPlan) -> Bool {
    guard plan.valid, let i = shows.firstIndex(where: { $0.id == id }) else { return false }
    var items = shows
    items[i].plan = plan
    return commit(items)
  }
  mutating func remove(_ id: UUID) -> Bool {
    guard shows.contains(where: { $0.id == id }) else { return false }
    return commit(shows.filter { $0.id != id })
  }
}

enum Exhibition {
  static let delays = [10, 30, 60, 120]
  static let dwellRange = 1.0...10.0
  static let dwellStep = 0.5
  static func savedDelay(_ seconds: Int) -> Int {
    if seconds == 0 { return 0 }
    if seconds == 2 || seconds == 5 { return 10 }
    return delays.contains(seconds) ? seconds : 30
  }
  static func savedDwell(_ seconds: Double) -> Double {
    guard dwellRange.contains(seconds) else { return 6.5 }
    return (seconds / dwellStep).rounded() * dwellStep
  }
}

// Both contacts must move right together. A spread, pinch or single-finger
// page turn belongs to the photo viewer, not to the return transition.
enum TwoFingerBack {
  static func accepts(_ first: CGPoint, _ second: CGPoint) -> Bool {
    let dx = (first.x + second.x) / 2
    let dy = (first.y + second.y) / 2
    return dx >= 7 && min(first.x, second.x) > dx * 0.4
      && Trackpad.accepts(.back, x: dx, y: dy)
      && hypot(first.x - second.x, first.y - second.y) < dx * 1.35
  }
}

// Gesture progress is in the direction of travel, independent of screen size.
enum PageGesture {
  case openGrid, closeGrid, back
  var isGrid: Bool { self != .back }
  func travel(width: Double) -> Double {
    switch self {
    case .openGrid: return -0.44
    case .closeGrid: return 0.62
    case .back: return max(1, width)
    }
  }
  func progress(_ distance: Double, width: Double) -> Double {
    min(1, max(0, distance / travel(width: width)))
  }
  func commits(_ progress: Double, speed: Double, width: Double) -> Bool {
    // Don't navigate on a stray two-finger touch. Reversing can cancel
    // even after passing halfway, until the transition is almost complete.
    let threshold = isGrid ? 0.50 : min(0.40, 220 / max(width, 1))
    let minimum = isGrid ? 0.12 : min(0.10, 40 / max(width, 1))
    return progress >= minimum && progress + min(0.42, max(-0.4, speed * 0.14)) >= threshold
  }
  func gridFraction(_ progress: Double) -> Double {
    self == .closeGrid ? 1 - progress : progress
  }
}

// Trackpad deltas are in logical points. Lock to the initial axis and
// leave vertical scrolls and horizontally scrollable photo regions alone.
enum Trackpad {
  static func pullsCard(x: Double, y: Double) -> Bool {
    y > abs(x) * 1.4
  }
  static func opensCard(distance: Double, speed: Double) -> Bool {
    distance >= 20 && distance + min(32, max(-38, speed * 0.075)) >= 52
  }
  static func accepts(_ mode: PageGesture, x: Double, y: Double) -> Bool {
    abs(x) > abs(y) * 1.25 && (mode == .openGrid || x > 0)
  }
  static func span(_ mode: PageGesture, width: Double) -> Double {
    switch mode {
    case .openGrid: return min(300, max(1, width * CoverDrag.pitch))
    case .closeGrid: return min(310, max(1, width * 0.55))
    case .back: return mode.travel(width: width)
    }
  }
}

struct PressPose {
  let pitch, yaw: Double
  init(x: Double, y: Double, amount: Double) {
    let strength = max(0, min(1, amount))
    pitch = -min(1, max(-1, y)) * strength * 0.045
    yaw = min(1, max(-1, x)) * strength * 0.056
  }
}

// One reversible timeline for both pages. The colour field bridges the two
// sets of cards so neither a blank paper frame nor two opaque decks appear.
enum GridLayer {
  case home, field, grid
  static let duration = 0.48

  func opacity(_ progress: Double) -> Double {
    func fade(_ start: Double, _ end: Double) -> Double {
      let x = min(1, max(0, (progress - start) / (end - start)))
      return x * x * (3 - 2 * x)
    }
    switch self {
    case .home: return 1 - fade(0, 0.50)
    case .field: return 1 - fade(0.055, 0.90)
    case .grid: return fade(0.27, 0.72)
    }
  }
}

// Use row and distance from the middle of the row instead of the SKU. A
// filtered row of two cards should arrive together, regardless of their IDs.
struct GridTiming {
  let entryDelay, exitDelay, side: Double
  init(rank: Int, count: Int, columns: Int) {
    let width = max(1, columns)
    let row = rank / width
    let rowCount = max(1, min(width, count - row * width))
    let midpoint = Double(rowCount - 1) / 2
    side = (Double(rank % width) - midpoint) / max(1, midpoint)
    let rows = max(1, (count + width - 1) / width)
    entryDelay = 0.065 + min(0.15, Double(row) * 0.043) + abs(side) * 0.055
    exitDelay = 0.085 * Double(rows - 1 - row) / Double(max(1, rows - 1)) + (1 - abs(side)) * 0.048
  }
}

// The viewport is already inset for the camera, status bar and home indicator.
struct GalleryLayout {
  let width, height: CGFloat
  var horizontal: Bool { height < 510 && width >= 480 && width > height }
  var narrow: Bool { width < 510 }
  var titleRow: Bool { narrow && height >= 620 }
  func headerMargin(phone: Bool) -> CGFloat {
    // At split-view widths reserve the entire tap area for each header button.
    let preferred = phone && narrow ? max(20, width * 0.065) : min(64, max(24, width * 0.047))
    let controls: CGFloat = phone ? 180 : 224
    let brand: CGFloat = width < 360 ? 62 : 82
    let gaps: CGFloat = width < 360 ? 0 : 15
    return min(preferred, max(0, (width - controls - brand - gaps) / 2))
  }
  var header: CGFloat {
    horizontal ? 52 : (narrow ? (titleRow ? 92 : 56) : (height > 700 ? 90 : 62))
  }
  var footer: CGFloat { narrow ? 92 : (horizontal ? 50 : (height > 700 ? 76 : 54)) }
  var cardHeight: CGFloat {
    if horizontal { return max(96, min(height - header - footer - 44, width * 0.41)) }
    if narrow { return max(96, min(width * 0.94, height - header - footer - 216)) }
    return max(
      116,
      min(
        height * 0.52, width * (width > height ? 0.47 : 0.76),
        height - (width > 690 ? 320 : 292)))
  }
  static func columns(contentWidth: CGFloat) -> Int {
    if contentWidth < 480 { return contentWidth >= 270 ? 2 : 1 }
    return max(2, Int((contentWidth + 22) / 190))
  }
}

// Each row follows the same reversible timeline. Adjacent groups overlap
// so the last controls are already moving as the previous group settles.
enum TiltStrength: String, CaseIterable {
  case subtle, standard, strong

  func travel(tablet: Bool) -> CGSize {
    switch self {
    case .subtle: return CGSize(width: 5, height: 3)
    case .standard: return tablet ? CGSize(width: 20, height: 12) : CGSize(width: 14, height: 8)
    case .strong: return tablet ? CGSize(width: 32, height: 18) : CGSize(width: 22, height: 12)
    }
  }
}

// Relative rotation in device axes. Roll also responds when the phone is held
// upright and rocked like a steering wheel. No absolute heading is needed.
struct TiltFilter {
  enum Orientation { case portrait, upsideDown, left, right }
  private(set) var offset = CGPoint.zero
  private var lastTime: Double?

  static func target(x: Double, y: Double, z: Double, orientation: Orientation,
                     travel: CGSize) -> CGPoint {
    let horizontal: Double
    let vertical: Double
    switch orientation {
    case .portrait: (horizontal, vertical) = (y, x)
    case .upsideDown: (horizontal, vertical) = (-y, -x)
    case .left: (horizontal, vertical) = (-x, y)
    case .right: (horizontal, vertical) = (x, -y)
    }
    func response(_ radians: Double) -> Double {
      let amount = max(0, abs(radians) - 0.006)
      return (radians < 0 ? -1 : 1) * tanh(amount / 0.18)
    }
    return CGPoint(x: -travel.width * response(horizontal + z * 0.82),
                   y: -travel.height * response(vertical))
  }
  static func aligned(_ value: CGFloat, scale: CGFloat) -> CGFloat {
    (value * scale).rounded() / scale
  }
  // Sensor time spent holding a card must never count as spring travel.
  mutating func resume(from visible: CGPoint) {
    offset = visible
    lastTime = nil
  }
  mutating func advance(to target: CGPoint, time: Double) -> CGPoint {
    let elapsed = min(0.05, max(0, time - (lastTime ?? (time - 1.0 / 120))))
    lastTime = time
    let gain = 1 - exp(-elapsed / 0.06)
    offset.x += (target.x - offset.x) * gain
    offset.y += (target.y - offset.y) * gain
    return offset
  }
  static func depth(_ distance: Double) -> CGFloat {
    0.22 + 0.78 / (1 + distance * distance)
  }
}

enum PanelStage: CaseIterable {
  case paper, title, fullscreen, exhibition, schedule, gradient, colors, cardLevels, appearance, parallax, strength, awake, footer
  static let opening = footer.delay(open: true) + footer.duration(open: true)
  static let closing = 0.29
  // Leave two 60 Hz frames of clearance between the paper and the controls.
  static func contentWindow(open: Bool) -> (delay: Double, duration: Double) {
    let margin = 1.0 / 30
    return (paper.delay(open: open) + (open ? margin : -margin),
            paper.duration(open: open) - (open ? 0 : margin))
  }
  // Place optional control groups between their neighbours so changing
  // a switch never retimes a reveal already in progress.
  private var row: Double {
    switch self {
    case .paper, .title: return 0
    case .fullscreen: return 1
    case .exhibition: return 2
    case .schedule: return 2.5
    case .gradient: return 3
    case .colors: return 3.33
    case .cardLevels: return 3.67
    case .appearance: return 4
    case .parallax: return 5
    case .strength: return 5.5
    case .awake: return 6
    case .footer: return 7
    }
  }
  private var closingStart: Double {
    switch self {
    case .paper: return 0
    case .title: return 0.05
    case .fullscreen: return 0.14
    case .exhibition, .schedule: return 0.23
    case .gradient: return 0.33
    case .colors, .cardLevels: return 0.41
    case .appearance, .parallax, .strength, .awake: return 0.49
    case .footer: return 0.57
    }
  }
  private var length: Double { self == .paper ? 0.50 : 0.43 }
  var travel: CGFloat { self == .paper ? 0 : 14 }
  var collapsedScale: CGFloat { self == .paper ? 0.46 : 1 }

  // Both spacing and duration grow toward the bottom. Keep the original
  // return stroke independent so tapping close never waits for the cascade.
  func delay(open: Bool) -> Double {
    guard open else { return max(0, 1 - (closingStart + length)) * Self.closing }
    guard self != .paper else { return 0 }
    let n = row
    return 0.012 + n * (0.019 + 0.004 * n)
  }
  func duration(open: Bool) -> Double {
    guard open else { return length * Self.closing }
    guard self != .paper else { return 0.39 }
    let n = row
    // Lengthen the slide itself without adding idle time before each row.
    let tail = max(0, n - PanelStage.gradient.row)
    return 0.178 + n * (0.009 + 0.002 * n) + 0.005 * tail * tail
  }
}

enum PhotoTravel {
  // Keep the first two Bézier time coordinates fixed in seconds. Moving
  // only the endpoint adds 100 ms × t³ along the path, preserving launch
  // velocity and easing into the final frame without a second animation.
  struct Curve {
    let duration, x1, y1, x2: Double
    init(_ base: Double, _ first: Double, _ rise: Double, _ second: Double, tail: Double) {
      duration = base + tail
      x1 = first * base / duration
      x2 = second * base / duration
      y1 = rise
    }
  }
  static let enter = Curve(0.50, 0.22, 0.08, 0.24, tail: 0.10)
  static let leave = Curve(0.46, 0.25, 0.10, 0.30, tail: 0.10)
  static let returnDuration = leave.duration
  // Keep the 420 ms home reveal and stamp intact. Spend the remaining
  // time in proportion to the actual displacement at the moment of reversal.
  static func reversedDuration(home: CGRect, visible: CGRect, destination: CGRect) -> Double {
    func distance(_ box: CGRect) -> Double {
      hypot(hypot(box.midX - home.midX, box.midY - home.midY),
            hypot(box.width - home.width, box.height - home.height))
    }
    let full = distance(destination)
    let fraction = full > 1 ? min(1, distance(visible) / full) : 0
    return 0.42 + (returnDuration - 0.42) * fraction
  }
  // A window-level image would otherwise draw over the detail header or fly
  // from above the screen. Allow for fractional rounding at the clip boundary.
  static func fits(_ frame: CGRect, in viewport: CGRect) -> Bool {
    frame.width > 1 && frame.height > 1 && !viewport.isEmpty
      && viewport.insetBy(dx: -1, dy: -1).contains(frame)
  }
  // If enough of the subject remains, its visible pixels are a useful
  // starting point. Never pull a narrow strip or a detached lazy row on screen.
  static func source(_ rect: CGRect, in viewport: CGRect) -> CGRect? {
    guard rect.width > 1, rect.height > 1, !viewport.isEmpty else { return nil }
    if fits(rect, in: viewport) { return rect }
    let visible = viewport.intersection(rect)
    guard !visible.isNull, visible.width >= rect.width - 1,
      visible.height >= rect.height * 0.66
    else { return nil }
    return visible
  }
}

// When the article has replaced the photo, return the whole live carousel.
// Separate the text fade from the photo reveal without an empty frame.
struct ArticleReturn {
  let detailOpacity, homeOpacity: Double
  // Position is a function of opacity, not a second spring. Once the home
  // page is fully visible its geometry must be identical to its resting pose.
  var homeOffset: CGFloat { CGFloat(1 - homeOpacity) * 12 }
  var detailOffset: CGFloat { CGFloat(1 - detailOpacity) * 24 }
  init(_ progress: Double) {
    func ease(_ from: Double, _ to: Double) -> Double {
      let x = min(1, max(0, (progress - from) / (to - from)))
      return x * x * (3 - 2 * x)
    }
    detailOpacity = 1 - ease(0, 0.54)
    homeOpacity = ease(0.18, 0.86)
  }
}

// Positions are expressed in the image, independent of screen size.
enum PhotoViewport {
  static func focus(offset: CGPoint, viewport: CGSize, content: CGSize) -> CGPoint {
    func fraction(_ start: CGFloat, _ length: CGFloat, _ total: CGFloat) -> CGFloat {
      total > length ? min(1, max(0, (start + length / 2) / total)) : 0.5
    }
    return CGPoint(
      x: fraction(offset.x, viewport.width, content.width),
      y: fraction(offset.y, viewport.height, content.height))
  }
  static func offset(focus: CGPoint, viewport: CGSize, content: CGSize) -> CGPoint {
    func start(_ fraction: CGFloat, _ length: CGFloat, _ total: CGFloat) -> CGFloat {
      max(0, min(total - length, fraction * total - length / 2))
    }
    return CGPoint(
      x: start(focus.x, viewport.width, content.width),
      y: start(focus.y, viewport.height, content.height))
  }
}

enum StudioPose {
  static let duration = 1.26
  static let fade = 0.48
  static let photos = ["needle", "window", "hands", "shelf", "market"]
  static func ease(_ phase: Double) -> Double {
    let t = min(1, max(0, phase))
    return t * t * (3 - 2 * t) + 0.38 * t * t * (1 - t) * (1 - t) * (1 - 2 * t)
  }
  static func angle(_ progress: Double) -> Double {
    0.78 + 0.43 * ease(progress)
  }
}

// The draft belongs to one editor visit. Only the localised defaults change
// with language, never a guest's own writing or the library's language.
// Coordinates refer to the visible foliage group, with the back leaf first.
// Angles compensate for the tilt already present in each illustrated leaf.
struct GardenLeaf {
  let x, y, width, angle: Double
  let mirrored: Bool
  init(_ x: Double, _ y: Double, _ width: Double, _ angle: Double, _ mirrored: Bool = false) {
    self.x = x; self.y = y; self.width = width; self.angle = angle; self.mirrored = mirrored
  }
  static let arrangements: [String: [Self]] = [
    "ALA04": [.init(-0.234,0.048,0.31,34), .init(0.218,0.09,0.34,-24,true), .init(0,-0.01,0.49,14)],
    "ANA09": [.init(-0.219,0.074,0.44,18), .init(0.112,-0.052,0.545,-21)],
    "ANA15": [.init(-0.234,0.055,0.39,29), .init(0.233,0.086,0.38,-33,true), .init(0.01,-0.008,0.55,11)],
    "ANA17": [.init(0.129,0.0,0.426,-5,true), .init(-0.092,0.018,0.616,-8)],
    "BEA06": [.init(-0.255,0.082,0.30,31), .init(0.236,0.062,0.28,-35,true), .init(0,-0.008,0.521,12)],
    "BEA11": [.init(-0.228,0.015,0.38,47), .init(0.236,0.039,0.389,28), .init(0.007,0,0.526,24)],
    "BEB05": [.init(-0.181,0.062,0.454,3,true), .init(0.157,-0.042,0.53,1)],
    "BEB07": [.init(-0.122,0.060,0.439,-20,true), .init(0.113,-0.060,0.559,14)],
    "BEB08": [.init(-0.185,0.043,0.47,6,true), .init(0.129,-0.03,0.52,-2)],
    "BEB12": [.init(-0.184,0.053,0.411,15,true), .init(0.129,-0.035,0.54,-11)],
    "BEB13": [.init(-0.115,0.037,0.52,4,true), .init(0.162,-0.061,0.421,-20)],
    "BEC10": [.init(-0.161,0.047,0.44,16,true), .init(0.133,-0.032,0.51,13)],
    "CAB01": [.init(-0.233,-0.018,0.406,24), .init(0.246,-0.011,0.29,-36,true), .init(0.026,0.065,0.512,-3)],
    "CAB02": [.init(-0.238,0.012,0.36,44), .init(0.234,0.033,0.296,-36,true), .init(0.014,-0.002,0.528,10)],
    "CAB14": [.init(-0.231,0.049,0.369,20), .init(0.237,0.08,0.281,-42,true), .init(0.026,0,0.531,2)],
    "CAB16": [.init(-0.243,0.077,0.376,14,true), .init(0.251,0.081,0.341,-11), .init(0.002,-0.019,0.494,7)],
    "CAC03": [.init(-0.245,0.044,0.336,34), .init(0.237,0.04,0.291,-47,true), .init(0,0,0.54,-4)]
  ]
  static func group(for plant: Plant) -> [Self] {
    if let group = arrangements[plant.sku], group.count == plant.leafCount { return group }
    return plant.leafCount == 2 ? [.init(-0.18,0.04,0.43,18), .init(0.12,0,0.54,-12)]
      : [.init(-0.22,0.04,0.38,25), .init(0.22,0.04,0.38,-25), .init(0,0,0.51,0)]
  }
}

enum FlowerStyle: String, CaseIterable, Codable {
  case classic, moon, post, garden, sunrise
}

enum FabricStyle: String, CaseIterable, Codable {
  case linen, forest, hills, arch, cross
}

enum DeskSurface: String, Codable { case plain, loom, cotton }
enum CardCollection: String, Codable { case flat, textile, paper }
enum PaperStyle: String, CaseIterable, Codable { case label, specimen, archive }

struct StitchProgress {
  static let duration = 1.48
  let outer, inner, upper, lower: CGFloat
  init(_ time: CGFloat) {
    func span(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
      min(1, max(0, (time - start) / (end - start)))
    }
    // Almost constant needle speed with a short eased start and a longer finish.
    func trace(_ t: CGFloat) -> CGFloat {
      if t < 0.1 { return t * t / 0.2 / 0.85 }
      if t > 0.8 { return 1 - (1 - t) * (1 - t) / 0.4 / 0.85 }
      return (t - 0.05) / 0.85
    }
    outer = trace(span(0.06, 0.94))
    inner = trace(span(0.12, 1))
    upper = trace(span(0, 0.35))
    lower = trace(span(0.36, 0.68))
  }
}

struct PaperTrim: Hashable, Codable {
  let upper, lower, thread: Int
  let size, dash: CGFloat
  static func random(excluding old: PaperTrim? = nil) -> PaperTrim {
    let choices = (0..<3).filter { $0 != old?.upper }
    return PaperTrim(upper: choices.randomElement()!, lower: Int.random(in: 0..<3),
                     thread: Int.random(in: 0..<3), size: CGFloat.random(in: 114...132),
                     dash: CGFloat.random(in: 2.5...4.2))
  }
}

// Only the occasion is saved. The card and its independent share preview
// resolve it against the current plant in the requested language.
enum GiftOccasion: String, CaseIterable, Codable {
  case birthday, gratitude, missing, encouragement

  func title(_ language: String) -> String {
    let labels: Translation
    switch self {
    case .birthday: labels = Self.tr("生日", "Birthday", "Compleanno")
    case .gratitude: labels = Self.tr("感谢", "Thanks", "Grazie")
    case .missing: labels = Self.tr("想念", "Missing you", "Mi manchi")
    case .encouragement: labels = Self.tr("鼓励", "Encouragement", "Coraggio")
    }
    return labels[language] ?? labels["en"]!
  }
  func message(for sku: String, in language: String) -> String? {
    Self.messages[sku]?[self]?[language]
  }
  private static func tr(_ zh: String, _ en: String, _ it: String) -> Translation {
    ["zh": zh, "en": en, "it": it]
  }
  private static let messages: [String: [GiftOccasion: Translation]] = [
    "CAB01": [
      .birthday: tr("生日快乐，今天换我替你守着愿望。", "Happy birthday. Today I’ll stand guard over your wishes.", "Buon compleanno. Oggi faccio la guardia ai tuoi desideri."),
      .gratitude: tr("谢谢你，连我逞强的时候也记得抱抱我。", "Thank you for hugging me even when I pretend I’m fine.", "Grazie per gli abbracci, anche quando faccio finta di stare bene."),
      .missing: tr("想念在你身边，连肩膀都会放松的日子。", "I miss the way my shoulders relax when I’m with you.", "Mi manca il sollievo che sento quando ti ho accanto."),
      .encouragement: tr("铠甲可以先放下。我陪你走这一段。", "Set your armour down. I’ll walk this stretch with you.", "Posa l’armatura. Questo pezzo di strada lo facciamo insieme."),
    ],
    "CAB02": [
      .birthday: tr("生日快乐，愿这一岁像苹果花一样轻轻打开。", "Happy birthday. May this year open softly like apple blossom.", "Buon compleanno. Che il tuo anno si apra lieve come un fiore di melo."),
      .gratitude: tr("谢谢你总把难说的话，讲得那么温柔。", "Thank you for finding gentle words for the hardest things.", "Grazie per le parole dolci che trovi anche per le cose più difficili."),
      .missing: tr("苹果花开了。我又想听你轻声叫我的名字。", "The apple trees are in bloom. I miss hearing you say my name softly.", "Fioriscono i meli. Mi manca la tua voce che dice piano il mio nome."),
      .encouragement: tr("花瓣那么轻，也能把春天托起来。你也可以。", "Even a delicate petal can hold up spring. So can you.", "Un petalo così leggero sa reggere la primavera. Puoi farlo anche tu."),
    ],
    "CAC03": [
      .birthday: tr("新的一岁，愿晨光每天都先找到你的窗。", "May the morning light find your window first this birthday and all year.", "Per il tuo compleanno, un anno di luce mattutina alla finestra."),
      .gratitude: tr("谢谢你推开那扇窗，让我又看见远处。", "Thank you for opening the window so I could see the horizon again.", "Grazie per aver aperto la finestra. Rivedo l’orizzonte."),
      .missing: tr("今早窗前的光很像我们一起看过的那一束。", "The light at my window reminds me of that morning we shared.", "La luce alla finestra mi ricorda quella mattina insieme."),
      .encouragement: tr("把窗打开一点点就好，光会自己进来。", "Open the window just a crack. The light will find its way in.", "Basta socchiudere la finestra. La luce troverà la strada."),
    ],
    "ALA04": [
      .birthday: tr("生日快乐，愿你这一岁也长得随心所欲。", "Happy birthday. Grow in any direction you please this year.", "Buon compleanno. Cresci nella direzione che più ti piace."),
      .gratitude: tr("谢谢你一眼就认出了我最喜欢自己的那一面。", "Thank you for noticing the part of me I love most.", "Grazie per aver notato subito il lato di me che amo di più."),
      .missing: tr("一见到两边不一样的叶子，我就想起你的笑。", "Every lopsided leaf brings your crooked smile to mind.", "Ogni foglia asimmetrica mi fa pensare al tuo sorriso di sbieco."),
      .encouragement: tr("不必照着谁的轮廓长。你这样就很好。", "You don’t need to fit anyone else’s outline. I like yours.", "Non devi seguire il profilo di nessuno. Mi piace il tuo."),
    ],
    "BEB05": [
      .birthday: tr("生日快乐，把最亮的那簇焰火留给你。", "Happy birthday. I saved the brightest fireworks for you.", "Buon compleanno. Ho tenuto per te i fuochi più luminosi."),
      .gratitude: tr("谢谢你在我犹豫的时候，替我点了第一根火柴。", "Thank you for striking the first match when I hesitated.", "Grazie per aver acceso il primo fiammifero mentre esitavo."),
      .missing: tr("焰火升起来的时候，我还是会先转头找你。", "When the fireworks go up, I still turn to look for you first.", "Quando iniziano i fuochi, mi giro ancora a cercarti."),
      .encouragement: tr("心里那一点火光，值得你为它试一次。", "That little spark you feel deserves a chance.", "Quella scintilla che senti merita un tentativo."),
    ],
    "BEA06": [
      .birthday: tr("生日快乐，愿今天的笑声比蛋糕上的糖点还多。", "Happy birthday. May the laughs outnumber the sprinkles on your cake.", "Buon compleanno. Più risate che zuccherini sulla torta!"),
      .gratitude: tr("谢谢你把我平平常常的一天逗得这么好玩。", "Thank you for making an ordinary day so ridiculously fun.", "Grazie per le risate in una giornata qualunque."),
      .missing: tr("今天又碰到一件只有你会笑的小事。", "Something happened today that only you would find funny.", "Oggi è successo qualcosa che farebbe ridere solo te."),
      .encouragement: tr("先笑一下，剩下的难题我们一起想。", "Let’s have a laugh, then figure the rest out together.", "Prima una risata, poi ci pensiamo insieme."),
    ],
    "BEB07": [
      .birthday: tr("生日快乐，愿你惦记的春天早一点来。", "Happy birthday. May the spring you’ve been waiting for come early.", "Buon compleanno. Che arrivi presto la primavera che aspetti."),
      .gratitude: tr("谢谢你陪我等到第一片新叶。", "Thank you for waiting with me for that first new leaf.", "Grazie per aver aspettato con me la prima foglia nuova."),
      .missing: tr("一月的枝头冒了新芽。真想拉你来看。", "There’s a new bud on the branch this January. I wish you could see it.", "A gennaio è spuntata una gemma. Vorrei mostrartela."),
      .encouragement: tr("冬天里看不见的地方，根也在悄悄生长。", "Out of sight, even in winter, the roots are growing.", "Anche d’inverno, dove non si vede, crescono le radici."),
    ],
    "BEB08": [
      .birthday: tr("生日快乐，蛋糕最甜的那一角给你。", "Happy birthday. The sweetest corner of the cake is yours.", "Buon compleanno. L’angolo più dolce della torta è tuo."),
      .gratitude: tr("谢谢你，记得我爱吃的巧克力有几分苦。", "Thank you for remembering just how dark I like my chocolate.", "Grazie per ricordarti quanto amo il cioccolato fondente."),
      .missing: tr("点了抹茶，习惯性地多拿了一把小勺。", "I ordered matcha and reached for a second spoon out of habit.", "Ho ordinato il matcha e per abitudine ho preso due cucchiaini."),
      .encouragement: tr("苦一点的日子里，我们也能分一块甜。", "Even on a bitter day, we can share something sweet.", "Anche nei giorni amari possiamo dividerci un dolce."),
    ],
    "ANA09": [
      .birthday: tr("生日快乐，愿今天有一段安静，只属于你。", "Happy birthday. I hope you get a quiet hour all to yourself.", "Buon compleanno. Ti auguro un’ora di quiete tutta per te."),
      .gratitude: tr("谢谢你陪我安静地坐着，一句也没有催。", "Thank you for sitting quietly with me and never hurrying me.", "Grazie per il silenzio condiviso, senza mai mettermi fretta."),
      .missing: tr("我想念和你待在一起，谁都不用找话说。", "I miss being with you and never having to fill the silence.", "Mi manca stare con te senza dover riempire il silenzio."),
      .encouragement: tr("累了就靠一靠。这片心形的叶子替你留了位置。", "Rest a while. This heart-shaped leaf has saved you a seat.", "Fermati un po’. Questa foglia a cuore ti ha tenuto un posto."),
    ],
    "BEC10": [
      .birthday: tr("生日快乐，愿翻开新一页就遇见惊喜。", "Happy birthday. May the next page hold a lovely surprise.", "Buon compleanno. Che la prossima pagina ti riservi una sorpresa."),
      .gratitude: tr("谢谢你拐进我的故事，陪我多走了一程。", "Thank you for wandering into my story and staying for another chapter.", "Grazie per quel capitolo in più che hai scritto insieme a me."),
      .missing: tr("那条走错的小路，我还想和你再走一遍。", "I’d love to take that wrong turn with you again.", "Vorrei sbagliare strada di nuovo insieme a te."),
      .encouragement: tr("这一页难读，我们就一起慢慢翻过去。", "This page is hard to read. Let’s turn it slowly together.", "Questa pagina è difficile. Voltiamola piano, insieme."),
    ],
    "BEA11": [
      .birthday: tr("生日快乐，今晚的蜡烛也要向你借一点光。", "Happy birthday. Even the candles will borrow your light tonight.", "Buon compleanno. Stasera anche le candeline ti chiederanno un po’ di luce."),
      .gratitude: tr("谢谢你在最暗的时候，仍然看得见我的颜色。", "Thank you for seeing my colours even in the dark.", "Grazie per aver visto i miei colori anche al buio."),
      .missing: tr("夜一深，就想念你那盏迟迟不关的灯。", "Late at night I miss the light you used to leave on.", "A notte fonda mi manca la luce che lasciavi accesa."),
      .encouragement: tr("天黑了也没关系。你最喜欢的颜色还在。", "It’s all right if night falls. Your favourite colour is still there.", "Anche se cala la notte, il tuo colore preferito è ancora lì."),
    ],
    "BEB12": [
      .birthday: tr("生日快乐，愿今天的咖啡有人陪你慢慢喝。", "Happy birthday. May you have good company for a long, slow coffee.", "Buon compleanno. Ti auguro un caffè senza fretta, in buona compagnia."),
      .gratitude: tr("谢谢你把一个匆忙的下午，过成了假日。", "Thank you for turning a hurried afternoon into a holiday.", "Grazie per aver trasformato un pomeriggio di corsa in una vacanza."),
      .missing: tr("老地方还有空位，真想再和你坐到打烊。", "Our table is free. I wish we could stay till closing time again.", "Il nostro tavolo è libero. Vorrei restare con te fino alla chiusura."),
      .encouragement: tr("先喝完这杯咖啡。世界可以等你一会儿。", "Finish your coffee. The world can wait a little.", "Finisci il caffè. Il mondo può aspettarti ancora un po’."),
    ],
    "BEB13": [
      .birthday: tr("生日快乐，新的一岁想开成什么颜色都好。", "Happy birthday. Bloom in any colour you like this year.", "Buon compleanno. Quest’anno fiorisci del colore che vuoi."),
      .gratitude: tr("谢谢你让我相信，二月也能重新开始。", "Thank you for showing me that even February can be a fresh start.", "Grazie per avermi mostrato che anche a febbraio si può ricominciare."),
      .missing: tr("二月又到了。想把第一点新绿寄给你。", "February is here again. I wish I could post you the first hint of green.", "È tornato febbraio. Vorrei spedirti il primo accenno di verde."),
      .encouragement: tr("旧枝上也会冒新芽，哪天开始都来得及。", "Even old branches sprout new buds. You can start any day.", "Anche sui rami vecchi spuntano gemme. Puoi iniziare quando vuoi."),
    ],
    "CAB14": [
      .birthday: tr("生日快乐，愿你最离谱的白日梦成真一个。", "Happy birthday. May one of your wildest daydreams come true.", "Buon compleanno. Che si avveri il tuo sogno a occhi aperti più folle."),
      .gratitude: tr("谢谢你认真听我讲完每一个白日梦。", "Thank you for listening to every last detail of my daydreams.", "Grazie per aver ascoltato fino in fondo i miei sogni a occhi aperti."),
      .missing: tr("今天发了一会儿呆，梦里我们又坐在一起。", "I drifted off for a moment and there we were, side by side.", "Ho sognato a occhi aperti per un attimo. Eravamo di nuovo vicini."),
      .encouragement: tr("留一点时间给白日梦。好主意常从那里来。", "Make time to daydream. Good ideas often start there.", "Lascia un po’ di tempo ai sogni a occhi aperti. Le idee nascono anche lì."),
    ],
    "ANA15": [
      .birthday: tr("生日快乐，愿有人听懂你没说出口的愿望。", "Happy birthday. May someone hear the wish you kept to yourself.", "Buon compleanno. Che qualcuno senta il desiderio che non hai detto."),
      .gratitude: tr("谢谢你听懂了我那句「没事」后面的停顿。", "Thank you for hearing the pause after my “I’m fine.”", "Grazie per aver sentito la pausa dopo il mio «sto bene»."),
      .missing: tr("有些话写了又删，最后只剩一句，想你。", "I wrote and erased so much. All that’s left is “I miss you.”", "Ho scritto e cancellato tanto. È rimasto solo «mi manchi»."),
      .encouragement: tr("说不出来也可以。我在这里，慢慢听。", "You don’t have to find the words yet. I’m here to listen.", "Le parole possono aspettare. Sono qui per ascoltarti."),
    ],
    "CAB16": [
      .birthday: tr("生日快乐，今天你来定调，我给你和声。", "Happy birthday. You set the key today and I’ll sing the harmony.", "Buon compleanno. Oggi dai tu il tono e io faccio la seconda voce."),
      .gratitude: tr("谢谢你总在我换气的时候，接住下一句。", "Thank you for taking the next line whenever I pause for breath.", "Grazie per continuare a cantare quando prendo fiato."),
      .missing: tr("听到熟悉的旋律，还是会等你的声音进来。", "When that familiar tune plays, I still wait for your voice to come in.", "Quando sento quella melodia aspetto ancora che entri la tua voce."),
      .encouragement: tr("唱错一个音也没关系。下一拍我跟你一起。", "One wrong note is fine. I’ll join you on the next beat.", "Una nota stonata non fa niente. Al prossimo battito entro con te."),
    ],
    "ANA17": [
      .birthday: tr("生日快乐，愿这一岁，时间照着你的步子走。", "Happy birthday. May time keep pace with you this year.", "Buon compleanno. Quest’anno il tempo segua il tuo passo."),
      .gratitude: tr("谢谢你放慢脚步，和我并肩走了这么远。", "Thank you for slowing down to walk beside me all this way.", "Grazie per aver rallentato e fatto tanta strada al mio fianco."),
      .missing: tr("好想再和你一起，沿着那条长路慢慢走。", "I’d love another slow walk down that long road with you.", "Mi manca camminare con te, senza fretta, lungo quella strada."),
      .encouragement: tr("这片长叶也是一点点长成的。慢慢来。", "This long leaf grew a little at a time, too. Take your time.", "Anche questa lunga foglia è cresciuta poco a poco. Prenditi il tuo tempo."),
    ],
  ]
}

// A date on a letter is a civil day. Only the picker needs a timestamp.
struct GiftDay: Codable, Equatable {
  let year, month, day: Int
  static var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }
  init(_ date: Date, zone: TimeZone = .gmt) {
    var calendar = Self.calendar
    calendar.timeZone = zone
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    year = parts.year!
    month = parts.month!
    day = parts.day!
  }
  var date: Date? {
    guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day),
          let date = Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
          GiftDay(date) == self else { return nil }
    return date
  }
  static func locale(_ language: String) -> Locale {
    Locale(identifier: language == "zh" ? "zh_CN" : language == "it" ? "it_IT" : "en_GB")
  }
  func label(_ language: String) -> String {
    guard let date else { return "" }
    return date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted,
      locale: Self.locale(language), calendar: Self.calendar, timeZone: .gmt))
  }
}

struct FlowerDraft {
  // Keep the clean paper card as the first view. Decorations remain an
  // explicit user choice and can be enabled from the card controls.
  var decorated = false
  private(set) var trims = Dictionary(uniqueKeysWithValues: PaperStyle.allCases.map { ($0, PaperTrim.random()) })
  var trim: PaperTrim { trims[paper]! }
  mutating func shuffleTrim() { trims[paper] = .random(excluding: trim) }
  var collection: CardCollection = .paper
  var textileDesk: DeskSurface = .loom
  var paperDesk: DeskSurface = .cotton
  var desk: DeskSurface {
    get {
      switch collection {
      case .flat: return .plain
      case .textile: return textileDesk
      case .paper: return paperDesk
      }
    }
    set {
      if collection == .textile { textileDesk = newValue }
      if collection == .paper { paperDesk = newValue }
    }
  }
  var paper: PaperStyle = .label
  var fabric: FabricStyle = .linen
  var designID: String {
    switch collection {
    case .flat: return style.rawValue
    case .textile: return fabric.rawValue
    case .paper: return "paper-" + paper.rawValue
    }
  }
  static let scale: CGFloat = 6
  var style: FlowerStyle = .classic
  let plant: Plant
  var language: String
  var recipient = ""
  var sender = ""
  var keepsake: GiftDay?
  var signed: Bool { !sender.isEmpty || keepsake != nil }
  static func validSender(_ sender: String) -> Bool {
    sender.count <= nameLimit && !sender.contains(where: \.isNewline)
  }
  var occasion: GiftOccasion?
  var note: String? {
    didSet { if note != nil { occasion = nil } }
  }
  var tall = false
  var code = true
  var instagram = false
  var back = false
  var copy: Message { plant.copy(language) }
  static let shortHeight: CGFloat = 450
  static let tallHeight: CGFloat = 640
  var height: CGFloat { collection == .paper ? 576 : (collection == .textile ? 360 : (tall ? Self.tallHeight : Self.shortHeight)) }
  // Balance short Chinese blessings on wide layouts without editing the shared note.
  var textileBlessing: String {
    let source = copy.flowerMessage
    guard language == "zh" else { return source }
    let starts: [String: [String]] = [
      "CAB01": ["回到我这里", "就能卸下铠甲"], "CAB02": ["说得轻一点", "让你每天"],
      "CAC03": ["有一扇窗", "透得进"], "ALA04": ["向着喜欢"],
      "BEB05": ["加快的事", "值得你"], "BEA06": ["还会为同一件小事", "笑出声"],
      "BEB07": ["我陪你"], "BEB08": ["留一口甜"], "ANA09": ["也愿你", "刚好放得下"],
      "BEC10": ["刚好遇见", "一件美好的事"], "BEA11": ["你也可以"],
      "BEB12": ["慢一点凉", "喜欢的人"], "BEB13": ["也可以", "完全不同"],
      "CAB14": ["可以心安理得地", "做白日梦"], "ANA15": ["读懂你", "没有说出口"],
      "CAB16": ["我唱我的", "恰好是"], "ANA17": ["你有自己的"]
    ]
    return (starts[plant.sku] ?? []).reduce(source) { text, phrase in
      text.replacingOccurrences(of: phrase, with: "\n" + phrase)
    }
  }

  var paperBlessing: String {
    let source = copy.flowerMessage
    guard language == "zh", paper != .specimen, (16...30).contains(source.count),
          !source.contains("\n") else { return source }
    let phrases = ["BEA11": "你也可以", "BEB13": "也可以", "ANA15": "读懂你"]
    if let phrase = phrases[plant.sku], let start = source.range(of: phrase)?.lowerBound {
      return String(source[..<start]) + "\n" + String(source[start...])
    }
    let characters = Array(source)
    let middle = (characters.count + 1) / 2
    let punctuation = "，。！？、；：”"
    let candidates = [middle, middle - 1, middle + 1, middle - 2, middle + 2]
    let split = candidates.first { punctuation.contains(characters[$0 - 1]) }
      ?? candidates.first { !punctuation.contains(characters[$0]) } ?? middle
    return String(characters[..<split]) + "\n" + String(characters[split...])
  }
  var message: String {
    note ?? occasion?.message(for: plant.sku, in: language) ?? copy.flowerMessage
  }
  var cleanName: String { recipient.trimmingCharacters(in: .whitespacesAndNewlines) }
  var cleanNote: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
  static let site = "https://tatatastudio.com/"
  static let limit = 90
  static let nameLimit = 22
  var valid: Bool {
    !back || (!cleanNote.isEmpty && recipient.count <= Self.nameLimit && Self.validSender(sender) &&
      message.count <= Self.limit && message.filter(\.isNewline).count <= 3)
  }
  func text(_ zh: String, _ en: String, _ it: String) -> String {
    language == "zh" ? zh : language == "it" ? it : en
  }
}

// Keep the recipe independent of the catalog, photos and share files.
// A nil note follows the plant's localised copy. An empty note is intentional.
struct GiftRecipe: Codable, Equatable {
  let sku, language, recipient: String
  let sender: String?
  let keepsake: GiftDay?
  let note: String?
  // Optional so cards saved before this field existed keep their exact text.
  let occasion: GiftOccasion?
  let code, instagram, back: Bool
  let collection: CardCollection
  let style: FlowerStyle
  let fabric: FabricStyle
  let paper: PaperStyle
  let tall, decorated: Bool
  let textileDesk, paperDesk: DeskSurface
  let trims: [String: PaperTrim]

  init(_ draft: FlowerDraft) {
    sku = draft.plant.sku
    language = draft.language
    recipient = draft.recipient
    sender = draft.sender.isEmpty ? nil : draft.sender
    keepsake = draft.keepsake
    note = draft.note
    occasion = draft.note == nil ? draft.occasion : nil
    code = draft.code
    instagram = draft.instagram
    back = draft.back
    collection = draft.collection
    style = draft.style
    fabric = draft.fabric
    paper = draft.paper
    tall = draft.tall
    decorated = draft.decorated
    textileDesk = draft.textileDesk
    paperDesk = draft.paperDesk
    trims = Dictionary(uniqueKeysWithValues: draft.trims.map { ($0.key.rawValue, $0.value) })
  }

  private var validDesign: Bool {
    trims.count == PaperStyle.allCases.count && PaperStyle.allCases.allSatisfy {
      guard let trim = trims[$0.rawValue] else { return false }
      return (0..<3).contains(trim.upper) && (0..<3).contains(trim.lower)
          && (0..<3).contains(trim.thread) && (114...132).contains(trim.size)
          && (2.5...4.2).contains(trim.dash)
    }
  }

  // Whitelist the visual choices. Never copy a sender's text, link or plant.
  func styled(on current: FlowerDraft) -> FlowerDraft {
    guard validDesign else { return current }
    var draft = current
    draft.collection = collection
    draft.style = style
    draft.fabric = fabric
    draft.paper = paper
    draft.tall = tall
    draft.decorated = decorated
    draft.textileDesk = textileDesk
    draft.paperDesk = paperDesk
    draft.restoreTrims(trims)
    return draft
  }

  func restored(among plants: [Plant]) -> FlowerDraft? {
    guard validDesign, ["zh", "en", "it"].contains(language), FlowerDraft.validSender(sender ?? ""),
          keepsake == nil || keepsake?.date != nil,
          let plant = plants.first(where: { $0.sku == sku }) else { return nil }
    var draft = styled(on: FlowerDraft(plant: plant, language: language))
    draft.recipient = recipient
    draft.sender = sender ?? ""
    draft.keepsake = keepsake
    draft.occasion = occasion
    draft.note = note
    draft.code = code
    draft.instagram = instagram
    draft.back = back
    return draft
  }
}

private extension FlowerDraft {
  mutating func restoreTrims(_ values: [String: PaperTrim]) {
    for style in PaperStyle.allCases {
      if let value = values[style.rawValue] { trims[style] = value }
    }
  }
}

struct SavedGift: Identifiable, Codable, Equatable {
  let version: Int
  let id, revision: UUID
  let updated: Date
  let name: String
  let recipe: GiftRecipe
}

// One file per card. As with folios, the app performs these operations on the
// main actor so two open windows can't both replace the same revision.
struct GiftArchive {
  let directory: URL
  init(directory: URL = URL.applicationSupportDirectory.appendingPathComponent("GiftCards", isDirectory: true)) {
    self.directory = directory
  }
  private func file(_ id: UUID) -> URL {
    directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
  }
  func read(plants: [Plant]) throws -> [SavedGift] {
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    let paths = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                           options: [.skipsHiddenFiles])
    return paths.compactMap { url -> SavedGift? in
      guard url.pathExtension == "json", let data = try? Data(contentsOf: url),
            let card = try? JSONDecoder().decode(SavedGift.self, from: data),
            card.version == 1, file(card.id).lastPathComponent == url.lastPathComponent,
            !card.name.isEmpty, card.name == PlantArrangement.cleanTitle(card.name),
            card.recipe.restored(among: plants) != nil else { return nil }
      return card
    }.sorted { $0.updated > $1.updated }
  }
  private func check(_ old: SavedGift) throws {
    let current = try JSONDecoder().decode(SavedGift.self, from: Data(contentsOf: file(old.id)))
    guard old.version == 1, current.id == old.id, current.version == old.version,
          current.revision == old.revision else { throw CocoaError(.fileWriteFileExists) }
  }
  func save(_ draft: FlowerDraft, name: String, replacing old: SavedGift? = nil) throws -> SavedGift {
    let card = SavedGift(version: 1, id: old?.id ?? UUID(), revision: UUID(), updated: Date(),
                         name: PlantArrangement.cleanTitle(name), recipe: GiftRecipe(draft))
    guard !card.name.isEmpty, card.recipe.restored(among: [draft.plant]) != nil
      else { throw CocoaError(.fileWriteUnknown) }
    if let old { try check(old) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try JSONEncoder().encode(card).write(to: file(card.id), options: .atomic)
    return card
  }
  func remove(_ old: SavedGift) throws {
    try check(old)
    try FileManager.default.removeItem(at: file(old.id))
  }
}

// Coordinates are in the movie's bottom-left origin, with a single camera
// for both sides. Project the reverse with its own local left and right.
struct GiftTurn {
  static let fps = 60
  static let seconds = 8
  static let frames = fps * seconds
  static let openingFrames = fps * 2
  static func opening(_ frame: Int) -> CGFloat {
    let t = min(1, max(0, CGFloat(frame - 18) / CGFloat(openingFrames - 22)))
    return t * t * t * (10 + t * (6 * t - 15))
  }
  static let liftOff = 78
  static let landing = 264

  let size: CGSize
  let stock: CGSize
  init(size: CGSize, height: CGFloat) {
    self.size = size
    // Leave room for the near corners to rise through the turn.
    let usableHeight = size.height * (size.width == size.height ? 0.78 : 0.80)
    let fit = min(size.width * 0.88 / 360, usableHeight / height)
    stock = CGSize(width: 360 * fit, height: height * fit)
  }

  struct Pose {
    let reverse: Bool
    let lift: CGFloat
    let light: CGFloat
    let corners: [CGPoint]
  }
  func pose(_ frame: Int) -> Pose {
    func ease(_ from: Int, _ to: Int) -> CGFloat {
      let x = min(1, max(0, CGFloat(frame - from) / CGFloat(to - from)))
      return x * x * (3 - 2 * x)
    }
    let lift = ease(Self.liftOff, 166) * (1 - ease(172, Self.landing))
    // Keep the edge-on instant halfway between two samples so the projected
    // card never collapses into a zero-area polygon at 60 fps.
    let rotation = CGFloat.pi * ease(113, 228)
    let reverse = rotation > .pi / 2
    let cosine = abs(cos(rotation))
    let sine = sin(rotation) * (reverse ? -1 : 1)
    let roll = -0.042 * lift
    let zoom = 1 + 0.047 * lift
    let focal = size.width * 3.25
    func corner(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
      let x = u * stock.width / 2
      let y = v * stock.height / 2
      let scale = zoom * focal / (focal - x * sine)
      let horizontal = x * cosine
      return CGPoint(x: size.width / 2 + (horizontal * cos(roll) - y * sin(roll)) * scale,
                     y: size.height / 2 + (horizontal * sin(roll) + y * cos(roll)) * scale + lift * 14)
    }
    return Pose(reverse: reverse, lift: lift, light: 1 - 0.28 * (1 - cosine) + 0.055 * sine,
                corners: [corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1)])
  }
}

// One review owns an immutable editor snapshot. Page selection in the PDF
// is only a viewing preference and must never affect its content or order.
struct GiftRequest: Equatable {
  enum Layout: String, CaseIterable {
    case front = "Leaf", note = "Note", horizontal = "Pair", vertical = "Stack", pdf = "Card"
    case portraitVideo = "Portrait", squareVideo = "Square"
    var video: Bool { self == .portraitVideo || self == .squareVideo }
    var paired: Bool { self == .horizontal || self == .vertical || video }
  }
  let layout: Layout
  let language: String
  let reveal: Bool
  var movieSeconds: Int { GiftTurn.seconds + (reveal ? GiftTurn.openingFrames / GiftTurn.fps : 0) }
  init(_ layout: Layout, _ language: String, reveal: Bool = false) {
    self.layout = layout
    self.language = language
    self.reveal = layout.video && reveal
  }
  init(_ draft: FlowerDraft) {
    self.init(draft.back ? .note : .front, draft.language)
  }
  func face(_ draft: FlowerDraft, back: Bool) -> FlowerDraft {
    var copy = draft
    copy.language = language
    copy.back = back
    return copy
  }
  func accepts(_ draft: FlowerDraft) -> Bool {
    layout == .front || face(draft, back: true).valid
  }
  func filename(_ draft: FlowerDraft) -> String {
    "Tatata-\(draft.plant.sku)-\(draft.designID)-\(language)-\(layout.rawValue)" + (reveal ? "-Reveal" : "")
  }
  static let margin: CGFloat = 36
  static let gap: CGFloat = 24
  static let printScale: CGFloat = 4
  func size(_ draft: FlowerDraft) -> CGSize {
    let edge = 2 * Self.margin
    switch layout {
    case .portraitVideo: return CGSize(width: 1080, height: 1920)
    case .squareVideo: return CGSize(width: 1080, height: 1080)
    case .horizontal: return CGSize(width: 720 + edge + Self.gap, height: draft.height + edge)
    case .vertical: return CGSize(width: 360 + edge, height: 2 * draft.height + edge + Self.gap)
    default: return CGSize(width: 360, height: draft.height)
    }
  }
}

struct PlantArrangement: Codable, Equatable, Identifiable {
  var leaves: [String]
  var black: Bool
  // Codes 1 and 2 were the tinted backgrounds. Display them on natural
  // paper but retain their identifiers, including cover and title references.
  var backdrop = 0

  // Older saves only stored SKUs. The default photo follows the album order
  // (left, centre, right), while the editor stores left, right, centre.
  private var photos: [Int]?
  // Angle adjustments travel with the photo. Depth is a stack of positions.
  // Leave both absent for the original arrangement, including legacy covers.
  private var angles: [Int]?
  private var layers: [Int]?
  private var rotations: [Int] { angles ?? Array(repeating: 0, count: leaves.count) }
  var hasPose: Bool { angles != nil || layers != nil }
  func angle(_ slot: Int) -> Int { angles?[slot] ?? 0 }
  func angleLimit(_ slot: Int) -> Int {
    // Keep even the corners of the upright ANA17 crop inside the 3:4 print.
    leaves[slot] == "ANA17" ? (photoIndices[slot] == 1 ? 8 : 16) : 24
  }
  private mutating func setAngles(_ values: [Int]) {
    angles = values.allSatisfy { $0 == 0 } ? nil : values
  }
  mutating func rotate(_ slot: Int, byDegreesFromDefault degrees: Int) {
    guard leaves.indices.contains(slot) else { return }
    let limit = angleLimit(slot)
    var values = rotations
    values[slot] = min(limit, max(-limit, degrees))
    setAngles(values)
  }
  private var originalLayers: [Int] {
    leaves.indices.sorted { basePlacement($0, in: .zero).layer < basePlacement($1, in: .zero).layer }
  }
  var backToFront: [Int] { layers ?? originalLayers }
  fileprivate mutating func setLayers(_ order: [Int]) {
    layers = order == originalLayers ? nil : order
  }
  mutating func moveLayer(_ slot: Int, forward: Bool) {
    var order = backToFront
    guard let i = order.firstIndex(of: slot) else { return }
    let j = i + (forward ? 1 : -1)
    guard order.indices.contains(j) else { return }
    order.swapAt(i, j)
    setLayers(order)
  }
  mutating func resetPose() {
    angles = nil
    layers = nil
  }
  private var defaults: [Int] {
    leaves.enumerated().map { slot, sku in
      let count = GardenLeaf.arrangements[sku]?.count ?? 2
      return slot == 0 ? 1 : slot == 1 ? count : 2
    }
  }
  var photoIndices: [Int] { photos ?? defaults }
  private mutating func setPhotos(_ indices: [Int]) {
    photos = indices == defaults ? nil : indices
    if let layers { setLayers(layers) }
  }
  mutating func choose(_ sku: String, photo: Int, at slot: Int) {
    guard leaves.indices.contains(slot), (1...(GardenLeaf.arrangements[sku]?.count ?? 2)).contains(photo) else { return }
    var indices = photoIndices
    guard leaves[slot] != sku || indices[slot] != photo else { return }
    if angles != nil { rotate(slot, byDegreesFromDefault: 0) }
    leaves[slot] = sku
    indices[slot] = photo
    setPhotos(indices)
  }
  mutating func swapPhotos(_ from: Int, _ to: Int) {
    var indices = photoIndices
    if var values = angles {
      values.swapAt(from, to)
      setAngles(values)
    }
    leaves.swapAt(from, to)
    indices.swapAt(from, to)
    setPhotos(indices)
  }
  // The two long leaves are diagonal in the album. Rotate about the
  // 1440 × 1920 image centre and crop to the measured upright mask plus
  // padding. Bounds are in pixels relative to the centre, with y down.
  static func uprightCrop(_ sku: String, photo: Int) -> (degrees: CGFloat, bounds: CGRect)? {
    guard sku == "ANA17" else { return nil }
    switch photo {
    case 1: return (35.35, CGRect(x: -280, y: -974, width: 522, height: 2045))
    case 2: return (-35.60, CGRect(x: -221, y: -943, width: 485, height: 1984))
    default: return nil
    }
  }
  struct Placement {
    let frame: CGSize
    let offset: CGSize
    let degrees: Double
    let layer: Double
  }
  func placement(_ slot: Int, in size: CGSize) -> Placement {
    let base = basePlacement(slot, in: size)
    guard hasPose else { return base }
    return Placement(frame: base.frame, offset: base.offset,
                     degrees: base.degrees + Double(angle(slot)),
                     layer: layers?.firstIndex(of: slot).map { Double($0) } ?? base.layer)
  }
  private func basePlacement(_ slot: Int, in size: CGSize) -> Placement {
    guard leaves[slot] == "ANA17" else {
      let small = leaves.count == 2 ? slot == 0 : slot != 2
      let width = size.width * (small ? 0.38 : 0.49)
      return Placement(frame: CGSize(width: width, height: width * 1.18), offset: .zero,
                       degrees: slot == 0 ? 21 : slot == 1 ? -19 : 4, layer: Double(slot))
    }
    // Measured in the 660 × 880 products_17 image. Size follows the actual
    // photo across swaps, while the slot sets the direction of the midrib.
    // Offset only the artwork so the pot's drop zones remain stationary.
    let large = photoIndices[slot] == 1
    let height = size.width * (large ? 745 : 510) / 660
    let pin = magnet(slot, in: size)
    let x: CGFloat = slot == 0 ? 250 : slot == 1 ? 422 : 362
    let y: CGFloat = slot == 2 ? (large ? 391 : 320) : (large ? 448 : 399)
    let offset = CGSize(width: x * size.width / 660 - pin.x, height: y * size.height / 880 - pin.y)
    return Placement(frame: CGSize(width: height * 0.32, height: height), offset: offset,
                     degrees: slot == 0 ? 12.4 : slot == 1 ? -10.8 : 4,
                     layer: slot == 0 && large ? 1.5 : Double(slot))
  }
  func photoCode(_ slot: Int) -> String {
    leaves[slot] + String(format: "/%02d", photoIndices[slot])
  }
  var textures: [String] {
    zip(leaves, photoIndices).map { "mix/" + $0 + "-" + String($1) }
  }
  var id: String {
    let base = leaves.joined(separator: "-") + (black ? "-B" : "-W") + String(backdrop)
    var key = photos.map { base + "." + $0.map(String.init).joined() } ?? base
    if let angles { key += ".a" + angles.map(String.init).joined(separator: ",") }
    if let layers { key += ".z" + layers.map(String.init).joined() }
    return key
  }
  var pot: String { "products/" + (black ? "black" : "white") + (leaves.count == 2 ? "-2" : "") + "-small.webp" }
  init(_ plant: Plant) {
    leaves = Array(repeating: plant.sku, count: plant.leafCount)
    black = plant.sku == "ANA15"
  }
  mutating func resize(_ count: Int) {
    guard count != leaves.count, (2...3).contains(count) else { return }
    var indices = photoIndices
    if count == 2 {
      if let angles { setAngles(Array(angles.prefix(2))) }
      layers?.removeAll { $0 == 2 }
      leaves.removeLast()
      indices.removeLast()
    } else {
      angles?.append(0)
      layers?.append(2)
      leaves.append(leaves[0])
      indices.append(2)
    }
    setPhotos(indices)
  }
  static func saved(_ data: Data, plants: [Plant]) -> [Self] {
    guard let items = try? JSONDecoder().decode([Self].self, from: data) else { return [] }
    let counts = Dictionary(uniqueKeysWithValues: plants.map { ($0.sku, $0.leafCount) })
    return items.filter { $0.isValid(counts: counts) }
  }
  fileprivate func isValid(counts: [String:Int]) -> Bool {
    guard (2...3).contains(leaves.count), (0...2).contains(backdrop),
          photoIndices.count == leaves.count else { return false }
    if let angles = angles {
      guard angles.count == leaves.count, angles.contains(where: { $0 != 0 }),
            angles.indices.allSatisfy({ i in
              let limit = angleLimit(i)
              return (-limit...limit).contains(angles[i])
            }) else { return false }
    }
    if let layers = layers {
      guard layers.sorted() == Array(leaves.indices), layers != originalLayers else { return false }
    }
    return zip(leaves, photoIndices).allSatisfy { sku, index in
      index > 0 && index <= (counts[sku] ?? 0)
    }
  }
}

struct ArrangementHistory: Codable, Equatable {
  // Editing state travels with undo/redo but is never part of a saved cover.
  private struct Step: Codable, Equatable {
    var design: PlantArrangement
    var tokens = [0,1,2]
    var middle: String?
    var middlePhoto: Int?
    var middleAngle = 0
    var middleLayer = 2
    var pins = Set<Int>()
  }
  private var step: Step
  var current: PlantArrangement { step.design }
  var tokens: [Int] { step.tokens }
  var pins: Set<Int> { step.pins.intersection(current.leaves.indices) }
  private var past = [Step]()
  private var future = [Step]()
  var canUndo: Bool { !past.isEmpty }
  var canRedo: Bool { !future.isEmpty }
  init(_ initial: PlantArrangement) { step = Step(design: initial) }
  private mutating func commit(_ next: Step) {
    guard step != next else { return }
    past.append(step)
    if past.count > 50 { past.removeFirst() }
    step = next
    future.removeAll(keepingCapacity: true)
  }
  mutating func record(_ next: PlantArrangement) {
    var edit = step
    edit.design = next
    commit(edit)
  }
  mutating func restore(_ saved: PlantArrangement) { commit(Step(design: saved)) }
  mutating func resize(_ count: Int) {
    guard count != current.leaves.count, (2...3).contains(count) else { return }
    var edit = step
    if count == 2 {
      edit.middle = current.leaves[2]
      edit.middlePhoto = current.photoIndices[2]
      edit.middleAngle = current.angle(2)
      edit.middleLayer = current.backToFront.firstIndex(of: 2) ?? 2
    }
    edit.design.resize(count)
    if count == 3 {
      if let sku = step.middle, let photo = step.middlePhoto {
        edit.design.choose(sku, photo: photo, at: 2)
        edit.design.rotate(2, byDegreesFromDefault: step.middleAngle)
        var order = edit.design.backToFront.filter { $0 != 2 }
        order.insert(2, at: step.middleLayer)
        edit.design.setLayers(order)
        edit.middleAngle = 0
        edit.middleLayer = 2
      }
      edit.middle = nil
      edit.middlePhoto = nil
    }
    commit(edit)
  }
  mutating func exchange(_ from: Int, _ to: Int) {
    guard from != to, current.leaves.indices.contains(from), current.leaves.indices.contains(to) else { return }
    var edit = step
    edit.tokens.swapAt(from,to)
    edit.design.swapPhotos(from,to)
    commit(edit)
  }
  mutating func togglePin(_ slot: Int) {
    guard current.leaves.indices.contains(slot) else { return }
    var edit = step
    edit.pins.formSymmetricDifference([slot])
    commit(edit)
  }
  mutating func undo() {
    guard let previous = past.popLast() else { return }
    future.append(step)
    step = previous
  }
  mutating func redo() {
    guard let next = future.popLast() else { return }
    past.append(step)
    step = next
  }
}

extension ArrangementHistory {
  var undoCount: Int { past.count }
  var redoCount: Int { future.count }
  func isValid(counts: [String:Int]) -> Bool {
    guard past.count + future.count <= 50 else { return false }
    func valid(_ value: Step) -> Bool {
      guard value.design.isValid(counts: counts), value.tokens.sorted() == [0,1,2],
            value.pins.isSubset(of: [0,1,2]), (0...2).contains(value.middleLayer) else { return false }
      if let sku = value.middle, let photo = value.middlePhoto {
        guard value.design.leaves.count == 2, photo > 0, photo <= (counts[sku] ?? 0) else { return false }
        var expanded = value.design
        expanded.resize(3)
        expanded.choose(sku, photo: photo, at: 2)
        let limit = expanded.angleLimit(2)
        return (-limit...limit).contains(value.middleAngle)
      }
      return value.middle == nil && value.middlePhoto == nil && value.middleAngle == 0 && value.middleLayer == 2
    }
    return valid(step) && past.allSatisfy(valid) && future.allSatisfy(valid)
  }
}

// A draft owns its undo chain. Saving a variant never rewrites another
// draft or a bookmark, even if both use the same three photographs.
struct ArrangementDraft: Codable, Equatable, Identifiable {
  var id = UUID()
  var name = ""
  var updated = Date()
  var history: ArrangementHistory
  var slot: Int
  var design: PlantArrangement { history.current }
  func copy(named title: String) -> Self {
    Self(name: PlantArrangement.cleanTitle(title), history: history, slot: slot)
  }
}

struct DraftArchive {
  let directory: URL
  init(directory: URL = URL.applicationSupportDirectory.appendingPathComponent("ArrangementDrafts", isDirectory: true)) {
    self.directory = directory
  }
  private func file(_ id: UUID) -> URL {
    directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
  }
  func write(_ draft: ArrangementDraft) throws {
    let encoded = try JSONEncoder().encode(draft)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try encoded.write(to: file(draft.id), options: .atomic)
  }
  func remove(_ id: UUID) throws {
    let path = file(id)
    if FileManager.default.fileExists(atPath: path.path) { try FileManager.default.removeItem(at: path) }
  }
  // An interrupted write or a newer draft format must not hide other work.
  func read(plants: [Plant]) throws -> [ArrangementDraft] {
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    let counts = Dictionary(uniqueKeysWithValues: plants.map { ($0.sku, $0.leafCount) })
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                            options: [.skipsHiddenFiles])
    let decoder = JSONDecoder()
    return files.compactMap { url -> ArrangementDraft? in
      guard url.pathExtension == "json", let data = try? Data(contentsOf: url),
            let value = try? decoder.decode(ArrangementDraft.self, from: data),
            url.lastPathComponent == file(value.id).lastPathComponent,
            value.design.leaves.indices.contains(value.slot), value.name.count <= 24,
            value.history.isValid(counts: counts) else { return nil }
      return value
    }.sorted { $0.updated > $1.updated }
  }
}

extension PlantArrangement {
  static let coverKey = "tatata.arrangementCover"
  static let namesKey = "tatata.arrangementTitles"
  static func cleanTitle(_ raw: String) -> String {
    String(raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").prefix(24))
  }
  static func titles(_ data: Data) -> [String:String] {
    (try? JSONDecoder().decode([String:String].self, from: data)) ?? [:]
  }
  var displayOrder: [Int] { leaves.count == 3 ? [0,2,1] : [0,1] }
  enum SortOrder: Int {
    case saved, title, code
    func arrange(_ items:[PlantArrangement], titles:[String:String]) -> [PlantArrangement] {
      guard self != .saved else { return items }
      // Stable ties retain manual order. Untitled work keeps its original number.
      return items.sorted { lhs, rhs in
        if self == .code { return lhs.leaves.lexicographicallyPrecedes(rhs.leaves) }
        guard let a = titles[lhs.id] else { return false }
        guard let b = titles[rhs.id] else { return true }
        return a.localizedStandardCompare(b) == .orderedAscending
      }
    }
  }
  static func matching(_ items:[Self], query:String, titles:[String:String], plants:[Plant]) -> [Self] {
    let words = SearchText.normalize(query).split { $0.isWhitespace || "-‐‑–—_".contains($0) }.map(String.init)
    guard !words.isEmpty else { return items }
    let names = Dictionary(uniqueKeysWithValues:plants.map { plant in
      (plant.sku, SearchText.normalize(([plant.sku, plant.scientificName] +
        plant.translations.values.map(\.name)).joined(separator:" ")))
    })
    return items.filter { design in
      let text = ([SearchText.normalize(titles[design.id] ?? "")] +
        design.leaves.compactMap { names[$0] }).joined(separator:" ")
      return words.allSatisfy { text.contains($0) }
    }
  }
  func promoted(in list: [Self]) -> [Self] {
    [self] + list.filter { $0.id != id }
  }
  func checklist(plants: [Plant], language: String, title: String = "") -> String {
    func t(_ zh: String, _ en: String, _ it: String) -> String {
      language == "zh" ? zh : language == "it" ? it : en
    }
    let slots = [t("左","Left","Sinistra"), t("右","Right","Destra"), t("中","Centre","Centro")]
    let pot = black ? t("黑石盆","Black pot","Vaso nero") : t("白石盆","White pot","Vaso bianco")
    let heading = title.isEmpty ? t("我的搭配","My arrangement","La mia composizione") : title
    var lines = ["Tatata · " + heading, pot]
    for i in displayOrder {
      let sku = leaves[i]
      let name = plants.first { $0.sku == sku }?.copy(language).name ?? ""
      var parts = [slots[i], name, String(format: "%02d", photoIndices[i]), sku]
      if angle(i) != 0 { parts.append(String(format: "%+d°", angle(i))) }
      lines.append(parts.joined(separator: " · "))
    }
    if hasPose {
      let depth = t("从后到前", "Back to front", "Dal fondo in avanti")
      lines.append(depth + " · " + backToFront.map { slots[$0] }.joined(separator: " → "))
    }
    return lines.joined(separator: "\n")
  }
  func magnet(_ i: Int, in size: CGSize) -> CGPoint {
    let pair = leaves.count == 2
    // Third-edition magnet faces in the 3:4 frame, left, right, then centre.
    let x = pair ? [0.371, 0.617] : [0.377, 0.612, 0.566]
    let y = pair ? [0.323, 0.393] : [0.389, 0.427, 0.305]
    return CGPoint(x: size.width * x[i], y: size.height * y[i])
  }
  func target(at point: CGPoint, in size: CGSize, previous: Int? = nil) -> Int? {
    guard size.width > 0, size.height > 0 else { return nil }
    func distance(_ i: Int) -> CGFloat {
      let p = magnet(i, in: size)
      return hypot(p.x - point.x, p.y - point.y)
    }
    guard let nearest = leaves.indices.min(by: { distance($0) < distance($1) }),
          distance(nearest) <= size.width * 0.17 else { return nil }
    if let previous, leaves.indices.contains(previous),
       distance(previous) <= size.width * 0.17,
       distance(previous) - distance(nearest) < size.width * 0.035 { return previous }
    return nearest
  }
  // Distance between palette centroids, weighting green more than blue.
  static func contrastScore(_ a: Plant, _ b: Plant) -> Int {
    func mean(_ p: Plant, _ shift: Int) -> Int {
      p.palette.reduce(0) { $0 + (($1.rgb >> shift) & 255) } / max(1, p.palette.count)
    }
    let r = mean(a,16) - mean(b,16)
    let g = mean(a,8) - mean(b,8)
    let blue = mean(a,0) - mean(b,0)
    return 3*r*r + 4*g*g + 2*blue*blue
  }
  mutating func suggest(keeping slot: Int, from plants: [Plant], pinned: Set<Int> = [], matching: Bool = false, contrast: Bool = false) {
    guard leaves.indices.contains(slot) else { return }
    var options = plants.map(\.sku).filter { !leaves.contains($0) }.shuffled()
    if contrast, let source = plants.first(where: { $0.sku == leaves[slot] }) {
      let scores = plants.map { ($0.sku, Self.contrastScore(source, $0)) }
      let rank = Dictionary(uniqueKeysWithValues: scores)
      options.sort { rank[$0, default: 0] < rank[$1, default: 0] }
    } else if matching, let source = plants.first(where: { $0.sku == leaves[slot] }) {
      // Prefer exact shared catalogue swatches. Shuffle ties so repeated taps
      // can explore different combinations without replacing any pinned leaf.
      let palette = Set(source.palette.map(\.rgb))
      let scores = Dictionary(uniqueKeysWithValues: plants.map { plant in
        (plant.sku, palette.intersection(plant.palette.map(\.rgb)).count)
      })
      options.sort { scores[$0, default: 0] < scores[$1, default: 0] }
    }
    for i in leaves.indices where i != slot && !pinned.contains(i) {
      if let sku = options.popLast() {
        let photo = i == 0 ? 1 : i == 1 ? (plants.first { $0.sku == sku }?.leafCount ?? 2) : 2
        choose(sku, photo: photo, at: i)
      }
    }
  }
}

// Sharing text is never included in the saved design ID, the checklist,
// the exhibition cover, or an automatically created editing draft.
struct ArrangementEdition: Equatable, Codable {
  enum Format: Int, CaseIterable, Codable {
    case portrait, square, story
    var size: CGSize {
      switch self {
      case .portrait: CGSize(width: 540, height: 675)
      case .square: CGSize(width: 540, height: 540)
      case .story: CGSize(width: 540, height: 960)
      }
    }
    var ratio: String {
      switch self {
      case .portrait: "4:5"
      case .square: "1:1"
      case .story: "9:16"
      }
    }
  }
  var format: Format = .portrait
  var colour: Int?
  var title = ""
  var note = ""
  var signature = ""
  static let titleLimit = 24, noteLimit = 60, signatureLimit = 20
  var valid: Bool {
    title.count <= Self.titleLimit && note.count <= Self.noteLimit && signature.count <= Self.signatureLimit
  }
  static func threads(_ item: PlantArrangement, plants: [Plant]) -> [ThreadColor] {
    var seen = Set<Int>()
    return item.displayOrder.flatMap { slot in
      plants.first { $0.sku == item.leaves[slot] }?.palette ?? []
    }.filter { seen.insert($0.rgb).inserted }
  }
  func cleaned(threads: [ThreadColor]) -> Self {
    func clean(_ raw: String) -> String {
      raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    let chosen = threads.first { $0.rgb == colour }?.rgb
    return Self(format: format, colour: chosen, title: clean(title), note: clean(note), signature: clean(signature))
  }
  func heading(_ savedName: String, language: String) -> String {
    if !title.isEmpty { return title }
    if !savedName.isEmpty { return savedName }
    return language == "zh" ? "我的搭配" : language == "it" ? "La mia composizione" : "My arrangement"
  }
  func caption(_ savedName: String, language: String) -> String {
    [heading(savedName, language: language), note, signature.isEmpty ? "" : "— " + signature]
      .filter { !$0.isEmpty }.joined(separator: "\n")
  }
}

struct ArrangementEditions {
  static let storageKey = "tatata.arrangementPrints"
  private(set) var entries: [String:ArrangementEdition]
  init(_ data: Data) {
    entries = ((try? JSONDecoder().decode([String:ArrangementEdition].self, from: data)) ?? [:])
      .filter { $0.value.valid }
  }
  mutating func set(_ edition: ArrangementEdition?, for id: String) {
    if let edition, !edition.valid { return }
    entries[id] = edition
  }
  mutating func retain(_ ids: Set<String>) { entries = entries.filter { ids.contains($0.key) } }
  func encoded() -> Data? { try? JSONEncoder().encode(entries) }
}

// Page edits follow the entire design ID, including pose and layer order.
struct ArrangementFolio: Equatable, Codable {
  private(set) var items: [PlantArrangement] = []
  private(set) var coverID: String?
  private(set) var jacket = ArrangementEdition()
  private(set) var captions: [String: ArrangementEdition] = [:]
  var cover: PlantArrangement? { items.first { $0.id == coverID } ?? items.first }

  mutating func add(_ designs: [PlantArrangement]) {
    var ids = Set(items.map(\.id))
    for item in designs where ids.insert(item.id).inserted { items.append(item) }
    if coverID == nil { coverID = items.first?.id }
  }
  mutating func toggle(_ item: PlantArrangement) {
    guard let i = items.firstIndex(where: { $0.id == item.id }) else { add([item]); return }
    items.remove(at: i)
    if coverID == item.id { coverID = items.first?.id }
  }
  mutating func feature(_ item: PlantArrangement) {
    if items.contains(item) { coverID = item.id }
  }
  mutating func move(_ item: PlantArrangement, by step: Int) {
    guard step == 1 || step == -1, let i = items.firstIndex(of: item),
          items.indices.contains(i + step) else { return }
    items.swapAt(i, i + step)
  }
  mutating func write(_ value: ArrangementEdition, for item: PlantArrangement?) {
    guard value.valid else { return }
    var page = value
    page.format = .portrait
    if let item {
      guard items.contains(item) else { return }
      captions[item.id] = page
    } else { jacket = page }
  }

  // The cover and individual pages may use any thread in this selection.
  func threads(_ plants: [Plant]) -> [ThreadColor] {
    var seen = Set<Int>()
    return items.flatMap { ArrangementEdition.threads($0, plants: plants) }
      .filter { seen.insert($0.rgb).inserted }
  }
  private(set) var withoutLegend = Set<String>()
  mutating func setLegend(_ visible: Bool, for item: PlantArrangement) {
    guard items.contains(item) else { return }
    if visible { withoutLegend.remove(item.id) } else { withoutLegend.insert(item.id) }
  }
  // No hidden page or discarded dedication belongs in an exported snapshot.
  fileprivate var snapshot: Self {
    var value = self
    let ids = Set(items.map(\.id))
    value.captions = captions.filter { ids.contains($0.key) }
    value.withoutLegend.formIntersection(ids)
    return value
  }
}

// A book owns the exact photographs, poses, page order, printed names and
// captions it was saved with. It never needs a live bookmark or rendered PDF.
struct FolioVolume: Codable, Equatable, Identifiable {
  let id: UUID
  fileprivate var revision = UUID()
  private let version: Int
  var name: String
  var updated: Date
  let book: ArrangementFolio
  let names: [String:String]
  let page: Int

  init(name: String, book: ArrangementFolio, names: [String:String], page: Int,
       replacing original: Self? = nil) {
    id = original?.id ?? UUID()
    version = 1
    self.name = PlantArrangement.cleanTitle(name)
    self.book = book.snapshot
    self.names = Dictionary(uniqueKeysWithValues: book.items.map {
      ($0.id, PlantArrangement.cleanTitle(names[$0.id] ?? ""))
    })
    self.page = min(book.items.count, max(0, page))
    updated = Date()
  }
  fileprivate func valid(_ counts: [String:Int]) -> Bool {
    guard version == 1, !book.items.isEmpty, (0...book.items.count).contains(page),
          !name.isEmpty, name == PlantArrangement.cleanTitle(name),
          updated.timeIntervalSince1970.isFinite,
          book.items.allSatisfy({ $0.isValid(counts: counts) }),
          let cover = book.coverID else { return false }
    let ids = Set(book.items.map(\.id))
    guard ids.count == book.items.count, ids.contains(cover), Set(names.keys) == ids,
          names.values.allSatisfy({ $0 == PlantArrangement.cleanTitle($0) }),
          book.withoutLegend.isSubset(of: ids), Set(book.captions.keys).isSubset(of: ids) else { return false }
    return ([book.jacket] + book.captions.values).allSatisfy { $0.valid && $0.format == .portrait }
  }
}

struct FolioArchive {
  let directory: URL
  init(directory: URL = URL.applicationSupportDirectory.appendingPathComponent("ArrangementFolios", isDirectory: true)) {
    self.directory = directory
  }
  private func file(_ id: UUID) -> URL {
    directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
  }
  private func files() throws -> [URL] {
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    return try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                       options: [.skipsHiddenFiles]).filter { $0.pathExtension == "json" }
  }
  var hasFiles: Bool { (try? !files().isEmpty) ?? true }
  func read(plants: [Plant]) throws -> [FolioVolume] {
    let counts = Dictionary(uniqueKeysWithValues: plants.map { ($0.sku, $0.leafCount) })
    let decoder = JSONDecoder()
    return try files().compactMap { path -> FolioVolume? in
      guard let data = try? Data(contentsOf: path),
            let value = try? decoder.decode(FolioVolume.self, from: data),
            path.lastPathComponent == file(value.id).lastPathComponent,
            value.valid(counts) else { return nil }
      return value
    }.sorted { $0.updated > $1.updated }
  }
  // Synchronous main-actor operations serialize windows within the app.
  // Never overwrite an unseen edit or resurrect a volume another window deleted.
  private func check(_ old: FolioVolume) throws {
    let data = try Data(contentsOf: file(old.id))
    guard try JSONDecoder().decode(FolioVolume.self, from: data).revision == old.revision
    else { throw CocoaError(.fileWriteFileExists) }
  }
  @discardableResult func save(_ value: FolioVolume, replacing old: FolioVolume? = nil,
                               plants: [Plant]) throws -> FolioVolume {
    let counts = Dictionary(uniqueKeysWithValues: plants.map { ($0.sku, $0.leafCount) })
    guard value.valid(counts) else { throw CocoaError(.fileWriteUnknown) }
    let url = file(value.id)
    if let old {
      guard old.id == value.id else { throw CocoaError(.fileWriteUnknown) }
      try check(old)
    } else if FileManager.default.fileExists(atPath: url.path) { throw CocoaError(.fileWriteFileExists) }
    var next = value
    next.revision = UUID()
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try JSONEncoder().encode(next).write(to: url, options: .atomic)
    return next
  }
  func remove(_ value: FolioVolume) throws {
    try check(value)
    try FileManager.default.removeItem(at: file(value.id))
  }
}

// A collection references saved arrangements, never copies their photos, names
// or cover state. Its identity survives a rename, including in an active filter.
struct ArrangementSets: Equatable {
  static let storageKey = "tatata.arrangementCollections"
  struct Group: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = ""
    var members = Set<String>()
  }
  enum Scope: Equatable {
    case all, unfiled, group(UUID)
  }
  private(set) var groups: [Group] = []
  init() {}
  init(_ data: Data) {
    guard let items = try? JSONDecoder().decode([Group].self, from: data) else { return }
    for item in items where !groups.contains(where: { $0.id == item.id }) && valid(item) {
      groups.append(item)
    }
  }
  func encoded() -> Data? { try? JSONEncoder().encode(groups) }
  func valid(_ item: Group) -> Bool {
    let name = PlantArrangement.cleanTitle(item.name)
    return !name.isEmpty && item.name.count <= 24 && !groups.contains {
      $0.id != item.id && $0.name.caseInsensitiveCompare(name) == .orderedSame
    }
  }
  @discardableResult mutating func save(_ item: Group) -> Bool {
    guard valid(item) else { return false }
    var next = item
    next.name = PlantArrangement.cleanTitle(item.name)
    if let i = groups.firstIndex(where: { $0.id == item.id }) { groups[i] = next }
    else { groups.insert(next, at: 0) }
    return true
  }
  mutating func remove(_ id: UUID) { groups.removeAll { $0.id == id } }
  mutating func retain(_ ids: Set<String>) {
    for i in groups.indices { groups[i].members.formIntersection(ids) }
  }
  func containing(_ item: PlantArrangement) -> Set<UUID> {
    Set(groups.filter { $0.members.contains(item.id) }.map(\.id))
  }
  mutating func file(_ item: PlantArrangement, in selected: Set<UUID>) {
    for i in groups.indices {
      if selected.contains(groups[i].id) { groups[i].members.insert(item.id) }
      else { groups[i].members.remove(item.id) }
    }
  }
  func designs(_ saved: [PlantArrangement], in scope: Scope) -> [PlantArrangement] {
    switch scope {
    case .all: return saved
    case .unfiled:
      let filed = Set(groups.flatMap(\.members))
      return saved.filter { !filed.contains($0.id) }
    case .group(let id):
      guard let group = groups.first(where: { $0.id == id }) else { return [] }
      return saved.filter { group.members.contains($0.id) }
    }
  }
  static func codes(_ designs: [PlantArrangement]) -> Set<String> {
    Set(designs.flatMap { item in item.leaves.indices.map(item.photoCode) })
  }
}

// Album identity is independent of the pot, the position and the order of the catalogue.
struct LeafBook {
  struct Leaf: Identifiable {
    let plant: Plant
    let photo: Int
    var id: String { plant.sku + String(format: "/%02d", photo) }
    var texture: String { "mix/\(plant.sku)-\(photo)" }
  }
  static let storageKey = "tatata.favouriteLeaves"
  static func favourites(_ data: Data) -> Set<String> {
    (try? JSONDecoder().decode(Set<String>.self, from: data)) ?? []
  }
  static func toggling(_ id: String, in data: Data) -> Data {
    var ids = favourites(data)
    ids.formSymmetricDifference([id])
    return (try? JSONEncoder().encode(ids.sorted())) ?? data
  }

  let entries: [Leaf]
  init(_ plants: [Plant]) {
    entries = plants.flatMap { plant in
      (1...plant.leafCount).map { Leaf(plant: plant, photo: $0) }
    }
  }

  func filtered(favourites: Set<String>?, colour: Int?) -> [Leaf] {
    entries.filter { leaf in
      if let favourites, !favourites.contains(leaf.id) { return false }
      if let colour, !leaf.plant.palette.contains(where: { $0.rgb == colour }) { return false }
      return true
    }
  }

  // Every page is reproducible. Interleave different works before trying
  // other photos of the same work. Never substitute an out-of-filter leaf.
  static func ideas(for design: PlantArrangement, keeping slot: Int, pins: Set<Int>,
                    from leaves: [Leaf]) -> [PlantArrangement] {
    guard design.leaves.indices.contains(slot) else { return [] }
    let fixed = pins.union([slot]).intersection(design.leaves.indices)
    let free = design.leaves.indices.filter { !fixed.contains($0) }
    guard !free.isEmpty else { return [] }
    let held = Set(fixed.map(design.photoCode))
    let pool = leaves.filter { !held.contains($0.id) }.sorted {
      ($0.photo, $0.plant.sku) < ($1.photo, $1.plant.sku)
    }
    guard !pool.isEmpty else { return [] }
    var results = [PlantArrangement]()
    if free.count == 1 || pool.count == 1 {
      // A single favourite can be tried in either free position.
      for leaf in pool {
        for i in free where !design.leaves.indices.contains(where: { design.photoCode($0) == leaf.id }) {
          var next = design
          next.choose(leaf.plant.sku, photo: leaf.photo, at: i)
          results.append(next)
        }
      }
    } else {
      let a = free[0], b = free[1]
      // Give each eligible photo a turn in each free position. Pair
      // neighbours in a ring so 42 leaves yield 14 pages, not 574.
      for i in pool.indices {
        let left = pool[i], right = pool[(i + 1) % pool.count]
        var next = design
        next.choose(left.plant.sku, photo: left.photo, at: a)
        next.choose(right.plant.sku, photo: right.photo, at: b)
        if next != design { results.append(next) }
      }
    }
    return results
  }
}

struct ArrangementSelection {
  private(set) var items: [PlantArrangement] = []
  var canCompare: Bool { (2...3).contains(items.count) }
  mutating func swap(_ a:PlantArrangement, _ b:PlantArrangement) {
    guard let i = items.firstIndex(of:a), let j = items.firstIndex(of:b) else { return }
    items.swapAt(i,j)
  }
  mutating func replace(_ previous:PlantArrangement, with next:PlantArrangement) {
    guard !items.contains(next), let index = items.firstIndex(of:previous) else { return }
    items[index] = next
  }
  mutating func toggle(_ item: PlantArrangement) {
    if let i = items.firstIndex(of: item) { items.remove(at: i) }
    else if items.count < 3 { items.append(item) }
  }
}

// The directory is small. Only read the compressed byte ranges for visible
// cells, never the entire pack into the heap. See native/photos.py.
struct PhotoTiles {
  struct Level {
    let width, height, side, start: Int
    var columns: Int { (width + side - 1) / side }
    var rows: Int { (height + side - 1) / side }

    struct Window: Equatable {
      let x, y: Range<Int>
      var count: Int { x.count * y.count }
    }

    func window(in frame: CGRect, viewport: CGRect) -> Window {
      let clip = viewport.intersection(frame)
      guard !clip.isEmpty else { return Window(x: 0..<0, y: 0..<0) }
      let dx = frame.width / CGFloat(width), dy = frame.height / CGFloat(height)
      let x0 = max(0, Int((clip.minX - frame.minX) / dx) / side)
      let x1 = min(columns, Int(ceil((clip.maxX - frame.minX) / dx / CGFloat(side))))
      let y0 = max(0, Int((clip.minY - frame.minY) / dy) / side)
      let y1 = min(rows, Int(ceil((clip.maxY - frame.minY) / dy / CGFloat(side))))
      return Window(x: x0..<x1, y: y0..<y1)
    }

    func visible(in frame: CGRect, viewport: CGRect) -> [Int: CGRect] {
      frames(in: frame, window: window(in: frame, viewport: viewport))
    }

    func frames(in frame: CGRect, window: Window) -> [Int: CGRect] {
      let dx = frame.width / CGFloat(width), dy = frame.height / CGFloat(height)
      var cells = [Int: CGRect](minimumCapacity: window.count)
      for y in window.y {
        for x in window.x {
          cells[start + y * columns + x] = CGRect(
            x: frame.minX + CGFloat(x * side) * dx, y: frame.minY + CGFloat(y * side) * dy,
            width: CGFloat(min(side, width - x * side)) * dx,
            height: CGFloat(min(side, height - y * side)) * dy)
        }
      }
      return cells
    }
  }

  let levels: [Level]
  let offsets: [Int]
  private let data: Data
  init?(_ url: URL) {
    guard let bytes = try? Data(contentsOf: url, options: .alwaysMapped),
      bytes.count >= 16, bytes.starts(with: "TAT2".utf8) else { return nil }
    func word(_ i: Int) -> Int {
      bytes.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self))) }
    }
    let h = word(1), side = word(2), n = word(3)
    guard [5334, 8000, 12000].contains(h), side == 768 else { return nil }
    var result = [Level](), start = 0
    for divisor in h == 12000 ? [4, 2, 1] : [2, 1] {
      let level = Level(width: h * 3 / 4 / divisor, height: h / divisor, side: side, start: start)
      start += level.rows * level.columns
      result.append(level)
    }
    let base = 16 + n * 4
    guard start + 1 == n, bytes.count >= base else { return nil }
    let table = (0..<n).map { base + word(4 + $0) }
    guard table.first == base, table.last == bytes.count,
          zip(table, table.dropFirst()).allSatisfy({ $0 <= $1 }) else { return nil }
    levels = result
    offsets = table
    data = bytes
  }

  func jpeg(_ i: Int) -> Data {
    data.subdata(in: offsets[i]..<offsets[i+1])
  }
}

// MARK: Thread samples and physical scale

// Coordinates refer to the unrotated 1440 × 1920 single-leaf JPEG. Each colour
// is the per-channel median of a 9 × 9 grid at 2 px intervals inside the mask.
// These are photographic colours, independent of the catalogue's design tags.
struct ThreadSample: Identifiable {
  struct Site {
    let x, y, rgb: Int
    let name: Translation
    init(_ x: Int, _ y: Int, _ rgb: Int, _ zh: String, _ en: String, _ it: String) {
      self.x = x
      self.y = y
      self.rgb = rgb
      name = ["zh": zh, "en": en, "it": it]
    }
  }

  let sku: String
  let index: Int
  let site: Site
  var id: String { "\(sku).\(index)" }
  var photo: Int { sku == "ANA17" ? 1 : 2 }
  var path: String { "foliage-\(sku)-\(photo).jpg" }
  var hex: String { String(format: "#%06X", site.rgb) }
  var centre: CGPoint { CGPoint(x: CGFloat(site.x) / 1440, y: CGFloat(site.y) / 1920) }

  // Perceptual distance in OKLab, with linearised sRGB inputs.
  private static func lab(_ rgb: Int) -> SIMD3<Double> {
    func linear(_ n: Int) -> Double {
      let x = Double(n & 255) / 255
      return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
    let r = linear(rgb >> 16), g = linear(rgb >> 8), b = linear(rgb)
    let l = cbrt(0.4122214708*r + 0.5363325363*g + 0.0514459929*b)
    let m = cbrt(0.2119034982*r + 0.6806995451*g + 0.1073969566*b)
    let s = cbrt(0.0883024619*r + 0.2817188376*g + 0.6299787005*b)
    return SIMD3(0.2104542553*l + 0.793617785*m - 0.0040720468*s,
                 1.9779984951*l - 2.428592205*m + 0.4505937099*s,
                 0.0259040371*l + 0.7827717662*m - 0.808675766*s)
  }
  var nearest: [ThreadSample] {
    let target = Self.lab(site.rgb)
    let ranked = Self.all.filter { $0.sku != sku }.map { sample in
      let d = Self.lab(sample.site.rgb) - target
      return (sample, (d*d).sum())
    }.sorted { $0.1 < $1.1 }
    var seen = Set<String>()
    return Array(ranked.map(\.0).filter { seen.insert($0.sku).inserted }.prefix(3))
  }
  static func samples(_ sku: String) -> [Self] {
    (sites[sku] ?? []).enumerated().map { Self(sku: sku, index: $0.offset, site: $0.element) }
  }
  static let all = sites.keys.sorted().flatMap { samples($0) }
  static let sites: [String: [Site]] = [
    "CAB01": [
      .init(570, 980, 0xEFE3C4, "奶油白", "Cream", "Crema"),
      .init(490, 1190, 0xDB2A25, "绯红", "Scarlet", "Scarlatto"),
      .init(1020, 770, 0xFD919A, "珊瑚粉", "Coral pink", "Rosa corallo"),
      .init(940, 1140, 0x9FA55F, "嫩橄榄", "Light olive", "Oliva chiaro"),
      .init(840, 1500, 0x606930, "苔绿", "Moss", "Muschio")
    ],
    "CAB02": [
      .init(510, 900, 0xEBE4D8, "象牙白", "Ivory", "Avorio"),
      .init(840, 810, 0xDCBAB6, "藕粉", "Dusty pink", "Rosa cipria"),
      .init(770, 760, 0xE79AA4, "樱花粉", "Blossom", "Rosa ciliegio"),
      .init(320, 740, 0xD5D371, "香茅黄", "Lemongrass", "Citronella"),
      .init(1070, 970, 0xA6A348, "橄榄绿", "Olive", "Oliva")
    ],
    "CAC03": [
      .init(1020, 620, 0xEAE2CB, "亚麻白", "Linen", "Lino"),
      .init(730, 850, 0xD4D185, "麦秆黄", "Straw", "Paglia"),
      .init(320, 730, 0xC3C85A, "嫩芽绿", "Sprout", "Germoglio"),
      .init(800, 1070, 0x889742, "青苔", "Moss", "Muschio"),
      .init(780, 710, 0x55641E, "蕨绿", "Fern", "Felce")
    ],
    "ALA04": [
      .init(680, 1020, 0xEBC9C6, "贝壳粉", "Shell", "Conchiglia"),
      .init(790, 1100, 0xD0AEAC, "旧玫瑰", "Old rose", "Rosa antico"),
      .init(680, 910, 0xC5BDB5, "暖银", "Warm silver", "Argento caldo"),
      .init(470, 560, 0x5E6343, "橄榄灰", "Grey olive", "Grigio oliva"),
      .init(560, 790, 0x484C4D, "石墨", "Graphite", "Grafite")
    ],
    "BEB05": [
      .init(610, 1090, 0xCAC4BB, "珠灰", "Pearl", "Perla"),
      .init(830, 920, 0x9CA7A2, "灰绿", "Celadon", "Celadon"),
      .init(790, 1460, 0xB68B90, "玫瑰灰", "Ash rose", "Rosa cenere"),
      .init(1040, 710, 0x9C4850, "石榴红", "Garnet", "Granato"),
      .init(820, 790, 0x141312, "墨黑", "Ink", "Inchiostro")
    ],
    "BEA06": [
      .init(530, 1020, 0xE1CBC5, "粉瓷", "Porcelain", "Porcellana"),
      .init(710, 950, 0xA89B9D, "丁香灰", "Lilac grey", "Grigio lilla"),
      .init(710, 1180, 0x7B8A36, "苔绿", "Moss", "Muschio"),
      .init(930, 1140, 0x1F4B40, "孔雀绿", "Teal", "Verde petrolio"),
      .init(820, 860, 0x042521, "冷杉", "Fir", "Abete")
    ],
    "BEB07": [
      .init(980, 750, 0xD7D3A4, "薄荷白", "Mint cream", "Crema di menta"),
      .init(900, 1210, 0xEAA3BA, "樱粉", "Blossom", "Rosa ciliegio"),
      .init(430, 1000, 0xC5C84B, "青柠", "Lime", "Lime"),
      .init(950, 1200, 0x6E762E, "橄榄", "Olive", "Oliva"),
      .init(650, 1000, 0x152F28, "松绿", "Pine", "Pino")
    ],
    "BEB08": [
      .init(850, 880, 0xE8E3CF, "象牙白", "Ivory", "Avorio"),
      .init(990, 950, 0xBDC454, "抹茶", "Matcha", "Matcha"),
      .init(550, 1330, 0x94943B, "橄榄绿", "Olive", "Oliva"),
      .init(600, 460, 0x9F7B36, "焦糖", "Caramel", "Caramello"),
      .init(520, 840, 0x762F22, "可可", "Cocoa", "Cacao")
    ],
    "ANA09": [
      .init(700, 800, 0xD8D2C6, "珍珠白", "Pearl", "Perla"),
      .init(780, 680, 0x92A797, "鼠尾草", "Sage", "Salvia"),
      .init(730, 1290, 0x5F8871, "桉叶绿", "Eucalyptus", "Eucalipto"),
      .init(1140, 620, 0x2D5C53, "孔雀绿", "Teal", "Verde petrolio"),
      .init(740, 1090, 0x15312C, "墨绿", "Deep green", "Verde scuro")
    ],
    "BEC10": [
      .init(670, 640, 0xD6D1C5, "月白", "Moonlight", "Luna"),
      .init(720, 320, 0x7F936E, "鼠尾草", "Sage", "Salvia"),
      .init(380, 930, 0x3C582A, "苔绿", "Moss", "Muschio"),
      .init(390, 1190, 0x5B2B3D, "桑葚", "Mulberry", "Mora"),
      .init(800, 730, 0x2C1A28, "茄紫", "Aubergine", "Melanzana")
    ],
    "BEA11": [
      .init(780, 880, 0xCCD2DD, "银白", "Silver", "Argento"),
      .init(740, 1380, 0x7A8492, "雾蓝", "Mist", "Nebbia"),
      .init(940, 700, 0x1B448A, "钴蓝", "Cobalt", "Cobalto"),
      .init(630, 1060, 0x24365D, "靛蓝", "Indigo", "Indaco"),
      .init(610, 1070, 0x222D3C, "午夜蓝", "Midnight", "Blu notte")
    ],
    "BEB12": [
      .init(490, 900, 0xD1D1D1, "银灰", "Silver", "Argento"),
      .init(800, 980, 0x989899, "锡灰", "Pewter", "Peltro"),
      .init(610, 820, 0xBD6534, "赤陶", "Terracotta", "Terracotta"),
      .init(1040, 790, 0x214F48, "松绿", "Pine", "Pino"),
      .init(670, 690, 0x32253D, "梅紫", "Plum", "Prugna")
    ],
    "BEB13": [
      .init(970, 740, 0xD1D1D2, "银灰", "Silver", "Argento"),
      .init(690, 870, 0xE28797, "芍药粉", "Peony", "Peonia"),
      .init(630, 800, 0xC74B21, "柿橙", "Persimmon", "Cachi"),
      .init(1010, 990, 0x3F481E, "苔绿", "Moss", "Muschio"),
      .init(610, 1300, 0x3F2632, "桑紫", "Mulberry", "Mora")
    ],
    "CAB14": [
      .init(650, 1270, 0xE8E2D7, "象牙白", "Ivory", "Avorio"),
      .init(820, 940, 0xDFA19D, "杏粉", "Apricot", "Albicocca"),
      .init(470, 750, 0xABB862, "玫红", "Rose", "Rosa"),
      .init(740, 1050, 0xDE687B, "芽绿", "Sprout", "Germoglio"),
      .init(890, 1420, 0x75854C, "蕨绿", "Fern", "Felce")
    ],
    "ANA15": [
      .init(720, 640, 0x8D344C, "红醋栗", "Currant", "Ribes"),
      .init(690, 580, 0x642633, "酒红", "Burgundy", "Bordeaux"),
      .init(510, 910, 0x43222C, "紫檀", "Rosewood", "Palissandro"),
      .init(820, 450, 0x353738, "石墨", "Graphite", "Grafite"),
      .init(790, 930, 0x1F2020, "炭黑", "Charcoal", "Carbone")
    ],
    "CAB16": [
      .init(780, 930, 0xE5CDBC, "粉瓷", "Porcelain", "Porcellana"),
      .init(700, 1140, 0xD99CA3, "杏粉", "Apricot", "Albicocca"),
      .init(510, 1020, 0xD96E7C, "玫瑰粉", "Rose", "Rosa"),
      .init(760, 800, 0xBF4955, "胭脂", "Carmine", "Carminio"),
      .init(700, 280, 0xB08154, "蜂蜜", "Honey", "Miele")
    ],
    "ANA17": [
      .init(1140, 350, 0xB7B8A1, "米灰", "Greige", "Grigio beige"),
      .init(560, 1130, 0x929E52, "青柠", "Lime", "Lime"),
      .init(1130, 470, 0x5F7563, "鼠尾草", "Sage", "Salvia"),
      .init(630, 680, 0x283E2F, "松绿", "Pine", "Pino"),
      .init(560, 1320, 0x112718, "墨绿", "Deep green", "Verde scuro")
    ]
  ]
}

// Upright extents of the album masks at 50% coverage, before crop padding.
// DSR05650–52 and DSR05655–58 show CAB01's centre leaf at approximately
// 114 mm high. The common single-leaf plate has 1375 px over that span.
// Neither perspective nor an unknown bend in the original can be undone.
struct LeafMeasure: Identifiable, Equatable {
  let sku: String
  let photo: Int
  var id: String { "\(sku)-\(photo)" }
  var path: String { "mix/" + id }
  var correction: CGFloat { sku == "ANA17" && photo == 1 ? 1 / 0.818 : 1 }
  private var pxPerMM: CGFloat { (1375.0 / 114) / correction }
  var size: CGSize {
    guard let list = Self.bounds[sku], list.indices.contains(photo-1) else { return .zero }
    let (w,h) = list[photo-1]
    return CGSize(width: w / pxPerMM, height: h / pxPerMM)
  }
  // Match Resources.singleLeaf's original crop, including its narrow clear margin.
  var drawing: CGSize {
    if let crop = PlantArrangement.uprightCrop(sku, photo: photo) {
      return CGSize(width: crop.bounds.width / pxPerMM, height: crop.bounds.height / pxPerMM)
    }
    return CGSize(width: size.width + 8 / pxPerMM, height: size.height + 8 / pxPerMM)
  }
  static func leaves(_ sku: String) -> [Self] {
    (bounds[sku] ?? []).indices.map { Self(sku: sku, photo: $0 + 1) }
  }
  static func largest(_ sku: String) -> Self {
    leaves(sku).max { $0.size.height < $1.size.height } ?? Self(sku: sku, photo: 1)
  }
  static func fit(_ leaves: [Self], in cell: CGSize) -> CGFloat {
    leaves.map { min(cell.width / $0.drawing.width, cell.height / $0.drawing.height) }.min() ?? 1
  }
  static let bounds: [String: [(CGFloat,CGFloat)]] = [
    "CAB01": [(873, 1182), (1066, 1375), (833, 1103)],
    "CAB02": [(600, 1186), (886, 1587), (483, 926)],
    "CAC03": [(610, 1178), (886, 1614), (482, 930)],
    "ALA04": [(661, 1609), (938, 1714), (788, 1512)],
    "BEB05": [(858, 1200), (968, 1375)],
    "BEA06": [(597, 1410), (628, 1719), (402, 1005)],
    "BEB07": [(634, 1129), (803, 1437)],
    "BEB08": [(908, 1264), (1028, 1474)],
    "ANA09": [(889, 1092), (1007, 1242)],
    "BEC10": [(908, 1312), (1066, 1523)],
    "BEA11": [(637, 1403), (806, 1703), (479, 1174)],
    "BEB12": [(842, 1106), (1066, 1396)],
    "BEB13": [(942, 1551), (818, 1320)],
    "CAB14": [(948, 1178), (1047, 1516), (678, 916)],
    "ANA15": [(712, 1144), (852, 1376), (771, 1268)],
    "CAB16": [(721, 1156), (954, 1512), (818, 1280)],
    "ANA17": [(511, 2034), (473, 1973)]
  ]
}
