"""Where a visitor is, from Xray's geoip.dat. Run: python tests/test_visitor_country.py"""
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, HERE)
from geoip_local import Countries  # noqa: E402

fails = 0


def check(name, ok):
    global fails
    fails += not ok
    print(('ok   ' if ok else 'FAIL ') + name)


dat = os.path.join(HERE, 'bin', 'geoip.dat')
with tempfile.TemporaryDirectory() as d:
    tab = os.path.join(d, 'geoip.tab')
    c = Countries(dat, tab)
    want = {'93.50.1.1': 'IT', '5.90.1.1': 'IT', '5.160.1.1': 'IR', '85.100.1.1': 'TR',
            '85.100.1.2': 'TR', '8.8.8.8': 'US', '10.0.0.1': None, '127.0.0.1': None,
            '0.0.0.0': None, '255.255.255.255': None, '::ffff:93.50.1.1': 'IT', '2001:db8::1': None}
    for ip, cc in want.items():
        check(f'{ip} is {cc}', c.country(ip) == cc)
    t = time.time()
    again = Countries(dat, tab)
    check('table is reused', all(again.country(i) == cc for i, cc in want.items()) and time.time() - t < 1)
    with open(tab, 'r+b') as f:
        f.truncate(100000)
    check('a damaged table is built again', Countries(dat, tab).country('93.50.1.1') == 'IT')
    check('starts are sorted', all(a < b for a, b in zip(c._starts, c._starts[1:])))
    gone = Countries(os.path.join(d, 'nothing.dat'), os.path.join(d, 'x'))
    check('no file, no answer', gone.country('93.50.1.1') is None)
sys.exit(bool(fails))
