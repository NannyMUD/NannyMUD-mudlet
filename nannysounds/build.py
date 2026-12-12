"""Build NannySounds.mpackage (config.lua + NannySounds.xml + the sounds under game/) from
nannysounds.lua. The sounds themselves come from make_pack.py.

Run from anywhere:  python nannysounds/build.py
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from xml.sax.saxutils import escape

here = os.path.dirname(os.path.abspath(__file__))
lua = open(os.path.join(here, 'nannysounds.lua'), encoding='utf-8').read()

# the script must compile, or Mudlet runs none of it
lj = shutil.which('luajit')
if lj:
    with tempfile.NamedTemporaryFile('w', suffix='.lua', delete=False, encoding='utf-8') as t:
        t.write(lua)
    r = subprocess.run([lj, '-e', 'assert(loadfile([[' + t.name.replace('\\', '/') + ']]))'],
                       capture_output=True, text=True)
    os.remove(t.name)
    if r.returncode != 0:
        sys.exit('build: the script does not compile:\n' + r.stderr)
else:
    print('build: no luajit on PATH, the script was not compiled')

m = re.search(r'^G\.VERSION = "([^"]+)"', lua, re.M)
if not m:
    sys.exit('build: no G.VERSION = "..." line in nannysounds.lua')
# one version for the bundle: NannySounds ships in the same release as NannyBasics
nb = open(os.path.join(here, '..', 'basics', 'nannybasics.lua'), encoding='utf-8').read()
n = re.search(r'^N\.VERSION = "([^"]+)"', nb, re.M)
if n and n.group(1) != m.group(1):
    sys.exit('build: G.VERSION %s differs from NannyBasics %s; bump both' % (m.group(1), n.group(1)))

xml = '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE MudletPackage>
<MudletPackage version="1.001">
\t<ScriptPackage>
\t\t<Script isActive="yes" isFolder="no">
\t\t\t<name>NannySounds</name>
\t\t\t<packageName></packageName>
\t\t\t<script>%s</script>
\t\t\t<eventHandlerList />
\t\t</Script>
\t</ScriptPackage>
</MudletPackage>
''' % escape(lua)

config = '''mpackage = "NannySounds"
title = "NannySounds: sound effects for NannyMUD's combat, souls and events"
description = [[Plays the sound cues NannyMUD sends: hits by damage type and how hard they land,
misses, deaths, wielding and wearing. Type `nanny sfx on` (or `sfx on` without NannyBasics).]]
version = "%s"
author = "Elrohir"
''' % m.group(1)

game = os.path.join(here, 'game')
if not os.path.isdir(game):
    sys.exit('build: no game/ folder; run make_pack.py first')
pkg = os.path.join(here, 'NannySounds.mpackage')
n = 0
with zipfile.ZipFile(pkg, 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('config.lua', config)
    z.writestr('NannySounds.xml', xml)
    for d, _, files in os.walk(game):
        for f in sorted(files):
            if f.endswith(('.ogg', '.wav', '.txt')):
                p = os.path.join(d, f)
                z.write(p, os.path.relpath(p, here).replace('\\', '/'))
                n += 1
print('build: %s (version %s; %d files, %d kB)' % (pkg, m.group(1), n, os.path.getsize(pkg) // 1024))
