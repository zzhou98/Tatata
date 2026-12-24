const sharp = require('sharp')
const path = require('node:path')
module.exports = async function exportBlackPot() {
  const img = sharp(path.join(__dirname, 'ANA15-black.png'))
  const dest = path.join(__dirname, 'Tatata.swiftpm/Resources/products_15')
  await img.clone().webp({quality: 95, smartSubsample:true}).toFile(dest+'.webp')
  await img.clone().resize(660,880).webp({quality: 91, smartSubsample:true}).toFile(dest+'-small.webp')
}
if (require.main === module) module.exports()
