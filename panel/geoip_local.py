"""IP address → country, out of the geoip.dat that Xray already ships with.

No package and no network: the file is on every machine the panel runs on. It
is a protobuf of 19 MB listing networks by country, too slow to read at each
start, so the IPv4 part is boiled down once to a sorted table of about a
megabyte or two next to the database and searched there.

    table := b'VGEO1' + size and mtime of the source (2 × uint64)
             + count (uint32) + starts (uint32 × n) + codes (2 bytes × n)

Each entry holds from its start up to the next one; '--' means nobody's.
"""
import array
import bisect
import ipaddress
import os
import struct
import sys
import tempfile
import threading

MAGIC = b'VGEO1'
_HEAD = struct.Struct('<5sQQI')
_lock = threading.Lock()


def _varint(b, i):
    n = shift = 0
    while True:
        c = b[i]
        i += 1
        n |= (c & 127) << shift
        if c < 128:
            return n, i
        shift += 7


def _fields(b, i, end):
    """(field, value) pairs; a value is a number or a (start, end) slice."""
    while i < end:
        key, i = _varint(b, i)
        if key & 7 == 2:
            n, i = _varint(b, i)
            yield key >> 3, (i, i + n)
            i += n
        elif key & 7 == 0:
            v, i = _varint(b, i)
            yield key >> 3, v
        else:
            raise ValueError('not a geoip.dat')


def _networks(b):
    """(first address, last address, country) for each IPv4 network."""
    for _, (i, end) in _fields(b, 0, len(b)):
        code, cidrs, inverse = '', [], False
        for f, v in _fields(b, i, end):
            if f == 1:
                code = b[v[0]:v[1]].decode('ascii', 'replace').upper()
            elif f == 2:
                cidrs.append(v)
            elif f == 3:
                inverse = bool(v)
        # The rest are services: google, telegram, private…
        if len(code) != 2 or not code.isalpha() or inverse:
            continue
        for a, z in cidrs:
            ip, prefix = None, 0
            for f, v in _fields(b, a, z):
                if f == 1:
                    ip = b[v[0]:v[1]]
                elif f == 2:
                    prefix = v
            if ip is None or len(ip) != 4 or prefix > 32:
                continue
            size = 1 << (32 - prefix)
            first = int.from_bytes(ip, 'big') & ~(size - 1)
            yield first, first + size - 1, code


def _build(dat):
    with open(dat, 'rb') as f:
        nets = sorted(_networks(f.read()))
    starts, codes, free = array.array('I'), bytearray(), 0
    for first, last, code in nets:
        if last < free:
            continue
        first = max(first, free)
        if first > free:
            starts.append(free)
            codes += b'--'
        if not codes or codes[-2:] != code.encode() or first > free:
            starts.append(first)
            codes += code.encode()
        free = last + 1
    if free <= 0xFFFFFFFF:
        starts.append(free)
        codes += b'--'
    return starts, bytes(codes)


class Countries:
    def __init__(self, dat, table):
        self._dat, self._table = dat, table
        self._starts = self._codes = None
        self._failed = False

    def _load(self):
        st = os.stat(self._dat)
        want = (MAGIC, st.st_size, int(st.st_mtime))
        try:
            with open(self._table, 'rb') as f:
                head = _HEAD.unpack(f.read(_HEAD.size))
                if head[:3] == want:
                    starts = array.array('I')
                    starts.frombytes(f.read(head[3] * 4))
                    codes = f.read(head[3] * 2)
                    if sys.byteorder == 'big':
                        starts.byteswap()
                    if len(starts) == head[3] and len(codes) == head[3] * 2:
                        return starts, codes
        except (OSError, struct.error, ValueError):
            pass
        starts, codes = _build(self._dat)
        try:
            out = array.array('I', starts)
            if sys.byteorder == 'big':
                out.byteswap()
            fd, tmp = tempfile.mkstemp(dir=os.path.dirname(self._table))
            with os.fdopen(fd, 'wb') as f:
                f.write(_HEAD.pack(*want, len(starts)) + out.tobytes() + codes)
            os.replace(tmp, self._table)
        except OSError:
            pass  # Read-only disk: it is built again next time.
        return starts, codes

    def warm(self):
        """Reads the table now. False when there is nothing to read."""
        with _lock:
            if self._starts is None and not self._failed:
                try:
                    self._starts, self._codes = self._load()
                except Exception:
                    self._failed = True
        return self._starts is not None

    def country(self, ip):
        """Two letters, or None when unknown."""
        addr = ipaddress.ip_address(ip)
        if addr.version == 6:
            addr = addr.ipv4_mapped
        if addr is None or not self.warm():
            return None
        i = bisect.bisect_right(self._starts, int(addr)) - 1
        code = self._codes[2 * i:2 * i + 2].decode() if i >= 0 else '--'
        return None if code == '--' else code


if __name__ == '__main__':
    c = Countries(sys.argv[1], sys.argv[2])
    c.warm()
    for ip in sys.argv[3:]:
        print(ip, c.country(ip))
