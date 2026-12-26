"""Builds assets/ads.srs, the list behind "Block ads & trackers" on desktop.

    python tool/build_ad_list.py path/to/geosite.dat path/to/sing-box

Takes CATEGORY-ADS-ALL out of an Xray geosite.dat, the same file the panel
uses, and compiles it for sing-box. Prints how many names went in.
"""
import json
import pathlib
import subprocess
import sys
import tempfile


def varint(b, i):
    r = shift = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 127) << shift
        shift += 7
        if c < 128:
            return r, i


def fields(b):
    i = 0
    while i < len(b):
        key, i = varint(b, i)
        if key & 7 == 0:
            v, i = varint(b, i)
        elif key & 7 == 2:
            n, i = varint(b, i)
            v = b[i:i + n]
            i += n
        else:
            raise ValueError('not a geosite.dat')
        yield key >> 3, v


def ads(path):
    for _, site in fields(pathlib.Path(path).read_bytes()):
        parts = list(fields(site))
        if parts[0][1].decode().upper() != 'CATEGORY-ADS-ALL':
            continue
        for field, v in parts[1:]:
            if field == 2:
                d = dict(fields(v))
                yield d.get(1, 0), d[2].decode()


# Iranian ad and tracking hosts the upstream list does not have. Each was seen
# loading ads or trackers on a real site; keep it to hosts that do only that.
MISSED = [
    'adexo.ir', 'adexofiles.ir', 'yektanet.ir', 'digiad.ir', 'a1.parto.media',
    'matomo.parto.media', 'matomo.iransamaneh.com', 'analytics.qalam.group',
    'metricat.ir', 'trackevent.ir', 'analyt.ir',
]

KINDS = {0: 'domain_keyword', 1: 'domain_regex', 2: 'domain_suffix', 3: 'domain'}
geosite, core = sys.argv[1:]
rule = {}
for kind, name in [*ads(geosite), *((2, n) for n in MISSED)]:
    # The dot keeps "ads.com" from matching "myads.com".
    if kind == 2:
        rule.setdefault('domain', []).append(name)
        name = '.' + name
    rule.setdefault(KINDS[kind], []).append(name)
if len(rule['domain']) <= len(MISSED):
    sys.exit('no CATEGORY-ADS-ALL in ' + geosite)

out = pathlib.Path(__file__).parent.parent / 'assets' / 'ads.srs'
with tempfile.TemporaryDirectory() as tmp:
    src = pathlib.Path(tmp) / 'ads.json'
    src.write_text(json.dumps({'version': 3, 'rules': [rule]}))
    subprocess.run([core, 'rule-set', 'compile', '--output', str(out), str(src)], check=True)
print(len(rule['domain']), 'names,', out.stat().st_size // 1024, 'KB')
