"""Build NannyMUD-UI.mpackage (config.lua + NannyMUD-UI.xml) from launcher.lua, after its test.

Run from anywhere:  python launcher/build.py
"""
import datetime
import os
import subprocess
import sys
import zipfile
from xml.sax.saxutils import escape

here = os.path.dirname(os.path.abspath(__file__))

def read(name):
    return open(os.path.join(here, name), encoding='utf-8').read()

if subprocess.call(['luajit', os.path.join(here, 'test_launcher.lua')]) != 0:
    sys.exit('build: test_launcher.lua failed')

xml = '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE MudletPackage>
<MudletPackage version="1.001">
	<ScriptPackage>
		<Script isActive="yes" isFolder="no">
			<name>NannyMUD-UI</name>
			<packageName></packageName>
			<script>%s</script>
			<eventHandlerList />
		</Script>
	</ScriptPackage>
</MudletPackage>
''' % escape(read('launcher.lua'))

out = os.path.join(here, 'NannyMUD-UI.mpackage')
# Mudlet's package repository wants the time it was made
made = datetime.datetime.now().astimezone().isoformat(timespec='seconds')
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('config.lua', read('config.lua').rstrip('\n') + '\ncreated = "%s"\n' % made)
    z.writestr('NannyMUD-UI.xml', xml)
    z.write(os.path.join(here, 'LICENSE'), 'LICENSE')
    # where Mudlet and its package site look for it
    z.write(os.path.join(here, 'icon.png'), '.mudlet/Icon/NannyMUD-UI.png')
print('build: %s (%.1f kB)' % (out, os.path.getsize(out) / 1024.0))
