"""One-off: adds the texts of the card collection to pray/L10n.swift (12 languages) and rewrites
the guide section about the album of saints so it describes the whole collection."""
import os, re
root = os.path.dirname(os.path.abspath(__file__))
path = os.path.join(root, "..", "..", "pray", "L10n.swift")
s = open(path, encoding="utf-8").read()
LANGS = ["pl", "en", "la", "de", "fr", "it", "es", "pt", "nl", "sv", "hr", "tr"]

NEW = {
 "ui_collection": ["Kolekcja", "Collection", "Collectio", "Sammlung", "Collection", "Collezione", "Colección", "Coleção", "Collectie", "Samling", "Zbirka", "Koleksiyon"],
 "ui_collection_hint": [
  "Każdy dzień modlitwy odkrywa nowe karty – w dniu wspomnienia świętego właśnie jego. Osiągnięcia dają dodatkowe karty, a po roku modlitwy zbierzesz wszystkie.",
  "Every day of prayer reveals new cards – on a saint’s day, that very saint. Achievements bring extra cards, and after a year of prayer you will have them all.",
  "Quisque dies orationis novas chartas aperit – in die festo sancti ipsum. Praemia chartas addunt, et post annum orationis omnes habebis.",
  "Jeder Gebetstag deckt neue Karten auf – am Gedenktag eines Heiligen genau ihn. Erfolge bringen zusätzliche Karten, und nach einem Jahr Gebet hast du alle.",
  "Chaque jour de prière révèle de nouvelles cartes – le jour de sa fête, ce saint-là. Les réussites apportent des cartes en plus, et après un an de prière tu les auras toutes.",
  "Ogni giorno di preghiera svela nuove carte – nel giorno della sua memoria proprio quel santo. I traguardi portano carte in più e dopo un anno di preghiera le avrai tutte.",
  "Cada día de oración descubre cartas nuevas – en el día de un santo, ese mismo santo. Los logros dan cartas extra y tras un año de oración las tendrás todas.",
  "Cada dia de oração revela novas cartas – no dia de um santo, esse mesmo santo. As conquistas dão cartas extra e ao fim de um ano de oração terá todas.",
  "Elke gebedsdag onthult nieuwe kaarten – op de feestdag van een heilige precies die heilige. Prestaties geven extra kaarten, en na een jaar gebed heb je ze allemaal.",
  "Varje bönedag avslöjar nya kort – på ett helgons dag just det helgonet. Utmärkelser ger extra kort, och efter ett år av bön har du alla.",
  "Svaki dan molitve otkriva nove karte – na blagdan sveca baš njega. Postignuća donose dodatne karte, a nakon godine molitve imat ćeš sve.",
  "Her dua günü yeni kartlar açar – bir azizin gününde tam da o azizi. Başarılar ek kartlar getirir; bir yıllık duadan sonra hepsine sahip olursun."],
 "ui_bible_people": ["Postacie biblijne", "People of the Bible", "Personae Bibliorum", "Gestalten der Bibel", "Personnages de la Bible", "Personaggi della Bibbia", "Personajes de la Biblia", "Personagens da Bíblia", "Figuren uit de Bijbel", "Personer i Bibeln", "Biblijski likovi", "Kutsal Kitap kişileri"],
 "ui_bible_events": ["Wydarzenia biblijne", "Events of the Bible", "Eventus Bibliorum", "Ereignisse der Bibel", "Événements de la Bible", "Eventi della Bibbia", "Acontecimientos de la Biblia", "Acontecimentos da Bíblia", "Gebeurtenissen uit de Bijbel", "Händelser i Bibeln", "Biblijski događaji", "Kutsal Kitap olayları"],
 "ui_popes": ["Papieże", "Popes", "Summi Pontifices", "Päpste", "Papes", "Papi", "Papas", "Papas", "Pausen", "Påvar", "Pape", "Papalar"],
 "ui_card_new": ["Nowa karta", "New card", "Nova charta", "Neue Karte", "Nouvelle carte", "Nuova carta", "Nueva carta", "Nova carta", "Nieuwe kaart", "Nytt kort", "Nova karta", "Yeni kart"],
 "ui_pontificate": ["Pontyfikat", "Pontificate", "Pontificatus", "Pontifikat", "Pontificat", "Pontificato", "Pontificado", "Pontificado", "Pontificaat", "Pontifikat", "Pontifikat", "Papalık"],
}

