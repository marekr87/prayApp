"""Builds pray/Resources/litanies.json from the litanies taken from Church sources.

Each litany has its own parser (e.g. loreto_parse.py) that only re-arranges the lines published by
the source of each language – no words of our own. Languages without an official text are left out
(the app then shows the English text with a note). Run: python3 tools/litanies/build.py
"""
import json
import pathlib

import joseph_parse
import loreto_parse

ROOT = pathlib.Path(__file__).resolve().parents[2]
KEYS = ["source", "kyrie", "calls", "agnus", "versicle", "oremus", "collect"]


def check(name, litany):
    assert "en" in litany, f"{name}: English is the fallback and must exist"
    for code, entry in litany.items():
        assert sorted(entry) == sorted(KEYS), (name, code, sorted(entry))
        assert entry["source"], (name, code)
        assert entry["calls"] and all(len(c) == 2 and all(c) for c in entry["calls"]), (name, code)
        assert all(len(a) == 2 for a in entry["agnus"]), (name, code)
        assert len(entry["versicle"]) in (0, 2), (name, code)


def main():
    litanies = {"loreto": loreto_parse.build(), "joseph": joseph_parse.build()}
    for name, litany in litanies.items():
        check(name, litany)
    out = ROOT / "pray" / "Resources" / "litanies.json"
    out.write_text(json.dumps(litanies, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    for name, litany in litanies.items():
        print(name, sorted(litany))


if __name__ == "__main__":
    main()
