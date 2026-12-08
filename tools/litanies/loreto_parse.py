"""Turns the Litany of Loreto, as published by the Church sources, into the structure of litanies.json.

The sources print a response once, after the first invocation of a group (later invocations of the
group take the same response); some print it on the same line after a tab. This script only
re-arranges the published lines – it never writes words of its own (see SOURCES for the origin of
each language). Run: python3 tools/litanies/loreto_parse.py > tools/litanies/loreto.json
"""
import json
import pathlib
import re

SRC = pathlib.Path(__file__).parent / "src"

SOURCES = {
    "la": "Holy See – Office for the Liturgical Celebrations of the Supreme Pontiff, Rosary booklet (Santa Maria Maggiore, 4 May 2013), with the invocations added by the Congregation for Divine Worship, 20 June 2020 (press.vatican.va)",
    "it": "Holy See – Il Santo Rosario, Litanie Lauretane (vatican.va/special/rosary)",
    "en": "Holy See – The Holy Rosary, The Litany of Loreto (vatican.va/special/rosary)",
    "es": "Holy See – El Santo Rosario, Letanías de la Virgen (vatican.va/special/rosary)",
    "fr": "Holy See – Le Saint Rosaire, Litanies de Lorette (vatican.va/special/rosary)",
    "de": "Holy See – Der heilige Rosenkranz, Lauretanische Litanei (vatican.va/special/rosary)",
    "pt": "Holy See – O Santo Rosário, Ladainha de Nossa Senhora (vatican.va/special/rosary)",
    "pl": "Fundacja Opoka (Konferencja Episkopatu Polski) – Litania loretańska; nowe wezwania zatwierdzone przez KEP 28 sierpnia 2020 (episkopat.pl)",
    "sv": "Vatican News (svenska) – Den Lauretanska litanian, 20 juni 2020",
    "hr": "Hrvatska biskupska konferencija – službeni prijevod Lauretanskih litanija s novim zazivima, 3. prosinca 2021. (IKA)",
}

# The responses printed in each source: a line equal to one of these belongs to the line before it
RESPONSES = {
    "it": ["abbi pietà di noi.", "prega per noi."],
    "en": ["have mercy on us.", "pray for us."],
    "es": ["ten piedad de nosotros.", "ruega por nosotros."],
    "fr": ["aie pitié de nous.", "prie pour nous."],
    "de": ["erbarme dich unser.", "bitte für uns."],
}


def clean(line):
    """Non-breaking and double spaces of the web pages become single spaces"""
    return re.sub(r"\s+", " ", line.replace("\xa0", " ")).strip()


def lines(name):
    text = [l.strip() for l in (SRC / name).read_text(encoding="utf-8").splitlines() if l.strip()]
    # A line broken in the middle of an invocation ("Mother" / "most admirable,") is joined again
    joined = []
    for l in text:
        if joined and re.search(r"[A-Za-z]$", joined[-1]) and re.match(r"[a-z]", l) and not joined[-1].endswith(("Dig", "oss")):
            joined[-1] += " " + l
        else:
            joined.append(l)
    return joined


def vatican(code, raw):
    """it, en, es, fr, de: the vatican.va pages – a response line follows the first line of its group"""
    text = lines(raw)
    responses = RESPONSES[code]
    # The litany starts after the heading, the Kyrie are the lines up to the first group
    start = next(i for i, l in enumerate(text) if l.isupper() and ("LITAN" in l or "LETAN" in l)) + 1
    agnus = next(i for i, l in enumerate(text) if re.match(r"(Agnello|Lamb|Cordero|Agneau|Lamm) ", l))
    first_response = next(i for i in range(start, agnus) if text[i] in responses)
    kyrie = text[start:first_response - 1]
    body = text[first_response - 1:agnus]
    calls, current = [], None
    i = 0
    while i < len(body):
        line = body[i]
        if i + 1 < len(body) and body[i + 1] in responses:
            current = body[i + 1]
            calls.append([line, current])
            i += 2
            continue
        calls.append([line, current])
        i += 1
    rest = text[agnus:]
    agnus_lines = [[rest[0], rest[1]], [rest[2], rest[3]], [rest[4], rest[5]]]
    tail = rest[6:]
    return kyrie, calls, agnus_lines, tail


