import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import stat

parser = argparse.ArgumentParser()
parser.add_argument('--portal', required=True)
parser.add_argument('--card', required=True)
parser.add_argument('--backup-dir', required=True)
args = parser.parse_args()
path = Path(args.portal)
original = path.read_bytes()
text = original.decode('utf-8')
match = re.search(r'<section class="genre" id="g-clients">.*?</section>', text, re.S)
if not match:
    raise SystemExit('Clients section not found; no changes')
section = match.group(0)
url = 'https://eita.bizsp.net/'
if url in section:
    print(json.dumps({'status': 'already-present', 'path': str(path)}))
    raise SystemExit(0)
if url in text:
    raise SystemExit('Link exists outside clients section; no changes')
anchor = '<div class="genre-body" id="body-clients"><div class="inner"><div class="grid">'
if section.count(anchor) != 1:
    raise SystemExit('Unexpected section layout; no changes')
before_count = len(re.findall(r'<a\b[^>]*class="card"', section))
display_count = re.search(r'<span class="g-count">(\d+) \u4ef6</span>', section)
if not display_count or int(display_count.group(1)) != before_count:
    raise SystemExit('Existing count inconsistent; no changes')
newline = '\r\n' if '\r\n' in text else '\n'
card = Path(args.card).read_text(encoding='utf-8').strip('\r\n').replace('\n', newline)
section = section.replace(anchor, anchor + newline + newline + card, 1)
section = re.sub(r'(<span class="g-count">)\d+( \u4ef6</span>)', lambda m: m.group(1) + str(before_count + 1) + m.group(2), section, count=1)
updated = (text[:match.start()] + section + text[match.end():]).encode('utf-8')
if updated.count(url.encode()) != 1:
    raise SystemExit('Duplicate link; no changes')
backup_dir = Path(args.backup_dir)
backup_dir.mkdir(parents=True, exist_ok=True)
stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
backup = backup_dir / ('portal-before-eita-' + stamp + '.html')
backup.write_bytes(original)
temporary = path.with_name(path.name + '.eita-' + stamp + '.tmp')
temporary.write_bytes(updated)
os.chmod(temporary, stat.S_IMODE(path.stat().st_mode))
if path.read_bytes() != original:
    raise SystemExit('Concurrent change detected; original preserved')
os.replace(temporary, path)
print(json.dumps({'status': 'updated', 'cards_before': before_count, 'cards_after': before_count + 1, 'sha256': hashlib.sha256(updated).hexdigest(), 'backup': str(backup)}))
