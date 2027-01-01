# Build the single-archive SexLab Survival Repack (no FOMOD): exactly what the owner's MO2 profile resolves from the
# "SexLab Survival" separator block, minus the private / third-party-dependent mods, plus AutoSEQ's .seq.
#   python -I build_flat.py [--archive]
# Layering = MO2 priority (profiles\Default\modlist.txt, top wins). Our .pex headers get neutral strings, per-mod docs
# are dropped (one repack README instead), the stage is grepped for private strings before packing.
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = r'C:\Modding\MO2'
M = os.path.join(ROOT, 'mods')
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STAGE = os.path.join(HERE, 'stage_flat')
NAME = 'SexLab Survival Repack'
VERSION = 'Beta 1.2'  # Beta 1.0 = owner's choice 2026-11-12 (after 3.2 alpha); 1.0.1 = bugfix release 2026-12-13;
# 1.1 = several fixes (SKSE menu 0.9.5/0.9.6, All In One key) 2026-12-17; 1.2 = slaps, shame tasks, kennel 2027-01-01
# (ships the installed SL Survival.esp again)
BLOCK_SEP = 'SexLab Survival_separator'
EXCLUDE = {
    'Amputator NG - SL Survival Patch',            # needs Amputator.esm; ships with Amputator Framework Reborn
    'SL Survival Guards - Viking Patch',           # own page (needs Vikings armor)
    'SL Survival.esp-VoiceFiles',                  # own page (voice pack)
    'SL Survival.esp-VoiceFiles NEW',
    'SexLab Survival Repack - Voices',             # the same pack since the merge (RUS-142)
    'SexLab Survival Repack - Voices External',    # Expansion voices: extra file on the voice pack page
}
# owner: AutoSEQ always has the freshest .seq; it wins over the mod's own copy (unshipped plugins are dropped below)
SEQ = {'SEQ\\' + f: os.path.join(M, r'AutoSEQ\Seq', f) for f in os.listdir(os.path.join(M, r'AutoSEQ\Seq'))
       if f.lower().endswith('.seq')}
# release-only replacements: the begging patch without the Diary of Mine master (work\SLS_begging\release_no_dom.py)
OVERRIDE = {'SLS Begging Conditions.esp': os.path.join(ROOT, r'work\SLS_begging\release\SLS Begging Conditions.esp'),
            # the repack's own BSA, as released in 3.0.1: the active copy in the mod folder is a Faster Archives
            # repack of the same 141 files (checked 2026-11-09) and stays out of the release
            'SL Survival - Textures.bsa': os.path.join(M, 'SexLab Survival Repack', 'SL Survival - Textures.bsa.mohidden'),
            # SLS rewrites this list from the MCM in the live game: the release gets a frozen copy without the races of
            # local-only plugins (the live file had gained Far From the Frontier and UBE_AllRace entries)
            r'SKSE\Plugins\StorageUtilData\SL Survival\RaceLoadSizes.json': os.path.join(HERE, 'release', 'RaceLoadSizes.json')}

sys.path.insert(0, os.path.join(HERE, 'tools'))
from pex_scrub import scrub  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, 'work', 'sls_merge'))
import layout  # noqa: E402  (merged SLS mod: our files are the ones that differ from stock SLS)

CANON = {'scripts': 'Scripts', 'source': 'Source', 'skse': 'SKSE', 'plugins': 'Plugins', 'textures': 'textures',
         'meshes': 'meshes', 'interface': 'interface', 'sound': 'Sound', 'voice': 'Voice', 'seq': 'SEQ'}


def canon(rel):
    parts = rel.replace('/', '\\').split('\\')
    return '\\'.join(CANON.get(p.lower(), p) if i < len(parts) - 1 else p for i, p in enumerate(parts))


# merged into the core folder on 2026-11-08 for local use only: needs UBE_AllRace.esp, so it is not part of the
# standalone archive (release later as an optional UBE component or fold its records into SL Survival.esp)
RELEASE_DROP = {'sl survival - ube tongues.esp'}


def skip(rel):
    r = rel.lower()
    top = r.split('\\')[0]
    return (top in ('docs', 'fomod') or r == 'meta.ini' or r.endswith(('.pdb', '.bak', '.log')) or
            r.endswith('.md') and '\\' not in r or r in RELEASE_DROP or
            r.endswith('.mohidden'))  # MO2 hides these from the game: never ship them (the 24 MB old Textures.bsa)


KID = 'zzz_sls_bikiniarmor_kid.ini'
# The mod folder keeps only the sources of recently changed scripts since 2026-12-24. The release ships all of them:
# mod folder > work\SLS_integration\src > the copy of Beta 1.1, the last one only while the compiled script is unchanged.
OLD = os.path.join(ROOT, r'work\backups\release_builder_2026-12-24\pruned\SexLab Survival Repack Beta\Scripts\Source')
OLD_MANIFEST = os.path.join(ROOT, r'work\backups\sls_beta1.1_stage_manifest.json')
SRC = [os.path.join(ROOT, 'work', *p) for p in (('SLS_integration', 'src'), ('SLSFramework', 'papyrus', 'source'))]


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def add_sources():
    old = {f['path'].lower(): f['sha256'] for f in json.load(open(OLD_MANIFEST, encoding='utf-8'))['files']}
    src = {f.lower(): os.path.join(d, f) for d in reversed(SRC) for f in os.listdir(d) if f.lower().endswith('.psc')}
    prev = {f.lower(): f for f in os.listdir(OLD) if f.lower().endswith('.psc')}
    scripts = os.path.join(STAGE, 'Scripts')
    out = os.path.join(scripts, 'Source')
    have = {f.lower() for f in os.listdir(out)}
    count, missing = [0, 0], []
    for pex in sorted(f for f in os.listdir(scripts) if f.lower().endswith('.pex')):
        name = pex[:-4].lower() + '.psc'
        if name in have:
            continue
        unchanged = old.get('scripts\\' + pex.lower()) == sha(os.path.join(scripts, pex))
        if unchanged and name in prev and old.get('scripts\\source\\' + name) == sha(os.path.join(OLD, prev[name])):
            shutil.copy2(os.path.join(OLD, prev[name]), out)
            count[0] += 1
        elif name in src:
            shutil.copy2(src[name], out)
            count[1] += 1
        else:
            missing.append(pex)
    print('sources: %d as in Beta 1.1, %d from SLS_integration; none for %d scripts: %s' % (*count, len(missing), missing[:12]))