GUIDE_T = NEW["ui_collection"]
GUIDE_B = [
 "Każdy dzień modlitwy odkrywa nowe karty w kolekcji: świętych, postaci i wydarzeń biblijnych oraz wszystkich papieży od świętego Piotra. W dniu wspomnienia świętego dostajesz właśnie jego kartę, a pozostałe są losowane. Każde osiągnięcie daje trzy karty więcej, a kilka kart odkrywa tylko konkretne osiągnięcie, np. cała nowenna pompejańska. Po roku dni modlitwy masz całą kolekcję. Na karcie jest rysunek, krótki opis i rok lub miejsce w Biblii; możesz ją udostępnić.",
 "Every day of prayer reveals new cards in the collection: saints, people and events of the Bible, and all the popes from Saint Peter. On a saint’s day you get that very saint’s card, and the others are drawn at random. Every achievement brings three more cards, and a few cards are revealed only by a particular achievement, such as the whole Pompeian Novena. After a year of prayer days you have the whole collection. Each card has a picture, a short description and the years or the place in the Bible; you can share it.",
 "Quisque dies orationis novas chartas in collectione aperit: sanctorum, personarum et eventuum Bibliorum atque omnium paparum a sancto Petro. In die festo sancti ipsius chartam accipis, ceterae sorte trahuntur. Quodque praemium tres chartas addit, et paucas chartas certum praemium tantum aperit, ut tota novena Pompeiana. Post annum dierum orationis totam collectionem habes. In charta sunt imago, brevis descriptio et anni vel locus in Bibliis; eam communicare potes.",
 "Jeder Gebetstag deckt neue Karten der Sammlung auf: Heilige, Gestalten und Ereignisse der Bibel und alle Päpste seit Petrus. Am Gedenktag eines Heiligen bekommst du genau seine Karte, die anderen werden ausgelost. Jeder Erfolg bringt drei Karten mehr, und einige Karten deckt nur ein bestimmter Erfolg auf, etwa die ganze Pompejanische Novene. Nach einem Jahr an Gebetstagen hast du die ganze Sammlung. Jede Karte zeigt ein Bild, eine kurze Beschreibung und die Jahre oder die Stelle in der Bibel; du kannst sie teilen.",
 "Chaque jour de prière révèle de nouvelles cartes de la collection : saints, personnages et événements de la Bible, et tous les papes depuis saint Pierre. Le jour de la fête d’un saint, tu reçois sa carte ; les autres sont tirées au sort. Chaque réussite apporte trois cartes de plus, et quelques cartes ne sont révélées que par une réussite précise, comme toute la neuvaine de Pompéi. Après un an de jours de prière, tu as toute la collection. Chaque carte montre une image, une courte description et les années ou le passage de la Bible ; tu peux la partager.",
 "Ogni giorno di preghiera svela nuove carte della collezione: santi, personaggi ed eventi della Bibbia e tutti i papi da san Pietro. Nel giorno della memoria di un santo ricevi proprio la sua carta, le altre sono estratte a sorte. Ogni traguardo porta tre carte in più e alcune carte si svelano solo con un traguardo preciso, come l’intera novena di Pompei. Dopo un anno di giorni di preghiera hai tutta la collezione. Ogni carta ha un’immagine, una breve descrizione e gli anni o il passo della Bibbia; puoi condividerla.",
 "Cada día de oración descubre cartas nuevas de la colección: santos, personajes y acontecimientos de la Biblia y todos los papas desde san Pedro. En la fiesta de un santo recibes precisamente su carta; las demás se sortean. Cada logro da tres cartas más, y algunas cartas solo las descubre un logro concreto, como la novena de Pompeya completa. Tras un año de días de oración tienes toda la colección. Cada carta tiene un dibujo, una breve descripción y los años o el pasaje de la Biblia; puedes compartirla.",
 "Cada dia de oração revela novas cartas da coleção: santos, personagens e acontecimentos da Bíblia e todos os papas desde São Pedro. No dia da festa de um santo recebe precisamente a sua carta; as outras são sorteadas. Cada conquista dá mais três cartas, e algumas cartas só são reveladas por uma conquista concreta, como a novena de Pompeia completa. Ao fim de um ano de dias de oração tem toda a coleção. Cada carta tem um desenho, uma breve descrição e os anos ou a passagem da Bíblia; pode partilhá-la.",
 "Elke gebedsdag onthult nieuwe kaarten van de collectie: heiligen, figuren en gebeurtenissen uit de Bijbel en alle pausen sinds Petrus. Op de feestdag van een heilige krijg je precies diens kaart, de andere worden geloot. Elke prestatie geeft drie kaarten extra, en een paar kaarten onthult alleen een bepaalde prestatie, zoals de hele Pompejaanse noveen. Na een jaar aan gebedsdagen heb je de hele collectie. Elke kaart heeft een afbeelding, een korte beschrijving en de jaren of de plaats in de Bijbel; je kunt hem delen.",
 "Varje bönedag avslöjar nya kort i samlingen: helgon, personer och händelser i Bibeln och alla påvar sedan Petrus. På ett helgons dag får du just det helgonets kort, de andra lottas fram. Varje utmärkelse ger tre kort till, och några kort avslöjas bara av en viss utmärkelse, som hela den pompejanska novenan. Efter ett år av bönedagar har du hela samlingen. Varje kort har en bild, en kort beskrivning och åren eller stället i Bibeln; du kan dela det.",
 "Svaki dan molitve otkriva nove karte u zbirci: svece, biblijske likove i događaje te sve pape od svetoga Petra. Na blagdan sveca dobivaš baš njegovu kartu, a ostale se izvlače nasumce. Svako postignuće donosi tri karte više, a neke karte otkriva samo određeno postignuće, npr. cijela pompejska devetnica. Nakon godine dana molitve imaš cijelu zbirku. Na karti su slika, kratak opis i godine ili mjesto u Bibliji; možeš je podijeliti.",
 "Her dua günü koleksiyonda yeni kartlar açar: azizler, Kutsal Kitap kişileri ve olayları ve Aziz Petrus’tan bu yana bütün papalar. Bir azizin gününde tam onun kartını alırsın, diğerleri rastgele çekilir. Her başarı üç kart daha getirir; bazı kartları ise yalnızca belirli bir başarı açar, örneğin Pompey novenasının tamamı. Bir yıllık dua gününden sonra bütün koleksiyon senindir. Her kartta bir resim, kısa bir açıklama ve yıllar ya da Kutsal Kitap’taki yeri vardır; paylaşabilirsin.",
]

def block(key, values):
    body = ",\n".join(f'            "{l}": "{v}"' for l, v in zip(LANGS, values))
    return f'        t["{key}"] = [\n{body}\n        ]\n'

def replace(key, values):
    global s
    pattern = re.compile(r'        t\["' + key + r'"\] = \[\n.*?\n        \]\n', re.S)
    assert pattern.search(s), key
    s = pattern.sub(lambda _: block(key, values), s, count=1)

replace("guide_saints_t", GUIDE_T)
replace("guide_saints_b", GUIDE_B)
added = "".join(block(k, v) for k, v in NEW.items() if f't["{k}"]' not in s)
s = s.replace("        return t\n    }()\n}", added + "        return t\n    }()\n}", 1)
open(path, "w", encoding="utf-8").write(s)
print("ok", sum(1 for k in NEW if f't["{k}"]' in s))
