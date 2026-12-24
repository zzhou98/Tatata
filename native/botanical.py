"""Pack only approved root-level photographs into the native zoom format."""
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import json, re, hashlib, struct
from PIL import Image

root = Path(__file__).resolve().parent
src = Path.home() / 'Downloads/叶子图/真实植物图第一版'
out = root / 'Tatata.swiftpm/Resources'


def pack(path):
    sku, number = re.fullmatch(r'\d\d (\w{5}) .+ - (\d\d) 试样.png', path.name).groups()
    key = f'plants_{sku}-{number}'
    with Image.open(path) as im:
        assert im.size == (4000, 5334) and im.mode == 'RGB'
        for suffix, size, quality in [('', (1440,1920),94), ('-small',(660,880),91)]:
            im.resize(size,Image.Resampling.LANCZOS).save(out / (key+suffix+'.jpg'),quality=quality,subsampling=0)
        target = out / (key+'.tiles')
        with target.with_suffix('.partial').open('wb') as stream:
            # 3x4 preview tiles and 6x7 full-size tiles, plus end offset.
            base = 16 + 55*4
            stream.seek(base)
            offsets = [0]
            for level in (im.reduce(2), im):
                for y in range(0,level.height,768):
                    for x in range(0,level.width,768):
                        tile = level.crop((x,y,min(level.width,x+768),min(level.height,y+768)))
                        tile.save(stream,'JPEG',quality=92,subsampling=0)
                        offsets.append(stream.tell()-base)
            assert len(offsets)==55
            stream.seek(0)
            stream.write(struct.pack('<4sIII55I', b'TAT2',5334,768,55,*offsets))
        target.with_suffix('.partial').replace(target)
    print(key,flush=True)
    return dict(sku=sku,number=number,path='plants/'+key[7:]+'.jpg',file=path.name,sha256=hashlib.sha256(path.read_bytes()).hexdigest())


if __name__ == '__main__':
    files = sorted(p for p in src.glob('* 试样.png') if p.is_file() and not p.is_symlink())
    assert len(files)==94
    with ProcessPoolExecutor(4) as pool:
        manifest = list(pool.map(pack,files))
    assert len({m['path'] for m in manifest})==94
    (root/'botanical.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
