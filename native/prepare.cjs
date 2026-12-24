const fs = require('node:fs'),
  path = require('node:path')
const React = require('react'),
  { renderToStaticMarkup } = require('react-dom/server')
const sharp = require('sharp')
process.chdir(path.join(__dirname, '..'))
const dest = 'native/Tatata.swiftpm/',
  out = dest + 'Resources/'
async function raster(component, props, name, width) {
  const body = renderToStaticMarkup(React.createElement(component, props))
    .replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" color="#183f30" ')
    .replaceAll('currentColor', '#183f30')
    .replaceAll('var(--yellow)', '#ffda3e')
  await sharp(Buffer.from(body), { density: name.startsWith("leaf-") ? 972 : 320 })
    .resize(width)
    .png()
    .toFile(out + name + '.png')
}
;(async () => {
  const vite = await import('vite')
  const server = await vite.createServer({
    server: { middlewareMode: true, hmr: false, watch: null },
    optimizeDeps: { noDiscovery: true },
  })
  const lib = await server.ssrLoadModule('/src/data/library.ts')
  const { ui } = await server.ssrLoadModule('/src/data/ui.ts')
  const { LeafDrawing } = await server.ssrLoadModule('/src/components/LeafDrawing.tsx')
  const { Seal } = await server.ssrLoadModule('/src/components/Seal.tsx')
  await server.close()
  const images = new Set([
    'products/white-small.webp',
    'products/black-small.webp',
  ])
  for (const p of lib.plants) {
    await raster(LeafDrawing, { sku: p.sku }, 'leaf-' + p.sku, 2160)
    if (process.argv.includes('--leaves-only')) continue
    p.productImages = p.productImages.filter(src => !src.startsWith('products/' + p.sku.toLowerCase() + '-'))
    for (const src of [p.cover, ...p.productImages, ...p.realPlantImages]) images.add(src)
  }
  if (process.argv.includes('--leaves-only')) return
  for (const src of images) fs.copyFileSync('public/' + src, out + src.replaceAll('/', '_'))
  await require("./black-pot.cjs")()
  await require("./planters.cjs")(lib.plants, out)
  require("./records.cjs")(lib.plants, ui)
  const browser = await require('playwright').chromium.launch()
  try {
    const page = await browser.newPage({ viewport: { width: 384, height: 384 } })
    const seal = renderToStaticMarkup(React.createElement(Seal, { id: 'home' }))
    await page.setContent(
      '<style>body{margin:0;color:#183f30;--yellow:#ffda3e;font-family:Arial}svg{display:block;width:384px}</style>' +
        seal,
    )
    await page.screenshot({ path: out + 'seal.png', omitBackground: true })
  } finally {
    await browser.close()
  }
  await sharp('public/brand/tatata.svg', { density: 144 })
    .resize(760)
    .png()
    .toFile(out + 'tatata.png')
  await sharp('native/Icon.svg', { density: 144 })
    .resize(1024)
    .removeAlpha()
    .png()
    .toFile(dest + 'Assets.xcassets/AppIcon.appiconset/Icon.png')
  for (const plant of lib.plants) {
    const trial = 'comparison-trial-' + plant.sku + '.png'
    if (fs.existsSync(out + trial)) plant.comparisonImage = trial
  }
  fs.writeFileSync(out + 'catalog.json', JSON.stringify({ plants: lib.plants, ui }, null, 1))
  console.log(lib.plants.length, images.size)
})()
