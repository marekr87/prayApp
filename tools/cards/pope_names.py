"""Papal names in the 12 app languages (pl, en, la, de, fr, it, es, pt, nl, sv, hr, tr) and the
rules that build the full card title, e.g. "Święty Pius X" / "San Pio X" / "Aziz X. Pius"."""
N = {
 "peter":["Piotr","Peter","Petrus","Petrus","Pierre","Pietro","Pedro","Pedro","Petrus","Petrus","Petar","Petrus"],
 "linus":["Linus","Linus","Linus","Linus","Lin","Lino","Lino","Lino","Linus","Linus","Lino","Linus"],
 "anacletus":["Anaklet","Anacletus","Anacletus","Anaklet","Anaclet","Anacleto","Anacleto","Anacleto","Anacletus","Anacletus","Anaklet","Anakletus"],
 "clement":["Klemens","Clement","Clemens","Clemens","Clément","Clemente","Clemente","Clemente","Clemens","Clemens","Klement","Clemens"],
 "evaristus":["Ewaryst","Evaristus","Evaristus","Evaristus","Évariste","Evaristo","Evaristo","Evaristo","Evaristus","Evaristus","Evarist","Evaristus"],
 "alexander":["Aleksander","Alexander","Alexander","Alexander","Alexandre","Alessandro","Alejandro","Alexandre","Alexander","Alexander","Aleksandar","Aleksander"],
 "sixtus":["Sykstus","Sixtus","Xystus","Sixtus","Sixte","Sisto","Sixto","Sisto","Sixtus","Sixtus","Siksto","Sixtus"],
 "telesphorus":["Telesfor","Telesphorus","Telesphorus","Telesphorus","Télesphore","Telesforo","Telesforo","Telésforo","Telesphorus","Telesforus","Telesfor","Telesforus"],
 "hyginus":["Hygin","Hyginus","Hyginus","Hyginus","Hygin","Igino","Higinio","Higino","Hyginus","Hyginus","Higin","Hyginus"],
 "pius":["Pius","Pius","Pius","Pius","Pie","Pio","Pío","Pio","Pius","Pius","Pio","Pius"],
 "anicetus":["Anicet","Anicetus","Anicetus","Anicet","Anicet","Aniceto","Aniceto","Aniceto","Anicetus","Anicetus","Anicet","Anicetus"],
 "soter":["Soter","Soter","Soter","Soter","Soter","Sotero","Sotero","Sotero","Soter","Soter","Soter","Soter"],
 "eleutherius":["Eleuteriusz","Eleutherius","Eleutherius","Eleutherus","Éleuthère","Eleuterio","Eleuterio","Eleutério","Eleutherius","Eleutherius","Eleuterije","Eleutherius"],
 "victor":["Wiktor","Victor","Victor","Viktor","Victor","Vittore","Víctor","Vítor","Victor","Viktor","Viktor","Viktor"],
 "zephyrinus":["Zefiryn","Zephyrinus","Zephyrinus","Zephyrinus","Zéphyrin","Zefirino","Ceferino","Zeferino","Zephyrinus","Zefyrinus","Zefirin","Zefirinus"],
 "callixtus":["Kalikst","Callixtus","Callistus","Kallixtus","Calixte","Callisto","Calixto","Calisto","Callixtus","Callixtus","Kalist","Kallistus"],
 "urban":["Urban","Urban","Urbanus","Urban","Urbain","Urbano","Urbano","Urbano","Urbanus","Urban","Urban","Urbanus"],
 "pontian":["Poncjan","Pontian","Pontianus","Pontianus","Pontien","Ponziano","Ponciano","Ponciano","Pontianus","Pontianus","Poncijan","Pontianus"],
 "anterus":["Anteros","Anterus","Anterus","Anterus","Antère","Antero","Antero","Antero","Anterus","Anterus","Anter","Anterus"],
 "fabian":["Fabian","Fabian","Fabianus","Fabian","Fabien","Fabiano","Fabián","Fabião","Fabianus","Fabianus","Fabijan","Fabianus"],
 "cornelius":["Korneliusz","Cornelius","Cornelius","Kornelius","Corneille","Cornelio","Cornelio","Cornélio","Cornelius","Cornelius","Kornelije","Kornelius"],
 "lucius":["Lucjusz","Lucius","Lucius","Lucius","Luce","Lucio","Lucio","Lúcio","Lucius","Lucius","Lucije","Lucius"],
 "stephen":["Stefan","Stephen","Stephanus","Stephan","Étienne","Stefano","Esteban","Estêvão","Stefanus","Stefan","Stjepan","Stefanus"],
 "dionysius":["Dionizy","Dionysius","Dionysius","Dionysius","Denys","Dionisio","Dionisio","Dionísio","Dionysius","Dionysius","Dionizije","Dionysius"],
 "felix":["Feliks","Felix","Felix","Felix","Félix","Felice","Félix","Félix","Felix","Felix","Feliks","Felix"],
 "eutychian":["Eutychian","Eutychian","Eutychianus","Eutychianus","Eutychien","Eutichiano","Eutiquiano","Eutiquiano","Eutychianus","Eutychianus","Eutihijan","Eutihianus"],
 "caius":["Kajus","Caius","Caius","Cajus","Caïus","Caio","Cayo","Caio","Cajus","Gajus","Kajo","Gaius"],
 "marcellinus":["Marcelin","Marcellinus","Marcellinus","Marcellinus","Marcellin","Marcellino","Marcelino","Marcelino","Marcellinus","Marcellinus","Marcelin","Marcellinus"],
 "marcellus":["Marceli","Marcellus","Marcellus","Marcellus","Marcel","Marcello","Marcelo","Marcelo","Marcellus","Marcellus","Marcel","Marcellus"],
 "eusebius":["Euzebiusz","Eusebius","Eusebius","Eusebius","Eusèbe","Eusebio","Eusebio","Eusébio","Eusebius","Eusebius","Euzebije","Eusebius"],
 "miltiades":["Milcjades","Miltiades","Miltiades","Miltiades","Miltiade","Milziade","Melquíades","Milcíades","Miltiades","Miltiades","Milcijad","Miltiades"],
 "sylvester":["Sylwester","Sylvester","Silvester","Silvester","Sylvestre","Silvestro","Silvestre","Silvestre","Silvester","Silvester","Silvestar","Silvester"],
 "mark":["Marek","Mark","Marcus","Markus","Marc","Marco","Marcos","Marcos","Marcus","Markus","Marko","Markus"],
 "julius":["Juliusz","Julius","Iulius","Julius","Jules","Giulio","Julio","Júlio","Julius","Julius","Julije","Julius"],
 "liberius":["Liberiusz","Liberius","Liberius","Liberius","Libère","Liberio","Liberio","Libério","Liberius","Liberius","Liberije","Liberius"],
 "damasus":["Damazy","Damasus","Damasus","Damasus","Damase","Damaso","Dámaso","Dâmaso","Damasus","Damasus","Damaz","Damasus"],
 "siricius":["Syrycjusz","Siricius","Siricius","Siricius","Sirice","Siricio","Siricio","Sirício","Siricius","Siricius","Siricije","Siricius"],
 "anastasius":["Anastazy","Anastasius","Anastasius","Anastasius","Anastase","Anastasio","Anastasio","Anastácio","Anastasius","Anastasius","Anastazije","Anastasius"],
 "innocent":["Innocenty","Innocent","Innocentius","Innozenz","Innocent","Innocenzo","Inocencio","Inocêncio","Innocentius","Innocentius","Inocent","Innocentius"],
 "zosimus":["Zozym","Zosimus","Zosimus","Zosimus","Zosime","Zosimo","Zósimo","Zósimo","Zosimus","Zosimus","Zosim","Zosimus"],
 "boniface":["Bonifacy","Boniface","Bonifatius","Bonifatius","Boniface","Bonifacio","Bonifacio","Bonifácio","Bonifatius","Bonifatius","Bonifacije","Bonifatius"],
 "celestine":["Celestyn","Celestine","Caelestinus","Coelestin","Célestin","Celestino","Celestino","Celestino","Celestinus","Celestinus","Celestin","Celestinus"],
 "leo":["Leon","Leo","Leo","Leo","Léon","Leone","León","Leão","Leo","Leo","Lav","Leo"],
 "hilarius":["Hilary","Hilarius","Hilarus","Hilarius","Hilaire","Ilario","Hilario","Hilário","Hilarius","Hilarius","Hilarije","Hilarius"],
 "simplicius":["Symplicjusz","Simplicius","Simplicius","Simplicius","Simplice","Simplicio","Simplicio","Simplício","Simplicius","Simplicius","Simplicije","Simplicius"],
 "gelasius":["Gelazy","Gelasius","Gelasius","Gelasius","Gélase","Gelasio","Gelasio","Gelásio","Gelasius","Gelasius","Gelazije","Gelasius"],
 "symmachus":["Symmachus","Symmachus","Symmachus","Symmachus","Symmaque","Simmaco","Símaco","Símaco","Symmachus","Symmachus","Simah","Symmakhos"],
 "hormisdas":["Hormizdas","Hormisdas","Hormisdas","Hormisdas","Hormisdas","Ormisda","Hormisdas","Hormisdas","Hormisdas","Hormisdas","Hormizda","Hormisdas"],
 "john":["Jan","John","Ioannes","Johannes","Jean","Giovanni","Juan","João","Johannes","Johannes","Ivan","Yuhanna"],
 "agapetus":["Agapit","Agapetus","Agapetus","Agapitus","Agapet","Agapito","Agapito","Agapito","Agapitus","Agapetus","Agapit","Agapetus"],
 "silverius":["Sylweriusz","Silverius","Silverius","Silverius","Silvère","Silverio","Silverio","Silvério","Silverius","Silverius","Silverije","Silverius"],
 "vigilius":["Wigiliusz","Vigilius","Vigilius","Vigilius","Vigile","Vigilio","Vigilio","Vigílio","Vigilius","Vigilius","Vigilije","Vigilius"],
 "pelagius":["Pelagiusz","Pelagius","Pelagius","Pelagius","Pélage","Pelagio","Pelagio","Pelágio","Pelagius","Pelagius","Pelagije","Pelagius"],
 "benedict":["Benedykt","Benedict","Benedictus","Benedikt","Benoît","Benedetto","Benedicto","Bento","Benedictus","Benedikt","Benedikt","Benediktus"],
 "gregory":["Grzegorz","Gregory","Gregorius","Gregor","Grégoire","Gregorio","Gregorio","Gregório","Gregorius","Gregorius","Grgur","Gregorius"],
 "sabinian":["Sabinian","Sabinian","Sabinianus","Sabinianus","Sabinien","Sabiniano","Sabiniano","Sabiniano","Sabinianus","Sabinianus","Sabinijan","Sabinianus"],
 "adeodatus":["Adeodat","Adeodatus","Adeodatus","Adeodatus","Adéodat","Adeodato","Adeodato","Adeodato","Adeodatus","Adeodatus","Adeodat","Adeodatus"],
 "honorius":["Honoriusz","Honorius","Honorius","Honorius","Honorius","Onorio","Honorio","Honório","Honorius","Honorius","Honorije","Honorius"],
 "severinus":["Seweryn","Severinus","Severinus","Severin","Séverin","Severino","Severino","Severino","Severinus","Severinus","Severin","Severinus"],
 "theodore":["Teodor","Theodore","Theodorus","Theodor","Théodore","Teodoro","Teodoro","Teodoro","Theodorus","Teodor","Teodor","Teodoros"],
 "martin":["Marcin","Martin","Martinus","Martin","Martin","Martino","Martín","Martinho","Martinus","Martin","Martin","Martin"],
 "eugene":["Eugeniusz","Eugene","Eugenius","Eugen","Eugène","Eugenio","Eugenio","Eugénio","Eugenius","Eugenius","Eugen","Eugenius"],
 "vitalian":["Witalian","Vitalian","Vitalianus","Vitalian","Vitalien","Vitaliano","Vitaliano","Vitaliano","Vitalianus","Vitalianus","Vitalijan","Vitalianus"],
 "donus":["Donus","Donus","Donus","Donus","Donus","Dono","Dono","Dono","Donus","Donus","Don","Donus"],
 "agatho":["Agaton","Agatho","Agatho","Agatho","Agathon","Agatone","Agatón","Agatão","Agatho","Agatho","Agaton","Agaton"],
 "conon":["Konon","Conon","Conon","Konon","Conon","Conone","Conón","Cónon","Conon","Konon","Konon","Konon"],
 "sergius":["Sergiusz","Sergius","Sergius","Sergius","Serge","Sergio","Sergio","Sérgio","Sergius","Sergius","Sergije","Sergius"],
 "sisinnius":["Syzyniusz","Sisinnius","Sisinnius","Sisinnius","Sisinnius","Sisinnio","Sisinio","Sisínio","Sisinnius","Sisinnius","Sisinije","Sisinnius"],
 "constantine":["Konstantyn","Constantine","Constantinus","Konstantin","Constantin","Costantino","Constantino","Constantino","Constantijn","Konstantin","Konstantin","Konstantin"],
 "zachary":["Zachariasz","Zachary","Zacharias","Zacharias","Zacharie","Zaccaria","Zacarías","Zacarias","Zacharias","Sakarias","Zaharija","Zekeriya"],
 "paul":["Paweł","Paul","Paulus","Paul","Paul","Paolo","Pablo","Paulo","Paulus","Paulus","Pavao","Paulus"],
 "adrian":["Hadrian","Adrian","Hadrianus","Hadrian","Adrien","Adriano","Adriano","Adriano","Adrianus","Hadrianus","Hadrijan","Hadrianus"],
 "paschal":["Paschalis","Paschal","Paschalis","Paschalis","Pascal","Pasquale","Pascual","Pascoal","Paschalis","Paschalis","Paskal","Paskalis"],
 "valentine":["Walenty","Valentine","Valentinus","Valentin","Valentin","Valentino","Valentín","Valentim","Valentinus","Valentinus","Valentin","Valentinus"],
 "nicholas":["Mikołaj","Nicholas","Nicolaus","Nikolaus","Nicolas","Niccolò","Nicolás","Nicolau","Nicolaas","Nikolaus","Nikola","Nikolaus"],
 "marinus":["Maryn","Marinus","Marinus","Marinus","Marin","Marino","Marino","Marino","Marinus","Marinus","Marin","Marinus"],
 "formosus":["Formozus","Formosus","Formosus","Formosus","Formose","Formoso","Formoso","Formoso","Formosus","Formosus","Formoz","Formosus"],
 "romanus":["Roman","Romanus","Romanus","Romanus","Romain","Romano","Romano","Romano","Romanus","Romanus","Roman","Romanus"],
 "lando":["Lando","Lando","Lando","Lando","Landon","Lando","Lando","Lando","Lando","Lando","Lando","Lando"],
 "francis":["Franciszek","Francis","Franciscus","Franziskus","François","Francesco","Francisco","Francisco","Franciscus","Franciskus","Franjo","Franciscus"],
 "john_paul":["Jan Paweł","John Paul","Ioannes Paulus","Johannes Paul","Jean-Paul","Giovanni Paolo","Juan Pablo","João Paulo","Johannes Paulus","Johannes Paulus","Ivan Pavao","Jean Paul"],
}

