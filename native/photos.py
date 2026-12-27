"""Pack sRGB masters for offline browsing. Requires Pillow."""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import argparse
import io
import json
import struct
from PIL import Image

Image.MAX_IMAGE_PIXELS = 120_000_000
ROOT = Path(__file__).parent
SOURCE = Path.home() / 'Downloads/叶子图'
OUT = ROOT / 'Tatata.swiftpm/Resources'
TILE = 768


def photos():
    for sku, count in json.loads((ROOT / 'leaf-counts.json').read_text()).items():
        prefix = sku[-2:] + ' ' + sku + ' '
        pot, = (SOURCE / '带盆第三版').glob(prefix + '*.png')
        yield pot, 'products_' + sku[-2:]
        positions = ['组合', '左叶'] + (['中叶'] if count == 3 else []) + ['右叶']
        for index, position in enumerate(positions):
            leaf = SOURCE / '叶子图第二版' / f'{pot.stem} - {index:02} {position}.png'
            yield leaf, 'foliage-' + sku + (f'-{index}' if index else '')


def pack(entry, output=OUT):
    path, key = entry
    with Image.open(path) as master:
        assert master.mode == 'RGB' and master.size in ((9000, 12000), (6000, 8000))
        master.load()
        # Row-major JPEG tiles. A compact little-endian directory permits
        # random access without creating thousands of bundle resources.
        payload = io.BytesIO()
        offsets = [0]
        for divisor in ([4, 2, 1] if master.height == 12000 else [2, 1]):
            level = master.reduce(divisor) if divisor > 1 else master
            for y in range(0, level.height, TILE):
                for x in range(0, level.width, TILE):
                    tile = level.crop((x, y, min(x+TILE, level.width), min(y+TILE, level.height)))
                    # Uniform paper needs no overlay. Equal offsets leave
                    # the continuous base photograph visible in that cell.
                    if any(lo < 205 or hi-lo > 24 for lo, hi in tile.getextrema()):
                        tile.save(payload, 'JPEG', quality=91, subsampling=0)
                    offsets.append(payload.tell())
        target = output / (key + '.tiles')
        with target.with_suffix('.partial').open('wb') as f:
            f.write(struct.pack('<4sIII', b'TAT2', master.height, TILE, len(offsets)))
            f.write(struct.pack(f'<{len(offsets)}I', *offsets))
            f.write(payload.getbuffer())
        target.with_suffix('.partial').replace(target)
        preview = master.resize((1440, 1920), Image.Resampling.LANCZOS, reducing_gap=2)
        preview.save(output / (key + '.jpg'), quality=93, subsampling=0)
        preview.resize((660, 880), Image.Resampling.LANCZOS).save(
            output / (key + '-small.jpg'), quality=90, subsampling=0)
        print(key, len(offsets)-1, payload.tell(), flush=True)


def planters():
    for color, name in [('white', '白石盆'), ('black', '黑石盆')]:
        for suffix, rods in [('-2', '双杆'), ('', '三杆')]:
            path = SOURCE / '带盆第三版' / f'00 {name}{rods}.png'
            key = f'products_{color}{suffix}-small.webp'
            with Image.open(path) as master:
                assert master.mode == 'RGB' and master.size == (9000, 12000)
                preview = master.resize((900, 1200), Image.Resampling.LANCZOS, reducing_gap=2)
                preview.save(OUT / key, quality=94, method=6)
            print(key, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--leaves-only', action='store_true', help='Only combinations and individual leaves')
    group.add_argument('--pots-only', action='store_true', help='Keep all existing foliage files')
    args = parser.parse_args()
    entries = [(p, k) for p, k in photos() if not args.pots_only or k.startswith('products_')]
    if args.leaves_only:
        entries = [(p, k) for p, k in entries if k.startswith('foliage-')]
        assert {p for p, _ in entries} == set((SOURCE / '叶子图第二版').glob('*.png'))
    assert len(entries) == (17 if args.pots_only else 60 if args.leaves_only else 77)
    assert all(p.is_file() for p, _ in entries)
    with ProcessPoolExecutor(3) as pool:
        list(pool.map(pack, entries))
    if not args.leaves_only:
        planters()
