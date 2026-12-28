#!/usr/bin/env python3
"""Before a release: does updates.txt name the version that's in each addon folder and in its zip?
Then it writes LATEST_UPDATES.md from updates.txt: every update of every addon, newest day first."""
import datetime, html, os, re, sys, zipfile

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



def kind(what):                                  # (the same words as updatecheck.lua goes by)
    fix = re.search(r'\bfixe[ds]\b', what, re.I)
    new = re.search(r'\bNew\b', what) or 'first public version' in what.lower()
    return 'New + Fixes' if fix and new else 'Fixes' if fix else 'New' if new else 'Improvements'


def write_page():
    path = os.path.join(root, 'LATEST_UPDATES.md')
    days, day = {}, None                         # the page itself remembers when each version came out; one it doesn't know came out today
    if os.path.exists(path):
        for line in open(path, encoding='utf-8'):
            if m := re.match(r'### (\d{4}-\d\d-\d\d)', line):
                day = m.group(1)
            elif day and (m := re.match(r'- \*\*(\S+) (\S+)\*\*', line)):
                days[m.group(1), m.group(2)] = day
    today = datetime.date.today().isoformat()
    every, part = [], None
    for line in text.splitlines():
        if line.startswith('['):
            part = line.strip('[] ')
        elif part and '|' in line and not line.startswith('#'):
            version, what = (s.strip() for s in line.split('|', 1))
            every.append((days.get((part, version), today), part, version, what))
    out = ['# Latest Updates', '',
           "Every update of every addon, newest first. Gave up on one because of a bug? Look for it here: it may be fixed.", '',
           'To update, download the zip and unzip it over the old folder in `Windower/addons/`, then type `//lua reload <addonname>`. '
           'Your settings stay. Something still broken? Tell me on Discord: **@Draylo**', '',
           '## Newest Version Of Each Addon', '', '| Addon | Version | Updated | What Kind | Download |', '|---|---|---|---|---|']
    first = {}
    for e in every:
        first.setdefault(e[1], e)
    for d, part, version, what in sorted(first.values(), key=lambda e: e[1].lower()):
        if os.path.exists(os.path.join(root, 'downloads', part + '.zip')) and os.path.isdir(os.path.join(root, 'addons', part)):
            out.append(f'| {part} | {version} | {d} | {kind(what)} | [Zip](downloads/{part}.zip) |')
    out += ['', '## Day By Day']
    for d in sorted({e[0] for e in every}, reverse=True):
        out += ['', f'### {d}', '']
        for _, part, version, what in [e for e in every if e[0] == d]:
            shown = re.sub(r'([\\*_`\[\]])', r'\\\1', html.escape(what, quote=False))
            out.append(f'- **{part} {version}** ({kind(what)}): {shown}')
    open(path, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')


if not bad:
    write_page()
print('\n'.join(bad) or f'All {len(top)} addons match. LATEST_UPDATES.md is written: commit it too.')
sys.exit(1 if bad else 0)
