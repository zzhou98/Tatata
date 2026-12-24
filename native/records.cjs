// Visual descriptions and approximate thread palettes based on the 17 embroidery photos.
// Only the works listed on pages 4–8 of the product manual carry dimensions.
const tr = (zh, en, it) => ({ zh, en, it })
const measured = new Set([
  'CAB14',
  'BEB12',
  'CAC03',
  'CAB02',
  'BEB13',
  'BEA06',
  'BEB07',
  'ANA09',
  'BEB08',
  'BEC10',
])
const threads = {
  ivory: [0xf2e6cf, tr('象牙白', 'Ivory', 'Avorio')],
  scarlet: [0xc22a37, tr('绯红', 'Scarlet', 'Scarlatto')],
  rose: [0xe797ac, tr('玫瑰粉', 'Rose pink', 'Rosa')],
  blush: [0xf4c8cb, tr('浅粉', 'Blush pink', 'Rosa cipria')],
  lime: [0xb7c763, tr('嫩绿', 'Lime green', 'Verde lime')],
  forest: [0x183e35, tr('墨绿', 'Forest green', 'Verde bosco')],
  moss: [0x697a30, tr('苔绿', 'Moss green', 'Verde muschio')],
  black: [0x242126, tr('炭黑', 'Charcoal black', 'Nero carbone')],
  wine: [0x75283b, tr('酒红', 'Burgundy red', 'Rosso bordeaux')],
  silver: [0xd5d4d3, tr('银白', 'Silver white', 'Bianco argento')],
  navy: [0x1b386d, tr('午夜蓝', 'Midnight blue', 'Blu notte')],
  plum: [0x4d2b47, tr('梅紫', 'Plum purple', 'Viola prugna')],
  cocoa: [0x743d2a, tr('可可棕', 'Cocoa brown', 'Marrone cacao')],
  lilac: [0xd3bcd9, tr('淡紫', 'Lilac', 'Lilla')],
}
const designs = {
  CAB01: ['ivory scarlet moss', tr('绯红斑点', 'Scarlet flecks', 'Macchie scarlatte')],
  CAB02: ['blush ivory lime', tr('粉色细脉', 'Fine pink veins', 'Venature rosa sottili')],
  CAC03: ['ivory moss lime', tr('网状绿脉', 'Green vein network', 'Reticolo verde')],
  ALA04: ['rose forest blush', tr('深裂锯齿边', 'Deeply lobed edges', 'Margini incisi')],
  BEB05: ['silver cocoa rose', tr('放射状条纹', 'Radiating stripes', 'Striature a raggiera')],
  BEA06: ['forest blush ivory', tr('斜分斑锦', 'Diagonal variegation', 'Variegatura diagonale')],
  BEB07: ['blush forest lime', tr('深绿脉络', 'Dark green veins', 'Venature verde scuro')],
  BEB08: ['lime cocoa wine', tr('波浪叶缘', 'Wavy margins', 'Margini ondulati')],
  ANA09: [
    'forest ivory moss',
    tr('心形白脉', 'White veins on a heart', 'Foglia a cuore con vene bianche'),
  ],
  BEC10: ['plum silver forest', tr('银色斑块', 'Silver patches', 'Chiazze argentee')],
  BEA11: ['navy silver wine', tr('蓝底白斑', 'White spots on blue', 'Macchie bianche su blu')],
  BEB12: ['silver plum rose', tr('深色镶边', 'Dark edging', 'Bordo scuro')],
  BEB13: ['rose lilac wine', tr('星状红脉', 'Starburst of red veins', 'Venature rosse a stella')],
  CAB14: ['ivory rose lime', tr('粉色飞斑', 'Scattered pink flecks', 'Spruzzi rosa')],
  ANA15: ['black wine scarlet', tr('红脉心形叶', 'Red-veined heart', 'Cuore con venature rosse')],
  CAB16: ['rose wine ivory', tr('扇形浅脉', 'Fan of pale veins', 'Venature chiare a ventaglio')],
  ANA17: [
    'forest ivory moss',
    tr('长叶浅脉', 'Elongated leaf with pale veins', 'Foglia allungata a venature chiare'),
  ],
}
const labels = {
  find: tr(
    '名称、编号、配色或花语',
    'Name, code, colour or meaning',
    'Nome, codice, colore o significato',
  ),
  favorites: tr('我的收藏', 'Favourites', 'Preferiti'),
  savePiece: tr('收藏作品', 'Save to favourites', 'Aggiungi ai preferiti'),
  unsavePiece: tr('取消收藏', 'Remove from favourites', 'Rimuovi dai preferiti'),
  leafGradient: tr('叶色渐变', 'Leaf gradient', 'Sfumatura fogliare'),
  gradientTransparency: tr('背景透明度', 'Background opacity', 'Opacità sfondo'),
  cardTransparency: tr('卡片透明度', 'Card opacity', 'Opacità schede'),
  linkTransparency: tr('联动调节', 'Link sliders', 'Collega cursori'),
  gradientDetail: tr('应用到详情页', 'Apply to details', 'Applica ai dettagli'),
  gradientCards: tr('应用到卡片', 'Apply to cards', 'Applica alle schede'),
  allSeries: tr('全部系列', 'All collections', 'Tutte le collezioni'),
  Caladium: tr('彩叶芋', 'Caladium', 'Caladium'),
  Begonia: tr('秋海棠', 'Begonia', 'Begonia'),
  Anthurium: tr('花烛', 'Anthurium', 'Anthurium'),
  Alocasia: tr('海芋', 'Alocasia', 'Alocasia'),
  anyLeaves: tr('叶片数', 'Leaf count', 'N. foglie'),
  pair: tr('双叶', '2 leaves', '2 foglie'),
  triple: tr('三叶', '3 leaves', '3 foglie'),
  resetSearch: tr('显示全部作品', 'Show all works', 'Mostra tutte le opere'),
  noMatches: tr('没有符合条件的作品', 'No matches', 'Nessun risultato'),
  noSaved: tr(
    '轻点作品上的爱心，收藏喜欢的叶片。',
    'Tap the heart on a piece to save it here.',
    'Tocca il cuore su un’opera per salvarla qui.',
  ),
  record: tr('作品档案', 'Piece details', 'Scheda dell’opera'),
  sizeCM: tr(
    '约 15 × 8 × 6 厘米（高 × 宽 × 厚）',
    'Approx. 15 × 8 × 6 cm (H × W × D)',
    'Circa 15 × 8 × 6 cm (A × L × P)',
  ),
  assembly: tr('如何组装', 'How to assemble', 'Come si monta'),
  adjust: tr(
    '按喜欢的角度轻轻调整花杆。',
    'Gently angle the stems to your liking.',
    'Inclina delicatamente gli steli come preferisci.',
  ),
  attach: tr(
    '将每片绣叶背面的磁吸点对准一根花杆顶端。',
    'Align the magnet on each embroidered leaf with a stem tip.',
    'Allinea il magnete di ogni foglia ricamata con la punta di uno stelo.',
  ),
  finishPot: tr(
    '将铺面石倒入花盆，轻轻铺平。',
    'Pour the pebbles into the pot and spread them evenly.',
    'Versa i sassolini nel vaso e distribuiscili in modo uniforme.',
  ),
  sound: tr(
    'Tatata 的名字来自刺绣机落针的声音。我们想把这段让人放松的节奏，留在每一片叶子里。',
    'Tatata takes its name from the sound of our embroidery machine. We want each leaf to carry a little of that soothing rhythm.',
    'Tatata prende il nome dal suono della macchina da ricamo. Vorremmo che ogni foglia conservasse un po’ di quel ritmo rasserenante.',
  ),
}
module.exports = (plants, ui) => {
  Object.assign(ui, labels)
  for (const p of plants) {
    const [colors, motif] = designs[p.sku]
    p.palette = colors.split(' ').map((key) => ({ rgb: threads[key][0], name: threads[key][1] }))
    p.motif = motif
    p.hasManualSize = measured.has(p.sku)
  }
}
