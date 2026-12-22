"""Trusted per-job entry point for the private Windows CPython copy.
Never executes a caller-selected script. The ._pth file and -I -S -B isolate
stdlib discovery; third-party wheel execution still requires explicit approval.
"""
import sys
from pathlib import Path


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ('probe', 'compile', 'dependencies', 'execution'):
        return 2
    home = Path(__file__).resolve().parent
    mode = sys.argv[1]
    raw = sys.stdin.buffer.read(12000001)
    if len(raw) > 12000000 or b'\0' in raw:
        return 4
    request = raw.decode('utf-8', 'strict')
    if mode in ('dependencies', 'execution'):
        from dependency_setup import dispatch
    else:
        # The same trusted bundled sources used by the native C host.
        source = (home / ('probe.py' if mode == 'probe' else 'workflow.py')).read_bytes()
        if mode == 'compile':
            source += b'\n' + (home / 'workflow_extension.py').read_bytes()
        if len(source) > 100000:
            return 4
        namespace = {}
        exec(compile(source, '<avs-bundled-workflow>', 'exec'), namespace)
        dispatch = namespace['dispatch']
    result = dispatch(request)
    if not isinstance(result, str):
        return 5
    out = result.encode('utf-8')
    if len(out) >= 5242880:
        return 5
    sys.stdout.buffer.write(out + b'\n')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
