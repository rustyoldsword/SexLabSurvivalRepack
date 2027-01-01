# Which records of the old plugin changed or vanished in the new one: python -I check_esp_kept.py OLD.esp NEW.esp
# Form ids are compared through the master lists, so a new master that shifts the index does not count as a change.
import struct
import sys
import zlib


def load(path):
    d = open(path, 'rb').read()
    head = d[24:24 + struct.unpack_from('<I', d, 4)[0]]
    masters, o = [], 0
    while o < len(head):
        t, n = head[o:o + 4], struct.unpack_from('<H', head, o + 4)[0]
        if t == b'MAST':
            masters.append(head[o + 6:o + 5 + n].decode())
        o += 6 + n
    out = {}

    def walk(o, e):
        while o < e:
            size, = struct.unpack_from('<I', d, o + 4)
            if d[o:o + 4] == b'GRUP':
                walk(o + 24, o + size)
                o += size
                continue
            flags, fid = struct.unpack_from('<II', d, o + 8)
            body = d[o + 24:o + 24 + size]
            if flags & 0x40000:
                body = zlib.decompress(body[4:])
            i = fid >> 24
            out[(masters[i] if i < len(masters) else 'self', fid & 0xFFFFFF)] = (d[o:o + 4].decode(), flags, body)
            o += 24 + size
    walk(24 + struct.unpack_from('<I', d, 4)[0], len(d))
    return masters, struct.unpack_from('<I', d, 8)[0], out


m1, f1, a = load(sys.argv[1])
m2, f2, b = load(sys.argv[2])
print('masters', m1, '->', m2, 'flags', hex(f1), hex(f2))
# a dropped or added master moves the index byte of every form id: such a byte is no change
shift = {m1.index(m): m2.index(m) for m in m1 if m in m2}
shift[len(m1)] = len(m2)


def same(x, y):
    return x[:2] == y[:2] and len(x[2]) == len(y[2]) and all(p == q or shift.get(p) == q for p, q in zip(x[2], y[2]))


print(len(a), '->', len(b), 'records; lost', [k for k in a if k not in b],
      '; changed', [(k, a[k][0]) for k in a if k in b and not same(a[k], b[k])])
