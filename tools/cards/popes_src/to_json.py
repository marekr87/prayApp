"""Turns a compact pope source (popes_src/pNNN.py with a list P of tuples) into popes/NNN.json."""
import json, sys, runpy, os
for path in sys.argv[1:]:
    P = runpy.run_path(path)["P"]
    out = [{"id": i, "base": b, "roman": r, "st": s, "years": y, "bio": bio} for i, b, r, s, y, bio in P]
    name = os.path.basename(path)[1:].replace(".py", ".json")
    json.dump(out, open(os.path.join(os.path.dirname(path), "..", "popes", name), "w"), ensure_ascii=False, indent=0)
    print(name, len(out))
