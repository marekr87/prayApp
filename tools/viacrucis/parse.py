"""The Way of the Cross from the Holy See: the Via Crucis at the Colosseum, Good Friday 2025,
with texts by Pope Francis (vatican.va). For each station the app keeps its title, the readings with
their references, the meditation and the prayer, and at the end the closing prayer, as published in
each language – nothing of our own.
Languages without a Holy See text use English with a note.
Run: python3 tools/viacrucis/parse.py (writes pray/Resources/viacrucis.json)
The source pages (the pages of the Via Crucis on vatican.va, as text in src/) are not kept in the repository –
download them from the addresses below before running.
"""
import json
import pathlib
import re

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[1]
URL = "https://www.vatican.va/content/francesco/{}/speeches/2025/april/documents/20250418-via-crucis.html"

# How each language heads a station, and how its prayer after the meditation begins
HEADER = {
    "en": r"^(First|Second|Third|Fourth|Fifth|Sixth|Seventh|Eighth|Ninth|Tenth|Eleventh|Twelfth|Thirteenth|Fourteenth) Station$",
    "it": r"^[IVX]+ stazione$",
    "pl": r"^Stacja [IVX]+$",
    "de": r"^[IVX]+\. Station$",
    "fr": r"^\d+(ère|ème) Station$",
    "es": r"^[IVX]+ estación$",
    "pt": r"^(Primeira|Segunda|Terceira|Quarta|Quinta|Sexta|Sétima|Oitava|Nona|Décima|Décima primeira|Décima segunda|Décima terceira|Décima quarta) Estação$",
}


def lines(code):
    text = (HERE / "src" / f"vc25_{code}.txt").read_text(encoding="utf-8").splitlines()
    return [re.sub(r"\s+", " ", l.replace("\xa0", " ")).strip() for l in text if l.strip()]


# The heading of the closing prayers after the fourteenth station
CLOSING = {"en": "Concluding Reflections and Prayer", "it": "Invocazione conclusiva", "pl": "Wezwanie końcowe",
           "de": "Abschließendes Gebet", "fr": "Invocation conclusive", "es": "Invocación final", "pt": "Invocação final"}


def is_prayer_start(block, k):
    """The prayer after the meditation: its invitation, then intentions with a response that repeats"""
    return k + 4 < len(block) and block[k + 2] == block[k + 4] and len(block[k]) < 160


def paragraphs(block):
    """Readings and meditation as paragraphs; the prayer that follows line by line"""
    start = next((k for k in range(2, len(block)) if is_prayer_start(block, k)), len(block))
    prose = "\n\n".join(block[:start])
    prayer = "\n".join(block[start:])
    return prose + ("\n\n" + prayer if prayer else "")


def parse(code):
    text = lines(code)
    heads = [i for i, l in enumerate(text) if re.match(HEADER[code], l, re.I)]
    assert len(heads) == 14, (code, len(heads))
    closing = text.index(CLOSING[code])
    end_of_text = next(i for i, l in enumerate(text) if l.startswith("Copyright"))
    stations = []
    for n, i in enumerate(heads):
        end = heads[n + 1] if n + 1 < 14 else closing
        block = text[i:end]
        stations.append({"station": block[0], "title": block[1], "text": paragraphs(block[2:])})
    # The closing: the last reflection and the prayer of Saint Francis that follows it
    tail = text[closing + 1:end_of_text]
    last = max(k for k, l in enumerate(tail) if len(l) > 160)
    closing_text = tail[last] + "\n\n" + "\n".join(tail[last + 1:])
    return stations, {"title": CLOSING[code], "text": closing_text}


def main():
    out = {}
    for code in HEADER:
        stations, closing = parse(code)
        out[code] = {"source": f"Holy See – Via Crucis at the Colosseum, Good Friday 18 April 2025, texts by Pope Francis ({URL.format(code)})",
                     "stations": stations, "closing": closing}
    (ROOT / "pray" / "Resources" / "viacrucis.json").write_text(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    for code, entry in out.items():
        print(code, [s["title"] for s in entry["stations"]][:3])


if __name__ == "__main__":
    main()
