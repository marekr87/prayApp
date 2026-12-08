"""An examination of conscience from the Compendium of the Catechism of the Catholic Church (Holy See,
vatican.va): for each of the Ten Commandments the Compendium's questions on what it requires and
forbids, then the precepts of the Church and the Act of Contrition of its appendix – as published in
each language, nothing of our own. Languages without the Compendium on vatican.va use English.
Run: python3 tools/examination/parse.py (writes pray/Resources/examination.json)
The source pages (the pages of the Compendium on vatican.va, as text in src/) are not kept in the repository –
download them from the addresses below before running.
"""
import json
import pathlib
import re

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[1]
URL = "https://www.vatican.va/archive/compendium_ccc/documents/archive_2005_compendium-ccc_{}.html"
# The app language code and the code of the vatican.va page
LANGUAGES = {"en": "en", "it": "it", "fr": "fr", "de": "ge", "es": "sp", "pt": "po"}

# The questions of the Compendium for each commandment, then the precepts of the Church
COMMANDMENTS = [[445], [447, 448], [453], [459, 460], [470], [492], [508], [523], [528], [531]]
PRECEPTS = [432]

# How the Act of Contrition is headed in the appendix (the first one in the language of the page)
CONTRITION = {"en": "Act of Contrition", "it": "Atto di dolore", "fr": "ACTE DE CONTRITION",
              "de": "Akt der Reue", "es": "Acto de Contrición", "pt": "Acto de Contrição"}


def lines(page):
    text = (HERE / "src" / f"compendium_{page}.txt").read_text(encoding="utf-8").splitlines()
    return [re.sub(r"\s+", " ", l.replace("\xa0", " ")).strip() for l in text if l.strip()]


def question(text, number):
    """The question and its answer, without the references to the Catechism"""
    start = next(i for i, l in enumerate(text) if re.match(rf"^{number}\.\s?\S", l))
    q = re.sub(r"^\d+\.\s?", "", text[start])
    answer = []
    for line in text[start + 1:]:
        if re.match(r"^\d{3}\.\s?\S", line) and not re.fullmatch(r"[\d\s,\-–.;]+", line):
            break
        if re.fullmatch(r"[\d\s,\-–.;]+", line):  # "2110-2128" – the numbers of the Catechism
            continue
        answer.append(line)
    return {"question": q, "answer": "\n".join(answer)}


def contrition(text, code):
    head = CONTRITION[code]
    start = next(i for i, l in enumerate(text) if l.startswith(head) and i > len(text) // 2)
    first = text[start][len(head):].strip()
    prayer = [first] if first else []
    if re.search(r"\b[AÁ]m[eé]n\.?$", first):
        return first
    for line in text[start + 1:]:
        # The next prayer of the appendix (its Latin title) ends this one
        if re.match(r"^(Signum Crucis|Actus |ACTUS )", line) or re.fullmatch(r"[A-ZÀ-Ý ]{6,}", line):
            break
        if line.startswith("("):  # "(tradición española)" – a second version follows
            if prayer:
                break
            continue
        prayer.append(line)
        if re.search(r"\b[AÁ]m[eé]n\.?$", line):
            break
    # Lines broken in the middle of a sentence are joined again
    return " ".join(prayer)


def main():
    out = {}
    for code, page in LANGUAGES.items():
        text = lines(page)
        out[code] = {
            "source": f"Holy See – Compendium of the Catechism of the Catholic Church ({URL.format(page)})",
            "commandments": [[question(text, n) for n in numbers] for numbers in COMMANDMENTS],
            "precepts": [question(text, n) for n in PRECEPTS],
            "contrition": contrition(text, code),
        }
    (ROOT / "pray" / "Resources" / "examination.json").write_text(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    for code, entry in out.items():
        print(code, entry["commandments"][0][0]["question"][:60], "|", entry["contrition"][:70])


if __name__ == "__main__":
    main()
