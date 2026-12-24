// Map the source asset identifiers to the matching embroidery SKU.
const fs = require('node:fs')
const path = require('node:path')
const sharp = require('sharp')
const source = process.argv[2] || path.join(require('node:os').homedir(), 'Downloads', '叶子图')
const files = fs.readdirSync(source)
const mapping = {
  CAB01:'e88c7852', CAB02:'23da640b', CAC03:'ed09b825', ALA04:'1ada1dba',
  BEB05:'3c576d0f', BEA06:'91b933f9', BEB07:'29df5c09', BEB08:'69070693',
  ANA09:'11aa59d5', BEC10:'05d3491c', BEA11:'c622aa43', BEB12:'a2aa8498',
  BEB13:'75d9758f', CAB14:null, ANA15:'142da412', CAB16:'ad5c6366',
  ANA17:'9d08097e'
}
;(async () => {
  for (const [sku, id] of Object.entries(mapping)) {
    if (process.argv[3] && process.argv[3] !== sku) continue
    // The original Daydream export omitted the right-hand leaf.
    const matches = id === null ? [path.join(__dirname, 'CAB14-three.png')] :
      files.filter(name=>name.startsWith('exec-'+id+'-') && name.endsWith('.png'))
        .map(name => path.join(source, name))
    if(matches.length!==1) throw Error('Missing or ambiguous source for '+sku)
    const photo=sharp(matches[0])
    const target=path.join(__dirname,'Tatata.swiftpm','Resources','foliage-'+sku+'.webp')
    const info=await photo.webp({ quality:94, effort:5,smartSubsample:true }).toFile(target)
    console.log(sku,info.width,info.height,info.size)
  }
})()
