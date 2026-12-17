#!/usr/bin/env python3
"""Before a release: does updates.txt name the version that's in each addon folder and in its zip?"""
import os, re, sys, zipfile

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
VERSION = re.compile(r"(?m)^_addon\.version\s*=\s*'([^']+)'")
bad = []

top, part = {}, None
text = open(os.path.join(root, 'updates.txt'), encoding='ascii').read()      # (plain letters only: the game can't show others)
if not text.startswith('# Draylo addon updates'):
    bad.append('updates.txt: the first line must stay "# Draylo addon updates"')
for line in text.splitlines():
    if line.startswith('['):
        part = line.strip('[] ')
    elif part and '|' in line and not line.startswith('#'):
        version, what = (s.strip() for s in line.split('|', 1))
        top.setdefault(part, version)
        if len(what) > 300:
            bad.append(f'{part} {version}: {len(what)} letters, 300 at most')

for name in sorted(os.listdir(os.path.join(root, 'addons'))):
    folder = os.path.join(root, 'addons', name)
    found = [m.group(1) for f in os.listdir(folder) if f.endswith('.lua')
             for m in [VERSION.search(open(os.path.join(folder, f), encoding='latin-1').read())] if m]
    zipped = []
    with zipfile.ZipFile(os.path.join(root, 'downloads', name + '.zip')) as z:
        for f in z.namelist():
            if f.endswith('.lua') and f.count('/') == 1:
                m = VERSION.search(z.read(f).decode('latin-1').replace('\r', ''))
                if m:
                    zipped.append(m.group(1))
        if not any(f.endswith('/updatecheck.lua') for f in z.namelist()):
            bad.append(f'{name}: no updatecheck.lua in the zip')
    if not (found and zipped) or not (found[0] == zipped[0] == top.get(name)):
        bad.append(f'{name}: folder {found}, zip {zipped}, updates.txt {top.get(name)}')

print('\n'.join(bad) or f'All {len(top)} addons match.')
sys.exit(1 if bad else 0)
