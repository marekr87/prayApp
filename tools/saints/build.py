"""Merges the saints written month by month (tools/saints/*.json) into pray/Resources/saints.json."""
import json, glob, os, sys
root = os.path.dirname(os.path.abspath(__file__))
saints = []
for path in sorted(glob.glob(os.path.join(root, "*.json"))):
    saints += json.load(open(path))
# The attributes SaintArt.symbol knows (pray/SaintsView.swift)
import re
art = open(os.path.join(root, "..", "..", "pray", "SaintsView.swift")).read()
symbols = set(re.findall(r'"(\w+)"', art[art.index("static func symbol"):art.index("default:")]))
ids = [s["id"] for s in saints]
assert len(ids) == len(set(ids)), "duplicate ids"
for s in saints:
    for key in ("name", "patron", "bio"):
        assert len(s[key]) == 12, (s["id"], key)
    assert s["symbol"] in symbols, (s["id"], s["symbol"])
    s.setdefault("achievement", None)
# The stained-glass picture of every card (scene and motifs), shared with tools/cards
sys.path.insert(0, os.path.join(root, "..", "cards"))
from art import add_pictures
add_pictures(saints, "saints")
out = os.path.join(root, "..", "..", "pray", "Resources", "saints.json")
json.dump(saints, open(out, "w"), ensure_ascii=False, separators=(",", ":"))
print(len(saints), "saints →", os.path.normpath(out))
