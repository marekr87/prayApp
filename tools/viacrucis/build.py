"""Builds pray/Resources/viacrucis.json from the public-domain texts in tools/viacrucis/pd
(one file per language; languages without one show English in the app).

Format: "# …" comments, "@source …", "@opening <title>", "@station <label> | <title>",
"@closing <title>" – each followed by its text; a blank line separates paragraphs.
Run: python3 tools/viacrucis/build.py
"""
import json
import pathlib

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[1]


def parse(path):
    entry = {"source": "", "opening": None, "stations": [], "closing": None}
    current = None
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            continue
        if line.startswith("@"):
            key, _, rest = line[1:].partition(" ")
            if key == "source":
                entry["source"] = rest
                continue
            current = {"title": rest.strip(), "lines": []}
            if key == "station":
                label, _, title = rest.partition("|")
                current = {"station": label.strip(), "title": title.strip(), "lines": []}
                entry["stations"].append(current)
            else:
                entry[key] = current
            continue
        if current is not None:
            current["lines"].append(line)
    for part in [entry["opening"], entry["closing"], *entry["stations"]]:
        if part:
            part["text"] = "\n".join(part.pop("lines")).strip()
    return entry


def main():
    out = {}
    for path in sorted((HERE / "pd").glob("*.txt")):
        entry = parse(path)
        assert entry["source"] and len(entry["stations"]) == 14, path.name
        assert all(s["title"] and len(s["text"]) > 200 for s in entry["stations"]), path.name
        out[path.stem] = entry
    assert "en" in out
    (ROOT / "pray" / "Resources" / "viacrucis.json").write_text(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print({code: [s["title"] for s in e["stations"]][:2] for code, e in out.items()})


if __name__ == "__main__":
    main()
