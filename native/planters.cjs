const path = require('node:path')
const sharp = require('sharp')
const counts = require('./leaf-counts.json')

// Counts were checked against the embroidery photographs, not the reference plants.
module.exports = async function preparePlanters(plants, out) {
  for (const plant of plants) {
    const count = counts[plant.sku]
    if (count !== 2 && count !== 3) throw Error('Check leaves for ' + plant.sku)
    plant.leafCount = count
  }
  for (const color of ['white', 'black']) {
    await sharp(path.join(__dirname, color + '-2.png'))
      .resize(600)
      .webp({ quality: 92 })
      .toFile(path.join(out, 'products_' + color + '-2-small.webp'))
  }
}
