"""Builds pray/Resources/litanies.json from the public-domain texts in tools/litanies/pd.

Each file pd/<litany>_<language>.txt is an old approved text (a prayer book printed over a hundred
years ago, or the Latin text of the Church) with its source on top; lines with "+" are the short
invocations the Holy See added later. Languages without such a text are left out – the app then shows
English with a note. Run: python3 tools/litanies/build.py

Format: "# …" comments, "@source …", "@kyrie", "@calls <response>" (the invocations that follow take
that response), "@agnus" and "@versicle" ("call | response"), "@oremus …", "@collect".
"""
import json
import pathlib

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[1]


def parse(path):
    entry = {"source": "", "kyrie": [], "calls": [], "agnus": [], "versicle": [], "oremus": "", "collect": ""}
    section, response = None, None
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("@"):
            key, _, rest = line[1:].partition(" ")
            if key == "source":
                entry["source"] = rest
            elif key == "oremus":
                entry["oremus"] = rest
            else:
                section = key
                if key == "calls":
                    response = rest
            continue
        line = line.lstrip("+")
        if section == "kyrie":
            entry["kyrie"].append(line)
        elif section == "calls":
            entry["calls"].append([line, response])
        elif section in ("agnus", "versicle"):
            call, _, answer = (part.strip() for part in line.partition("|"))
            if section == "agnus":
                entry["agnus"].append([call, answer])
            else:
                entry["versicle"] = [call, answer]
        elif section == "collect":
            entry["collect"] = (entry["collect"] + " " + line).strip()
    return entry


def check(name, code, entry):
    assert entry["source"], (name, code)
    assert len(entry["calls"]) >= 25 and all(all(c) for c in entry["calls"]), (name, code)
    assert len(entry["agnus"]) == 3 and all(all(a) for a in entry["agnus"]), (name, code)
    assert len(entry["versicle"]) in (0, 2), (name, code)


def main():
    litanies = {}
    for path in sorted((HERE / "pd").glob("*.txt")):
        name, code = path.stem.rsplit("_", 1)
        entry = parse(path)
        check(name, code, entry)
        litanies.setdefault(name, {})[code] = entry
    for name, texts in litanies.items():
        assert "en" in texts, f"{name}: English is the fallback and must exist"
    out = ROOT / "pray" / "Resources" / "litanies.json"
    out.write_text(json.dumps(litanies, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    for name, texts in litanies.items():
        print(name, {code: len(entry["calls"]) for code, entry in sorted(texts.items())})


if __name__ == "__main__":
    main()