def block_mods():
    body = open(os.path.join(ROOT, 'profiles', 'Default', 'modlist.txt'), encoding='utf-8').read().splitlines()[1:]
    end = body.index('-' + BLOCK_SEP)
    start = max(i for i, l in enumerate(body[:end]) if l.endswith('_separator')) + 1
    return [l[1:] for l in body[start:end] if l.startswith('+') and l[1:] not in EXCLUDE]  # top = highest priority


def main():
    mods = block_mods()
    files = {}  # key -> (rel, src, mod); lowest priority first so higher overwrites
    for mod in reversed(mods):
        base = os.path.join(M, mod)
        for dp, dn, fn in os.walk(base):
            for f in fn:
                rel = os.path.relpath(os.path.join(dp, f), base)
                if not skip(rel):
                    files[canon(rel).lower()] = (canon(rel), os.path.join(dp, f), mod)
    for rel, src in SEQ.items():
        files[rel.lower()] = (rel, src, 'AutoSEQ')
    for rel, src in OVERRIDE.items():
        if rel.lower() not in files:
            sys.exit('override target not staged: ' + rel)
        files[rel.lower()] = (rel, src, 'release')
    # newer KID versions read Data\KeywordItemDistributor, older ones only the Data root: ship the file in both places
    kid = files['keyworditemdistributor\\zzz_sls_bikiniarmor_kid.ini']
    files[KID] = ('zzz_SLS_BikiniArmor_KID.ini', kid[1], kid[2])
    # every .seq must match a plugin we ship (Revision Tweaks has its own SGE quest since 2026-10-24)
    plugins = {k for k in files if '\\' not in k and k.endswith(('.esp', '.esm', '.esl'))}
    for k in [k for k in files if k.startswith('seq\\') and k[4:-4] + '.esp' not in plugins]:
        del files[k]
    if os.path.exists(STAGE):
        shutil.rmtree(STAGE)
    ours = {'SL Survival - Patches', 'SexLab Survival Framework', 'SL Survival - SexLab P+ 2.19 Patch',
            'houseCARL - SL Survival - Hopeless Escorts Generic Voice', 'SL Survival - Hopeless Escorts Faces'}
    scrubbed = 0
    for rel, src, mod in files.values():
        dst = os.path.join(STAGE, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(src, dst)
        pex = dst.lower().endswith('.pex')
        mine = pex and (mod in ours or mod == layout.CORE_NAME and layout.is_ours(rel, src))
        if mine and scrub(dst):
            scrubbed += 1
    add_sources()
    docs = os.path.join(STAGE, 'docs')
    os.makedirs(docs, exist_ok=True)
    shutil.copy2(os.path.join(HERE, 'docs', NAME + '__README.md'), docs)
    # privacy sweep: private paths/names and the pseudonym in our text, plugins, scripts and the DLL
    bad = re.compile(os.environ.get('LEAK_PATTERNS', r'(?i)users[\\/]').encode())
    text = ('.pex', '.psc', '.json', '.ini', '.txt', '.md', '.xml', '.dll', '.esp', '.esl', '.seq')
    hits = []
    for dp, dn, fn in os.walk(STAGE):
        for f in fn:
            full = os.path.join(dp, f)
            if f.lower().endswith(text):
                m = bad.search(open(full, 'rb').read())
                if m:
                    hits.append(f'{os.path.relpath(full, STAGE)}: {m.group(0)!r}')
    if hits:
        print('PRIVATE STRINGS:')
        for h in hits[:60]:
            print('  ' + h)
        sys.exit(1)
    man = {'name': NAME, 'version': VERSION, 'mods': mods, 'files': []}
    for dp, dn, fn in os.walk(STAGE):
        for f in sorted(fn):
            full = os.path.join(dp, f)
            man['files'].append({'path': os.path.relpath(full, STAGE), 'size': os.path.getsize(full),
                                 'sha256': hashlib.sha256(open(full, 'rb').read()).hexdigest()})
    open(os.path.join(docs, NAME + '__manifest.json'), 'w', encoding='utf-8').write(json.dumps(man, indent=1))
    by = {}
    for rel, src, mod in files.values():
        by[mod] = by.get(mod, 0) + 1
    print('layers (top wins):', *[f'\n  {m}: {by.get(m, 0)}' for m in mods + ['AutoSEQ']])
    print(f'staged {len(man["files"])} files, {sum(x["size"] for x in man["files"]) / 1e6:.0f} MB, pex scrubbed {scrubbed}')
    if '--archive' in sys.argv:
        out = os.path.join(os.path.expanduser('~'), 'Desktop', f'{NAME}.7z')  # owner: no version in the file name
        if os.path.exists(out):
            os.remove(out)
        subprocess.check_call([r'C:\Program Files\7-Zip\7z.exe', 'a', '-t7z', '-mx=7', '-mmt=on', out, '.\\*'], cwd=STAGE,
                              stdout=subprocess.DEVNULL)
        print('archive', out, f'{os.path.getsize(out) / 1e6:.0f} MB')


if __name__ == '__main__':
    main()
