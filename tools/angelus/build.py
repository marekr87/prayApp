"""Builds pray/Resources/angelus.json – the Angelus and the Regina Caeli from public-domain sources only.
Languages without such a text show English in the app (with a note).
Only the spelling of the old Polish text is modernised; versicles printed on one line are split into
versicle and response. Run: python3 tools/angelus/build.py

Sources:
- la, en: The Raccolta (1880), "The Angelus Domini, etc., or the Regina cœli, etc."
  https://en.wikisource.org/wiki/The_Raccolta_(1880)
- pl: "Aniół Stróż chrześcianina katolika", Grudziądz, before 1900 (the Angelus in the evening prayers,
  the Regina Caeli in the Easter prayers), https://pl.wikisource.org/wiki/Aniół_Stróż
  and the closing versicle and prayer from the Litany of 1903,
  https://pl.wikisource.org/wiki/Litania_do_Najświętszej_Marii_Panny
- fr: Comtesse de Ségur, "Livre de messe des petits enfants", Paris 1858 (Angelus only)
  https://fr.wikisource.org/wiki/L’Angélus_(comtesse_de_Ségur)
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]

TEXTS = {
    "la": {
        "source": "The Raccolta (1880) – public domain",
        "angelus": {
            "versicles": [["Angelus Domini nuntiavit Mariæ.", "Et concepit de Spiritu Sancto."],
                          ["Ecce ancilla Domini.", "Fiat mihi secundum verbum tuum."],
                          ["Et Verbum caro factum est.", "Et habitavit in nobis."],
                          ["Ora pro nobis, Sancta Dei Genitrix.", "Ut digni efficiamur promissionibus Christi."]],
            "oremus": "Oremus.",
            "collect": "Gratiam tuam, quæsumus, Domine, mentibus nostris infunde: ut qui, angelo nuntiante, Christi Filii tui Incarnationem cognovimus, per Passionem ejus et Crucem ad resurrectionis gloriam perducamur. Per eundem Christum Dominum nostrum. Amen.",
        },
        "regina": {
            "antiphon": "Regina cœli, lætare. Alleluia.\nQuia quem meruisti portare. Alleluia.\nResurrexit sicut dixit. Alleluia.\nOra pro nobis Deum. Alleluia.",
            "versicle": "Gaude et lætare, Virgo Maria. Alleluia.",
            "response": "Quia surrexit Dominus vere. Alleluia.",
            "oremus": "Oremus.",
            "collect": "Deus, qui per resurrectionem Filii tui Domini nostri Jesu Christi mundum lætificare dignatus es; præsta, quæsumus, ut per ejus Genitricem Virginem Mariam perpetuæ capiamus gaudia vitæ. Per eundem Christum Dominum nostrum. Amen.",
        },
    },
    "en": {
        "source": "The Raccolta (1880) – public domain",
        "angelus": {
            "versicles": [["The angel of the Lord declared unto Mary.", "And she conceived of the Holy Ghost."],
                          ["Behold the handmaid of the Lord.", "Be it done unto me according to Thy word."],
                          ["And the Word was made Flesh.", "And dwelt among us."],
                          ["Pray for us, O Holy Mother of God.", "That we may be made worthy of the promises of Christ."]],
            "oremus": "Let us pray.",
            "collect": "Pour forth, we beseech Thee, O Lord, Thy grace into our hearts; that we, to whom the Incarnation of Christ Thy Son was made known by the message of an angel, may by His Passion and Cross be brought to the glory of His resurrection. Through the same Christ our Lord. Amen.",
        },
        "regina": {
            "antiphon": "Queen of Heaven, rejoice. Alleluia.\nFor He whom thou wast made worthy to bear. Alleluia.\nHath arisen, as He said. Alleluia.\nPray for us to our God. Alleluia.",
            "versicle": "Rejoice and be glad, O Virgin Mary. Alleluia.",
            "response": "For the Lord hath risen indeed. Alleluia.",
            "oremus": "Let us pray.",
            "collect": "O God, who through the resurrection of Thy Son our Lord Jesus Christ hast vouchsafed to give joy to the whole world; grant us, we beseech Thee, that, through the intercession of the Virgin Mary His Mother, we may obtain the joys of eternal life. Through the same Christ our Lord. Amen.",
        },
    },
    "pl": {
        "source": "„Aniół Stróż chrześcianina katolika” (Grudziądz, przed 1900) i Litania z 1903 r. – domena publiczna",
        "angelus": {
            "versicles": [["Anioł Pański zwiastował Pannie Maryi", "i poczęła z Ducha świętego."],
                          ["Oto ja służebnica Pańska,", "niech mi się stanie według słowa twego."],
                          ["A słowo stało się ciałem", "i mieszkało między nami."],
                          ["Módl się za nami, święta Boża Rodzicielko.", "Abyśmy się stali godnymi obietnic Pana Chrystusowych."]],
            "oremus": "Módlmy się.",
            "collect": "Łaskę Twoją prosimy, Panie! racz wlać w serca nasze, abyśmy którzy za zwiastowaniem anielskim wcielenie Chrystusa Syna Twego poznali, przez mękę Jego i krzyż do chwały zmartwychwstania byli doprowadzeni, przez tegoż Chrystusa Pana naszego. Amen.",
        },
        "regina": {
            "antiphon": "Królowo niebieska, wesel się, Alleluja.\nAlbowiem którego zasłużyłaś nosić, Alleluja.\nJuż zmartwychwstał, jak powiedział, Alleluja.\nMódl się za nami do Boga, Alleluja.",
            "versicle": "",
            "response": "",
            "oremus": "Módlmy się.",
            "collect": "Boże, któryś przez zmartwychpowstanie Syna Twego, Pana naszego Jezusa Chrystusa, czeladkę Twoję uweselić raczył, dozwól, prosimy, iżbyśmy przez przyczynę Jego Rodzicielki, Panny Maryi, wiecznego żywota radość osiągnęli. Przez Chrystusa Pana naszego. Amen.",
        },
    },
}

# French: the Angelus only (Comtesse de Ségur, 1858); the Regina Caeli is taken from English
FRENCH_ANGELUS = {
    "versicles": [["L’Ange du Seigneur a annoncé à Marie,", "et elle a conçu par l’opération du Saint-Esprit."],
                  ["Voici la servante du Seigneur ;", "qu’il me soit fait selon votre parole."],
                  ["Et le Verbe s’est fait chair,", "et il a habité parmi nous."]],
    "oremus": "Prions.",
    "collect": "Seigneur, nous vous supplions de répandre votre sainte grâce dans nos âmes ; afin qu’après avoir connu, par la voix de l’Ange, l’Incarnation de votre Fils Jésus-Christ, nous puissions arriver un jour à la gloire de la Résurrection qu’il a voulu nous procurer par sa Passion et par sa croix. Par le même Jésus-Christ, Notre-Seigneur. Ainsi soit-il.",
}


def main():
    out = dict(TEXTS)
    out["fr"] = {"source": "Comtesse de Ségur, Livre de messe des petits enfants (1858) – domaine public",
                 "angelus": FRENCH_ANGELUS, "regina": TEXTS["en"]["regina"], "reginaLanguage": "en"}
    (ROOT / "pray" / "Resources" / "angelus.json").write_text(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(sorted(out))


if __name__ == "__main__":
    main()