SAINT = ["Święty","Saint","Sanctus","Hl.","Saint","San","San","São","Heilige","Den helige","Sveti","Aziz"]
BLESSED = ["Błogosławiony","Blessed","Beatus","Sel.","Bienheureux","Beato","Beato","Beato","Zalige","Salige","Blaženi","Kutsanmış"]

def title(base, roman, status):
    out = []
    for i in range(12):
        name = N[base][i]
        if roman:
            if i == 11:                      # Turkish: "XII. Pius"
                name = f"{roman}. {name}"
            elif i in (3, 10):               # German, Croatian: "Pius XII."
                name = f"{name} {roman}."
            elif i == 4 and roman == "I":    # French: "Clément Ier"
                name = f"{name} Ier"
            else:
                name = f"{name} {roman}"
        if status == "S":
            prefix = SAINT[i]
            if i == 5:                       # Italian: Sant' before a vowel, Santo before s+consonant
                first = N[base][i]
                if first[0] in "AEIOU":
                    prefix = "Sant’"
                elif first[0] == "S" and first[1] not in "aeiou":
                    prefix = "Santo"
            if i == 7 and N[base][i][0] in "AEIOUÁÉ":   # Portuguese: Santo before a vowel
                prefix = "Santo"
            name = prefix + name if prefix.endswith("’") else f"{prefix} {name}"
        elif status == "B":
            name = f"{BLESSED[i]} {name}"
        out.append(name)
    return out

def ordinal(n):
    return [f"{n}. papież", f"Pope no. {n}", f"papa {n}", f"{n}. Papst", f"{n}{'er' if n == 1 else 'e'} pape",
            f"{n}° papa", f"{n}.º papa", f"{n}.º papa", f"{n}e paus", f"påve nr {n}", f"{n}. papa", f"{n}. papa"]
