"""Add the paired slap (SLS_SlapAttacker / SLS_SlapVictim) to SL Survival's FNIS behaviour file and list.

FNIS for Modders is not needed: each new state is a copy of the existing acyclic "b -a" state SLS_BendOver_GetUp1 with
its own names, ids and clip. New events are appended at the end, so the ids of the existing ones do not move.

usage: python -I add_slap_states.py <hkxc.exe> <stock behaviour.hkx> <stock list.txt> <work dir> <out behaviour.hkx> <out list.txt>
Always reads the stock files (work/backups/SLS_slap_anim_2026-12-22/stock), so it can be run again at any time.
"""
import os
import re
import subprocess
import sys

NEW = ['SLS_SlapAttacker', 'SLS_SlapVictim']
TEMPLATE = ['#0011', '#0010', '#0013', '#0012', '#0009', '#0006']  # binding, IsActive, triggers, clip, MG, state
OLD_EVENT, OLD_CLIP = 'SLS_BendOver_GetUp1', 'SLS_BendOver_LeadOut'
OLD_EVENT_ID = 11


def once(s, old, new):
    assert s.count(old) == 1, (s.count(old), old)
    return s.replace(old, new)


def block(xml, oid):
    m = re.search(r'\t\t<hkobject name="%s" .*?\n\t\t</hkobject>\n' % oid, xml, re.S)
    assert m, oid
    return m


def grow(text, param, add, extra):
    """numelements of an array parameter += add, and extra appended before its closing tag."""
    m = re.search(r'(\t+)<hkparam name="%s" numelements="(\d+)">(.*?)\n\1</hkparam>' % param, text, re.S)
    assert m, param
    n = int(m.group(2))
    new = '%s<hkparam name="%s" numelements="%d">%s\n%s\n%s</hkparam>' % (m.group(1), param, n + add, m.group(3), extra, m.group(1))
    return text[:m.start()] + new + text[m.end():], n


def in_block(xml, oid, fn):
    m = block(xml, oid)
    return xml[:m.start()] + fn(m.group(0)) + xml[m.end():]


def patch(xml):
    next_id = max(int(x) for x in re.findall(r'<hkobject name="#(\d+)"', xml)) + 1
    states, clones, first_event = [], '', None
    n_events = int(re.search(r'name="eventNames" numelements="(\d+)"', xml).group(1))
    n_states = 6
    for k, name in enumerate(NEW):
        ids = {}
        for old in TEMPLATE:
            ids[old] = '#%04d' % next_id
            next_id += 1
        for old in TEMPLATE:
            b = block(xml, old).group(0)
            b = re.sub(r'#\d{4}', lambda m: ids.get(m.group(0), m.group(0)), b)  # shared enter/exit events keep their ids
            b = b.replace(OLD_EVENT, name).replace(OLD_CLIP, name)
            if old == '#0006':
                b = once(b, '<hkparam name="stateId">0</hkparam>', '<hkparam name="stateId">%d</hkparam>' % (n_states + k))
            clones += '\n' + b
        states.append(ids['#0006'])

    first = re.search(r'\t{4}<hkobject>\n.*?\n\t{4}</hkobject>', block(xml, '#0039').group(0), re.S).group(0)
    trans = []
    for k in range(len(NEW)):
        t = once(first, '<hkparam name="eventId">%d<' % OLD_EVENT_ID, '<hkparam name="eventId">%d<' % (n_events + k))
        trans.append(once(t, '<hkparam name="toStateId">0<', '<hkparam name="toStateId">%d<' % (n_states + k)))

    def machine(b):
        return once(b, '<hkparam name="states" numelements="6">\n\t\t\t\t#0006 #0014 #0019 #0024 #0029 #0034\n',
                    '<hkparam name="states" numelements="8">\n\t\t\t\t#0006 #0014 #0019 #0024 #0029 #0034 %s\n' % ' '.join(states))

    def strings(b):
        return grow(b, 'eventNames', 2, '\n'.join('\t\t\t\t<hkcstring>%s</hkcstring>' % n for n in NEW))[0]

    def infos(b):
        one = '\t\t\t\t<hkobject>\n\t\t\t\t\t<hkparam name="flags">0</hkparam>\n\t\t\t\t</hkobject>'
        return grow(b, 'eventInfos', 2, one + '\n' + one)[0]

    xml = in_block(xml, '#0039', lambda b: grow(b, 'transitions', 2, '\n'.join(trans))[0])
    xml = in_block(xml, '#0005', machine)
    xml = in_block(xml, '#0110', strings)
    xml = in_block(xml, '#0108', infos)
    m = block(xml, '#0034')
    return xml[:m.end()] + clones + xml[m.end():]


def convert(hkxc, src, dst, fmt):
    subprocess.run([hkxc, 'convert', '-i', src, '-o', dst, '-v', fmt], check=True)


def main():
    hkxc, stock, stock_list, work, out, out_list = sys.argv[1:]
    a, b, back, same = (os.path.join(work, n) for n in ('stock.xml', 'new.xml', 'back.xml', 'same.hkx'))
    convert(hkxc, stock, a, 'xml')
    xml = open(a, encoding='ascii', newline='').read()
    crlf = '\r\n' in xml
    new = patch(xml.replace('\r\n', '\n'))
    open(b, 'w', encoding='ascii', newline='').write(new.replace('\n', '\r\n') if crlf else new)
    convert(hkxc, a, same, 'amd64')
    print('round trip of the stock file byte-identical:', open(same, 'rb').read() == open(stock, 'rb').read())
    convert(hkxc, b, out, 'amd64')
    convert(hkxc, out, back, 'xml')

    def names(p):
        t = open(p, encoding='ascii').read()
        ev = re.findall(r'<hkcstring>([^<]*)<', re.search(r'name="eventNames".*?</hkparam>', t, re.S).group(0))
        ids = set(re.findall(r'<hkobject name="(#\d+)"', t))
        dangling = set(re.findall(r'#\d{4}', t)) - ids
        return ev, len(ids), dangling, re.findall(r'animationName">([^<]*)<', t)
    e0, n0, _, c0 = names(a)
    e1, n1, dang, c1 = names(back)
    assert e1 == e0 + NEW and n1 == n0 + 12 and not dang and len(c1) == len(c0) + 2, (e1, n0, n1, dang, c1)
    print('ok: events %d -> %d, objects %d -> %d, clips +%s' % (len(e0), len(e1), n0, n1, sorted(set(c1) - set(c0))))

    t = open(stock_list, encoding='ascii', newline='').read()
    assert NEW[0] not in t
    anchor = "' Horny ="
    assert t.count(anchor) == 1
    add = ("' Slap ==============================================================\r\n\r\n"
           "' paired by script: the attacker stands at X -54 Y -27 of the victim, both face the same way\r\n"
           + ''.join('b -a %s %s.hkx\r\n' % (n, n) for n in NEW) + '\r\n')
    open(out_list, 'w', encoding='ascii', newline='').write(t.replace(anchor, add + anchor))


if __name__ == '__main__':
    main()
