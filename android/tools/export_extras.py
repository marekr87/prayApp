#!/usr/bin/env python3
"""Exports the Extras table from the iOS L10n.swift to extras.json for the Android app.

Run after changing texts in L10n.swift:
    python3 android/tools/export_extras.py
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "pray" / "L10n.swift"
TARGET = ROOT / "android" / "app" / "src" / "main" / "assets" / "extras.json"

# A Swift string literal with escapes, e.g. "Ave \"Maria\""
STRING = r'"((?:[^"\\]|\\.)*)"'
ENTRY = re.compile(r't\[' + STRING + r'\]\s*=\s*\[(.*?)\n?\s*\]\s*$', re.S | re.M)
PAIR = re.compile(STRING + r'\s*:\s*' + STRING)


def unescape(text: str) -> str:
    replacements = {'\\"': '"', "\\\\": "\\", "\\n": "\n", "\\t": "\t", "\\'": "'"}
    return re.sub(r'\\.', lambda m: replacements.get(m.group(0), m.group(0)), text)


def main() -> None:
    source = SOURCE.read_text(encoding="utf-8")
    start = source.index("enum Extras")
    body = source[start:]
    table: dict[str, dict[str, str]] = {}
    for match in ENTRY.finditer(body):
        key = unescape(match.group(1))
        table[key] = {unescape(c): unescape(v) for c, v in PAIR.findall(match.group(2))}
    if len(table) < 50:
        sys.exit(f"Only {len(table)} entries found – has the format of L10n.swift changed?")
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_text(json.dumps(table, ensure_ascii=False, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print(f"{len(table)} texts → {TARGET.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