def build():
    out = {}

    # Italian: the page prints "Signore, pietà" twice at the start; the Kyrie of the other pages
    # is the threefold one
    for code, raw in [("it", "raw_it.txt"), ("en", "raw_en.txt"), ("es", "raw_sp.txt"),
                      ("fr", "raw_fr.txt"), ("de", "raw_ge.txt")]:
        kyrie, calls, agnus, tail = vatican(code, raw)
        if code == "it":
            kyrie = ["Signore, pietà.", "Cristo, pietà.", "Signore, pietà.", "Cristo, ascoltaci.", "Cristo, esaudiscici."]
        entry = {"kyrie": kyrie, "calls": calls, "agnus": agnus}
        if code == "it":
            entry.update(versicle=[tail[0], " ".join(tail[1:3])], oremus="Preghiamo.", collect=" ".join(tail[4:]))
        elif code == "en":
            entry.update(versicle=tail[0:2], oremus=tail[2], collect=" ".join(tail[3:]))
        elif code == "es":
            entry.update(versicle=tail[0:2], oremus="Oración.", collect=" ".join(tail[3:]))
        elif code == "fr":
            entry.update(versicle=tail[0:2], oremus="Prions.", collect=" ".join(tail[3:]))
        elif code == "de":
            entry.update(versicle=tail[0:2], oremus="", collect=" ".join(tail[2:]))
        out[code] = entry

    # Portuguese: each Kyrie line carries its response; "rogai por nós" after "Santa Maria"
    text = lines("raw_po.txt")
    start = text.index("LADAINHA DE NOSSA SENHORA") + 1
    agnus = next(i for i, l in enumerate(text) if l.startswith("Cordeiro de Deus"))
    kyrie = text[start:start + 5]
    calls = []
    for l in text[start + 5:start + 9]:
        name, _, resp = l.rpartition(", ")
        calls.append([name + ",", resp])
    first = text[start + 9]
    calls.append([first.split(", ")[0] + ",", "rogai por nós."])
    for l in text[start + 10:agnus]:
        calls.append([l, "rogai por nós."])
    agnus_lines = []
    for l in text[agnus:agnus + 3]:
        call, resp = [p.strip() for p in re.split(r"(?<=mundo,)\s+", l, maxsplit=1)]
        agnus_lines.append([call, resp])
    out["pt"] = {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines,
                 "versicle": text[agnus + 3:agnus + 5], "oremus": "", "collect": ""}

    # Polish: invocation and response on one line, separated by a tab
    text = lines("raw_pl.txt")
    start = next(i for i, l in enumerate(text) if l.startswith("Chryste, usłysz nas"))
    agnus = next(i for i, l in enumerate(text) if l.startswith("Baranku Boży"))
    kyrie = ["Kyrie, elejson.", "Chryste, elejson.", "Kyrie, elejson."]
    calls = []
    for l in text[start:agnus]:
        call, resp = [p.strip() for p in l.split("\t")]
        calls.append([call.replace("*", "").replace("Matko Miłosierdzia", "Matko miłosierdzia"), resp])
    # "Chryste, usłysz nas. – Chryste, wysłuchaj nas." belongs to the Kyrie, as in the other languages
    kyrie += [calls[0][0], calls[0][1]]
    calls = calls[1:]
    agnus_lines = [[p.strip() for p in l.split("\t")] for l in text[agnus:agnus + 3]]
    versicle = [text[agnus + 3][3:], text[agnus + 4][3:]]
    oremus, collect = text[agnus + 5].split(" ", 2)[0:2], text[agnus + 5]
    out["pl"] = {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines, "versicle": versicle,
                 "oremus": "Módlmy się.",
                 "collect": collect.removeprefix("Módlmy się. ").replace("  ", " ").replace(" * ", " ")}

    # Swedish: the Kyrie lines repeat the call; then groups
    text = lines("raw_sv.txt")
    start = text.index("Den Lauretanska litanian") + 1
    agnus = next(i for i, l in enumerate(text) if l.startswith("Guds Lamm"))
    kyrie = [l.split(", ")[0] + ", " + l.split(", ")[1] if l.count(", ") >= 2 else l for l in text[start:start + 5]]
    kyrie = [", ".join(l.split(", ")[:2]) for l in text[start:start + 5]]
    calls = []
    current = None
    for l in text[start + 5:agnus]:
        for resp in ["förbarma Dig över oss", "be för oss"]:
            if l.endswith(" " + resp):
                current = resp
                l = l[: -len(resp) - 1]
        calls.append([l, current])
    agnus_lines = [[text[agnus + 2 * k], text[agnus + 2 * k + 1]] for k in range(3)]
    v = text[agnus + 6].removeprefix("F: ")
    r = text[agnus + 7].removeprefix("Alla: ")
    collect = " ".join(text[agnus + 8:agnus + 12]).removeprefix("F. ")
    out["sv"] = {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines, "versicle": [v, r],
                 "oremus": "", "collect": collect}

    # Croatian: like the Vatican pages, responses with "!" on the line of the first invocation
    text = lines("raw_hr.txt")
    start = text.index("Lauretanske litanije s tri nova zaziva") + 1
    agnus = next(i for i, l in enumerate(text) if l.startswith("Jaganjče Božji") and i > start)
    kyrie = text[start:start + 5]
    calls, current = [], None
    for l in text[start + 5:agnus]:
        for resp in ["smiluj nam se!", "moli za nas!"]:
            if l.endswith(" " + resp):
                current = resp
                l = l[: -len(resp) - 1]
        calls.append([l, current])
    agnus_lines = [[text[agnus + 2 * k], text[agnus + 2 * k + 1]] for k in range(3)]
    oremus_line = text[agnus + 8]
    out["hr"] = {"kyrie": kyrie, "calls": calls, "agnus": agnus_lines,
                 "versicle": text[agnus + 6:agnus + 8], "oremus": "Pomolimo se.",
                 "collect": re.sub(r"^Pomolimo se:\s*", "", oremus_line)}

    # Latin: the sung form of the papal booklet (Kyrie, invocations, Agnus Dei); the three
    # invocations of 2020 at the places given by the Congregation
    text = lines("raw_la.txt")
    calls = [[l.rstrip(","), "ora pro nobis."] for l in text if not l.startswith("#")]
    def insert_after(anchor, new):
        i = next(k for k, c in enumerate(calls) if c[0] == anchor)
        calls.insert(i + 1, [new, "ora pro nobis."])
    insert_after("Mater Ecclesiæ", "Mater misericordiæ")
    insert_after("Mater divinæ gratiæ", "Mater spei")
    insert_after("Refugium peccatorum", "Solacium migrantium")
    calls = [[c + ",", r] for c, r in calls]
    out["la"] = {"kyrie": ["Kyrie, eleison.", "Christe, eleison.", "Kyrie, eleison."], "calls": calls,
                 "agnus": [["Agnus Dei, qui tollis peccata mundi,", "parce nobis, Domine."],
                           ["Agnus Dei, qui tollis peccata mundi,", "exaudi nos, Domine."],
                           ["Agnus Dei, qui tollis peccata mundi,", "miserere nobis."]],
                 "versicle": [], "oremus": "", "collect": ""}

    def tidy(value):
        if isinstance(value, str):
            return clean(value)
        return [tidy(v) for v in value]

    for code, entry in out.items():
        for key in ["kyrie", "calls", "agnus", "versicle", "oremus", "collect"]:
            entry[key] = tidy(entry[key])
        entry["source"] = SOURCES[code]
        # Every invocation has its response
        assert all(r for _, r in entry["calls"]), code
    return out


if __name__ == "__main__":
    print(json.dumps(build(), ensure_ascii=False, indent=1))
