"""Check the three built packages as Mudlet's package repository does: python tools/check_packages.py

The rules are those of validate-mpackage.yml in Mudlet/mudlet-package-repository. The listeners for
sent commands it finds are listed, not failed: a maintainer looks at them by hand.
"""
import os
import re
import subprocess
import sys
import zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
bad = 0

def fail(name, why):
    global bad
    bad += 1
    print('FAIL %s: %s' % (name, why))

for folder, name in (('mapper', 'ElrohirMapper'), ('basics', 'NannyBasics'), ('launcher', 'NannyMUD-UI')):
    path = os.path.join(ROOT, folder, name + '.mpackage')
    if not os.path.isfile(path):
        fail(name, 'not built')
        continue
    z = zipfile.ZipFile(path)
    if 'config.lua' not in z.namelist():
        fail(name, 'no config.lua')
        continue
    config = z.read('config.lua').decode('utf-8')
    for key in ('mpackage', 'title', 'version', 'created', 'author', 'description'):
        if key + ' =' not in config:
            fail(name, 'config.lua has no "%s ="' % key)
    # config.lua is run as Lua there and in Mudlet
    r = subprocess.run(['luajit', '-e', 'assert(loadstring(io.read("*a")))() io.write(mpackage, "\\n", icon or "")'],
                       input=config, capture_output=True, text=True, encoding='utf-8')
    said = r.stdout.split('\n')
    if r.returncode != 0 or said[0] != name:
        fail(name, 'config.lua does not run, or names another package')
    elif not said[1] or '.mudlet/Icon/' + said[1] not in z.namelist():
        fail(name, 'the icon is missing')
    listens = []
    for entry in z.infolist():
        text = z.read(entry).decode('utf-8', 'replace')
        if re.search(r'os\.exec|lfs\.rmdir', text):
            fail(name, entry.filename + ' holds a call that is never let in')
        n = text.count('sysDataSendRequest')
        if n:
            listens.append('%s (%d)' % (entry.filename, n))
    print('%-14s %4d files %5d kB  looked at by hand: %s'
          % (name, len(z.namelist()), os.path.getsize(path) // 1024, ', '.join(listens) or 'nothing'))

print('all passed' if bad == 0 else '%d failed' % bad)
sys.exit(1 if bad else 0)
