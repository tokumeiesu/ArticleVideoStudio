import ast, hashlib, json, sys
from pathlib import Path
import native_plugin
out=Path(sys.argv[1])
probe=out/'sdk-probe.json'
sha=hashlib.sha256(probe.read_bytes()).hexdigest()
assert native_plugin.same_run_probe(out,sha)['status']=='PASS'
try:
    native_plugin.same_run_probe(out,'0'*64)
except ValueError:
    pass
else:
    raise AssertionError('Wrong receipt hash was accepted')
assert not any(x in sys.modules for x in ('ios_linux_bridge','pdb_guard'))
print('PASS same-build SDK and link stub state checked using actual receipt; wrong digest rejected')
