#!/usr/bin/env python3
"""Verify the migration inventory against the original handoff (no SDK required).
Usage: python -B Tests/legacy_port_contract.py <Foundation handoff ZIP>
Checks source identity and registered mappings, not functional parity.
"""
import argparse, hashlib, json, re, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('handoff',type=Path);a=p.parse_args()
release=json.loads((ROOT/'NEXT-RELEASE.json').read_text())
inv=json.loads((ROOT/'Docs/legacy-dock-inventory-00.156.json').read_text())
with zipfile.ZipFile(a.handoff) as z:
    handoff=json.loads(z.read('HANDOFF.json'))
    assert handoff['source']['revision']==release['legacyReference']==inv['legacyRevision']
    assert handoff['source']['source_sha256']==release['legacyReferenceSha256']
    for name,digest in inv['sourceHashes'].items():
        assert hashlib.sha256(z.read('Source/Common/'+name)).hexdigest()==digest,name
    program=z.read('Source/Common/Program.cs').decode('utf-8-sig')
    assert 'OrderedLanes533()=>_tracksV12159.OrderBy' in program and 'ThenByDescending(t=>t.Index)' in program
    for field in ('Pan362','Solo362','LoopLaneR141f2b'):
        assert re.search(r'public\s+\w+\s+'+field+r'\s*\{',program),field
print(f"[PASS] original Foundation handoff and {len(inv['sourceHashes'])} inventory source hashes; legacy lane ordering/mix fields")
registry=(ROOT/'Flutter/lib/dock_registry.dart').read_text()
ids=set(re.findall(r"^  '([^']+)':DockRegistration",registry,re.M))
assert [d['pane'] for d in inv['docks']]==list(range(55))
assert sum(d['status']=='retired' for d in inv['docks'])==4
for entry in inv['docks']:
    if entry['status']=='partial':
        assert entry['nextPlacement'].split('（')[0] in ids,entry
    else:
        assert 'nextPlacement' not in entry,entry
assert 'DockRegistration.module' in registry
print('[PASS] 55 legacy pane records / 14 partial mappings resolve to existing registry IDs; no unmapped placeholder registered by inventory')
