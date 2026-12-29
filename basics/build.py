"""Build NannyBasics.mpackage (config.lua + NannyBasics.xml) from nannybasics.lua.

Two shared files are vendored identically with the mapper and prepended into the single
shipped script, so an installed copy carries them without needing separate files: the border
coordinator (border.lua) and the xml tag reader (xmlcore.lua). Each is wrapped in an
immediately-called function because it ends with a `return`, which would otherwise abort the
combined chunk. In the monorepo the mapper's copies are diffed against ours to catch drift.
xmlcolours.lua, NannyBasics' own, goes after the body.

Run from anywhere:  python basics/build.py
"""
import datetime
import os
import sys
import re
import shutil
import subprocess
import tempfile
from xml.sax.saxutils import escape

here = os.path.dirname(os.path.abspath(__file__))

def rev_of(src):
    m = re.search(r'^local REV = (\d+)$', src, re.M)
    return int(m.group(1)) if m else 0

def vendored(name):
    src = open(os.path.join(here, name), encoding='utf-8').read()
    # Vendoring discipline: the copies must stay byte-identical. The mapper's copy is at
    # ../nmp/client/lua in the MUD repo and at ../mapper/lua in the public NannyMUD-mudlet repo.
    for mirror in (os.path.join(here, '..', 'nmp', 'client', 'lua', name),
                   os.path.join(here, '..', 'mapper', 'lua', name)):
        mirror = os.path.normpath(mirror)
        if os.path.isfile(mirror) and open(mirror, encoding='utf-8').read() != src:
            sys.exit('build: %s has drifted from\n  %s\nresync the two copies before building.' % (name, mirror))
    # The newest copy wins at load by its REV, so a changed file must carry a higher REV than
    # the committed one, or an older copy in another package could beat it. Checked against git
    # HEAD when there is one.
    try:
        # HEAD:./ is relative to cwd, so this works wherever the folder sits in its repo
        committed = subprocess.run(['git', 'show', 'HEAD:./' + name], cwd=here,
                                   capture_output=True, text=True, encoding='utf-8')
    except OSError:
        committed = None
    if committed and committed.returncode == 0 and committed.stdout.replace('\r\n', '\n') != src.replace('\r\n', '\n'):
        if rev_of(src) <= rev_of(committed.stdout):
            sys.exit('build: %s changed since the last commit but its REV is still %d; raise it.'
                     % (name, rev_of(src)))
    return src

border = vendored('border.lua')
xmlcore = vendored('xmlcore.lua')

body = open(os.path.join(here, 'nannybasics.lua'), encoding='utf-8').read()
colours = open(os.path.join(here, 'xmlcolours.lua'), encoding='utf-8').read()
changes = open(os.path.join(here, 'changes.lua'), encoding='utf-8').read()
chatcmds = open(os.path.join(here, 'chatcmds.lua'), encoding='utf-8').read()
# '_ =' keeps Lua 5.1 from reading '(function()' as a call of the line before. The parts that
# do not need the body go first: an error in the body's start-up then cannot skip them.
lua = '-- vendored border coordinator (see border.lua); shared byte-for-byte with the mapper.\n' \
      'local _ = (function()\n' + border + '\nend)()\n\n' \
      '-- vendored xml tag reader (see xmlcore.lua); shared byte-for-byte with the mapper.\n' \
      '_ = (function()\n' + xmlcore + '\nend)()\n\n' \
      '-- the game\'s colours in xml mode (see xmlcolours.lua)\n' \
      '_ = (function()\n' + colours + '\nend)()\n\n' \
      '-- what changed, release by release (see changes.lua)\n' \
      '_ = (function()\n' + changes + '\nend)()\n\n' \
      '-- the command each line talks with (see chatcmds.lua)\n' \
      '_ = (function()\n' + chatcmds + '\nend)()\n\n' + body
# modules that use the body's NannyBasics, after it; in development the body reads them itself
for name in ('banner.lua', 'clicks.lua', 'strip.lua', 'complete.lua', 'chatweb.lua', 'chatfilter.lua', 'profile.lua', 'vikings.lua', 'khorne.lua', 'dark.lua', 'rows.lua', 'peek.lua', 'timers.lua', 'ones.lua', 'killfx.lua', 'foehp.lua', 'foresee.lua', 'alerts.lua', 'settings.lua', 'glow.lua', 'import.lua', 'leave.lua'):
    mod = open(os.path.join(here, name), encoding='utf-8').read()
    lua += '\n\n-- see %s\n_ = (function()\n%s\nend)()\n' % (name, mod)

