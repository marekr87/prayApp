"""Builds the card collections (Bible people, Bible events, popes) from tools/cards/<category>/*.json
into pray/Resources/<category>.json. The order of the files and of the cards in them is the
chronological order of the album. A card may give "ref": [["gen", "12–25"], …], which becomes
the localized "tag" line (book and chapters) in the 12 languages."""
import json, glob, os, re, sys
from books import BOOKS
from pope_names import title, ordinal
from art import add_pictures
# Colours of the pope cards, from the first centuries to today
POPE_COLORS = ["#8C3E3E", "#7A4E3E", "#6E5A3E", "#5A5A6E", "#4E5E7A", "#3E5E8C", "#5A4E7A", "#B08A3E"]
root = os.path.dirname(os.path.abspath(__file__))
art = open(os.path.join(root, "..", "..", "pray", "SaintsView.swift")).read()
symbols = set(re.findall(r'"(\w+)"', art[art.index("static func symbol"):art.index("default:")]))
for category in sys.argv[1:] or ["bible_people", "bible_events", "popes"]:
    folder = os.path.join(root, category)
    if not os.path.isdir(folder):
        continue
    cards = []
    for path in sorted(glob.glob(os.path.join(folder, "*.json"))):
        cards += json.load(open(path))
    ids = [c["id"] for c in cards]
    dup = {i for i in ids if ids.count(i) > 1}
    assert not dup, ("duplicate ids", dup)
    if category == "popes":
        for n, c in enumerate(cards, 1):
            c["name"] = title(c.pop("base"), c.pop("roman", ""), c.pop("st", ""))
            c["tag"] = ordinal(n)
            c.setdefault("symbol", "key")
            c.setdefault("color", POPE_COLORS[min((n - 1) * len(POPE_COLORS) // 267, len(POPE_COLORS) - 1)])
    for c in cards:
        for key in ("name", "bio"):
            assert len(c[key]) == 12, (c["id"], key)
        assert c["symbol"] in symbols, (c["id"], c["symbol"])
        if "ref" in c:
            refs = c.pop("ref")
            c["tag"] = [", ".join(f"{BOOKS[b][i]} {ch}".strip() for b, ch in refs) for i in range(12)]
        if "tag" in c:
            assert len(c["tag"]) == 12, (c["id"], "tag")
    add_pictures(cards, category)
    out = os.path.join(root, "..", "..", "pray", "Resources", category + ".json")
    json.dump(cards, open(out, "w"), ensure_ascii=False, separators=(",", ":"))
    print(category, len(cards), "cards →", os.path.normpath(out))
