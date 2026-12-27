"""Export the approved pairs to a fresh staging directory, never to the masters."""
import argparse
import csv
import hashlib
import json
import struct
from concurrent.futures import ProcessPoolExecutor
from functools import partial
from pathlib import Path

from photos import ROOT, SOURCE, pack

GALLERY = SOURCE / '对比稿/Tatata 植物对照 · 17 款拟真定稿汇总'
APPROVED = '26849f6e5bc41a351d4e33b08ef784cf19941f6806762f41a7ce0eacb59d67bb'
INDEX = 'e890c080131cb8323a056819597a92a322f1c8adeb91ee1bcbb803012aa829f4'


def verify(path, digest):
    with path.open('rb') as stream:
        if hashlib.file_digest(stream, 'sha256').hexdigest() != digest:
            raise ValueError(f'Unexpected file: {path}')


def pairs(root):
    manifest = root / '定稿.sha256'
    index = root / '核验/来源与校验.tsv'
    verify(manifest, APPROVED)
    verify(index, INDEX)
    hashes = {name: digest for digest, name in
              (line.split('  ', 1) for line in manifest.read_text().splitlines())}
    counts = json.loads((ROOT / 'leaf-counts.json').read_text())
    with index.open(encoding='utf-8-sig', newline='') as stream:
        for row in csv.DictReader(stream, delimiter='\t'):
            sku = row['产品编码']
            name = row['汇总相对路径']
            left, right = Path(row['第二版刺绣路径']), root / name
            if (left.name != right.name or left.name.split()[1] != sku
                    or counts.pop(sku) != int(row['叶数'])
                    or hashes.pop(name) != row['母版SHA-256']):
                raise ValueError(f'Pair mismatch: {sku}')
            for path, digest, key in [(left, row['刺绣SHA-256'], 'foliage-'),
                                      (right, row['母版SHA-256'], 'comparison-')]:
                verify(path, digest)
                with path.open('rb') as stream:
                    header = stream.read(26)
                if (struct.unpack_from('>II', header, 16) != (9000, 12000) or header[25] != 2
                        or (path == right and header[24] != int(row['位深']))):
                    raise ValueError(f'Expected 9000 × 12000 RGB: {path}')
                yield path, key + sku
    if counts or hashes:
        raise ValueError('Missing SKU or unused master')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('stage', type=Path)
    parser.add_argument('--gallery', type=Path, default=GALLERY)
    args = parser.parse_args()
    entries = list(pairs(args.gallery))
    print('Verified', len(entries), 'masters', flush=True)
    args.stage.mkdir()
    with ProcessPoolExecutor(2) as pool:
        list(pool.map(partial(pack, output=args.stage), entries))
