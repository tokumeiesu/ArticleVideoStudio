# SPDX-License-Identifier: GPL-3.0-only
"""Offline SRT timing diagnostics."""
import argparse
from dataclasses import dataclass
from pathlib import Path
import re
from typing import NamedTuple

STAMP = r'([0-9]{2}):([0-5][0-9]):([0-5][0-9]),([0-9]{3})'
RANGE = re.compile(STAMP + r'[ \t]+-->[ \t]+' + STAMP)

class Issue(NamedTuple):
    level: str
    cue: int
    message: str

@dataclass(frozen=True)
class Cue:
    number: int
    start: int
    end: int

def milliseconds(values):
    h, m, s, ms = map(int, values)
    return ((h * 60 + m) * 60 + s) * 1000 + ms

def check(text):
    text = text.removeprefix('\ufeff').replace('\r\n', '\n').replace('\r', '\n').strip('\n')
    if not text.strip():
        return [Issue('error', 0, 'no subtitle cues')]
    valid, issues = [], []
    for pos, block in enumerate(re.split(r'\n(?:[ \t]*\n)+', text), 1):
        rows = block.split('\n')
        index_ok = bool(re.fullmatch(r'[1-9][0-9]*', rows[0].strip()))
        if not index_ok:
            issues.append(Issue('error', pos, 'invalid cue number'))
        elif rows[0].strip() != str(pos):
            issues.append(Issue('error', pos, 'cue numbers must be consecutive starting at 1'))
        match = RANGE.fullmatch(rows[1].strip()) if len(rows) > 1 else None
        if not match:
            issues.append(Issue('error', pos, 'expected HH:MM:SS,mmm --> HH:MM:SS,mmm'))
        if not any(line.strip() for line in rows[2:]):
            issues.append(Issue('error', pos, 'missing subtitle text'))
        if match:
            start, end = (milliseconds(match.groups()[i:i+4]) for i in (0, 4))
            if start >= end:
                issues.append(Issue('error', pos, 'end must be later than start'))
            else:
                valid.append(Cue(pos, start, end))
    latest = None
    for cue in sorted(valid, key=lambda c: (c.start, c.number)):
        if latest is not None and cue.start < latest.end:
            issues.append(Issue('warning', cue.number, f'overlaps cue block {latest.number}'))
        if latest is None or cue.end > latest.end:
            latest = cue
    return issues

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('subtitle', type=Path)
    args = parser.parse_args()
    try:
        issues = check(args.subtitle.read_text(encoding='utf-8-sig'))
    except (OSError, UnicodeError):
        print('ERROR: file could not be read as UTF-8')
        return 2
    for level, cue, message in issues:
        print(f'{level.upper()} block {cue}: {message}')
    return int(any(i.level == 'error' for i in issues))

if __name__ == '__main__':
    raise SystemExit(main())