# the whole script must compile, or Mudlet runs none of it
lj = shutil.which('luajit')
if lj:
    with tempfile.NamedTemporaryFile('w', suffix='.lua', delete=False, encoding='utf-8') as t:
        t.write(lua)
    chunk = 'assert(loadfile([[' + t.name.replace('\\', '/') + ']]))'
    r = subprocess.run([lj, '-e', chunk], capture_output=True, text=True)
    os.remove(t.name)
    if r.returncode != 0:
        sys.exit('build: the script does not compile:\n' + r.stderr)
else:
    print('build: no luajit on PATH, the script was not compiled')

xml = '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE MudletPackage>
<MudletPackage version="1.001">
\t<ScriptPackage>
\t\t<Script isActive="yes" isFolder="no">
\t\t\t<name>NannyBasics</name>
\t\t\t<packageName></packageName>
\t\t\t<script>%s</script>
\t\t\t<eventHandlerList />
\t\t</Script>
\t</ScriptPackage>
</MudletPackage>
''' % escape(lua)

out = os.path.join(here, 'NannyBasics.xml')
with open(out, 'w', encoding='utf-8', newline='\n') as f:
    f.write(xml)

# The .mpackage is what ships: the script plus a config.lua, whose version is what Mudlet's
# package manager (mpkg) compares. That version is N.VERSION, so it lives in one place.
import zipfile
m = re.search(r'^N\.VERSION = "([^"]+)"', body, re.M)
if not m:
    sys.exit('build: no N.VERSION = "..." line in nannybasics.lua')
config = '''mpackage = "NannyBasics"
title = "A complete interface for NannyMUD: gauges, chat, party and guild panes"
description = [[# NannyBasics

A complete interface for [NannyMUD](https://nannymud.lysator.liu.se/), drawn from the game's own
data. Install it and log in; there is nothing to set up.

## What you see

- **Gauges** for your health and spell points, and for the foe you are fighting. The health bar
  pulses as you run low.
- **Score card:** the way to your next level, experience per hour, gold, stats, and how toxic, full
  and loaded you are.
- **Chat** with a tab for each channel and for tells. Drag a tab out and it becomes a pane of its
  own. Each has an input line that talks where you are looking.
- **Party pane** with everyone's health and spell points, and who leads and who is elsewhere.
- **Guild panes** for Strigoi, druids, alchemists and vampires, and a card where each cooldown fills
  up as it recharges. The game does not say how long they last, so NannyBasics learns it.

## Handy things

- **Click to act.** Exits in the text are links, and so are monsters in the game's xml mode, with a
  menu you choose.
- **Tab completes** the names in what you just looked at.
- **Your colours** on the game's text, sounds or a flash for what matters to you, and a filter for
  what does not.
- **Two characters at once:** a small pane shows what happens to the other one, with its health.

## Layout

Every pane can be dragged, stacked, resized or closed, and stays where you put it. With
**ElrohirMapper** installed, the map sits in the same layout.

---

`nanny help` lists every command, `nanny settings` opens the choices, and `nanny update` gets the
newest version.

[Source and manual](https://github.com/NannyMUD/NannyMUD-mudlet/tree/main/basics), MIT licence.]]
icon = "NannyBasics.png"
version = "%s"
author = "Elrohir"
created = "%s"
''' % (m.group(1), datetime.datetime.now().astimezone().isoformat(timespec='seconds'))
pkg = os.path.join(here, 'NannyBasics.mpackage')
with zipfile.ZipFile(pkg, 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('config.lua', config)
    z.writestr('NannyBasics.xml', xml)
    z.write(os.path.join(here, 'LICENSE'), 'LICENSE')
    # where Mudlet and its package site look for it
    z.write(os.path.join(here, 'icon.png'), '.mudlet/Icon/NannyBasics.png')
    # the banner clock's and the spells' pictures; Mudlet unpacks them under <profile>/NannyBasics/
    for sub in ('clock', 'spells', 'panes'):
        art = os.path.join(here, 'art', sub)
        for name in sorted(os.listdir(art)):
            if name.endswith(('.png', '.jpg', '.txt')):
                z.write(os.path.join(art, name), 'art/' + sub + '/' + name)
    # the bundled alert sounds (see sounds/make_sounds.py)
    snd = os.path.join(here, 'sounds')
    for name in sorted(os.listdir(snd)):
        if name.endswith('.wav'):
            z.write(os.path.join(snd, name), 'sounds/' + name)
print('build: %s (version %s; %d bytes of Lua: %d border + %d body)'
      % (pkg, m.group(1), len(lua), len(border), len(body)))
