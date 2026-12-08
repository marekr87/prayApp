"""The Litany of Saint Joseph with the seven invocations of 2021, as published by the Church sources,
in the structure of litanies.json. Like loreto_parse.py it only re-arranges the published lines.
"""
import re

from loreto_parse import clean, lines

SOURCES = {
    "la": "Holy See Press Office – Litaniæ in honorem S. Ioseph, 1 May 2021 (press.vatican.va)",
    "en": "United States Conference of Catholic Bishops – Litany of Saint Joseph (usccb.org)",
    "pl": "Konferencja Episkopatu Polski – Litania do św. Józefa z nowymi wezwaniami, zatwierdzona 12 czerwca 2021 (Biuro Prasowe KEP / KAI, niedziela.pl)",
    "hr": "Hrvatska biskupska konferencija – službeni prijevod Litanija sv. Josipa sa sedam novih zaziva, 3. prosinca 2021. (IKA)",
}


def split_response(line, responses):
    for r in responses:
        for sep in [", ", " "]:
            if line.endswith(sep + r):
                return line[: -len(r) - len(sep)] + ("," if sep == ", " else ""), r
    return line, None


def latin():
    text = lines("joseph_la.txt")
    start = next(i for i, l in enumerate(text) if l.startswith("LITANI")) + 1
    agnus = next(i for i, l in enumerate(text) if l.startswith("Agnus Dei"))
    kyrie = text[start:start + 5]
    calls = [list(split_response(l, ["miserére nobis.", "ora pro nobis."])) for l in text[start + 5:agnus]]
    agnus_lines = [list(split_response(l, ["parce nobis, Dómine.", "exáudi nos, Dómine.", "miserére nobis."]))
                   for l in text[agnus:agnus + 3]]
    versicle = [re.sub(r"^[℣℞]\.\s*", "", text[agnus + 3]), re.sub(r"^[℣℞]\.\s*", "", text[agnus + 4])]
    collect = text[agnus + 6].replace(" ℞. Amen.", " Amen.")
    return {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines, "versicle": versicle,
            "oremus": text[agnus + 5], "collect": collect}


def english():
    text = lines("joseph_en.txt")
    start = text.index("Lord, have mercy.")
    # The people repeat each Kyrie line: every second line
    kyrie = text[start:start + 10:2]
    body_start = start + 10
    agnus = next(i for i, l in enumerate(text) if l.startswith("Lamb of God"))
    body = text[body_start:agnus]
    calls = [[body[k], body[k + 1]] for k in range(0, len(body), 2)]
    agnus_lines = [[text[agnus + 2 * k], text[agnus + 2 * k + 1]] for k in range(3)]
    versicle = text[agnus + 6:agnus + 8]
    pray = agnus + 8
    end = text.index("R. Amen.", pray)
    collect = " ".join(text[pray + 1:end]) + " Amen."
    return {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines, "versicle": versicle,
            "oremus": text[pray], "collect": collect}


def polish():
    text = [l for l in lines("joseph_pl.txt") if l != "Reklama"]
    start = text.index("Kyrie eleison.")
    agnus = next(i for i, l in enumerate(text) if l.startswith("Baranku Boży"))
    kyrie = text[start:start + 3] + [p.strip() for p in text[start + 3].split(" – ")]
    calls, current = [], None
    for l in text[start + 4:agnus]:
        if " – " in l:
            call, current = [p.strip() for p in l.split(" – ")]
            calls.append([call, current])
        else:
            calls.append([l, "módl się za nami."])
    agnus_lines = [[p.strip() for p in l.split(" – ")] for l in text[agnus:agnus + 3]]
    versicle = [text[agnus + 3].removeprefix("P. "), text[agnus + 4].removeprefix("W. ")]
    collect = text[agnus + 5].removeprefix("Módlmy się. ")
    collect = collect.replace(" + ", " ").replace(" * ", " ").replace(" W. Amen.", " Amen.")
    return {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines, "versicle": versicle,
            "oremus": "Módlmy się.", "collect": collect}


def croatian():
    text = lines("joseph_hr.txt")
    start = text.index("Litanije sv. Josipa sa sedam novih zaziva") + 1
    agnus = next(i for i, l in enumerate(text) if l.startswith("Jaganjče Božji") and i > start)
    kyrie = text[start:start + 5]
    calls, current = [], None
    for l in text[start + 5:agnus]:
        call, resp = split_response(l, ["smiluj nam se!", "moli za nas!"])
        current = resp or current
        calls.append([call, current])
    agnus_lines = [[text[agnus + 2 * k], text[agnus + 2 * k + 1]] for k in range(3)]
    return {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines, "versicle": text[agnus + 6:agnus + 8],
            "oremus": "Pomolimo se.", "collect": re.sub(r"^Pomolimo se:\s*", "", text[agnus + 8])}


def build():
    out = {"la": latin(), "en": english(), "pl": polish(), "hr": croatian()}

    def tidy(value):
        return clean(value) if isinstance(value, str) else [tidy(v) for v in value]

    for code, entry in out.items():
        for key in list(entry):
            entry[key] = tidy(entry[key])
        entry["source"] = SOURCES[code]
        assert all(r for _, r in entry["calls"]), code
        # The seven invocations of 2021 make 31 invocations of Saint Joseph, after the Trinity and Mary
        assert len(entry["calls"]) >= 36, (code, len(entry["calls"]))
    return out


if __name__ == "__main__":
    import json
    print(json.dumps(build(), ensure_ascii=False, indent=1))
