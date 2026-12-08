"""Picks the stained-glass picture of every card: a scene (the background of the window) and two
motifs (SF Symbols) related to the card – from the card's English texts, with hand-picked choices
for the best-known cards. Used by tools/saints/build.py and tools/cards/build.py."""
import re

# The emblem keys of the card data → SF Symbols (the same as CardArt.symbol in SaintsView.swift)
EMBLEMS = {
    "book": "book.closed.fill", "boat": "sailboat.fill", "flame": "flame.fill", "arrow": "arrow.up.right",
    "bird": "bird.fill", "lamb": "heart.fill", "heart": "heart.fill", "quill": "pencil.and.scribble",
    "sword": "shield.lefthalf.filled", "shield": "shield.lefthalf.filled", "scroll": "scroll.fill",
    "children": "figure.2.and.child.holdinghands", "light": "lightbulb.fill", "key": "key.fill",
    "cross": "cross.fill", "crown": "crown.fill", "star": "star.fill", "fish": "fish.fill",
    "globe": "globe.europe.africa.fill", "music": "music.note", "hands": "hands.and.sparkles.fill",
    "church": "building.columns.fill", "eye": "eye.fill", "sun": "sun.max.fill", "drop": "drop.fill",
    "bell": "bell.fill", "basket": "basket.fill", "mountain": "mountain.2.fill", "tree": "tree.fill",
    "flower": "camera.macro", "lily": "camera.macro", "rose": "camera.macro", "medical": "cross.case.fill",
    "rays": "rays", "paw": "pawprint.fill", "rosary": "circle.hexagongrid.fill", "wings": "bird.fill",
}

# Words in the English texts → a motif, in order of importance
MOTIFS = [
    (r"\bark\b|\bflood|\bnoah", "rainbow"),
    (r"\blions?\b", "pawprint.fill"),
    (r"\bfish|fisherm|\bnets?\b", "fish.fill"),
    (r"\bships?\b|\bsail|\bboats?\b|shipwreck|voyage|\bisland|\bsea\b|\blake\b", "sailboat.fill"),
    (r"calendar", "calendar"),
    (r"\bradio", "antenna.radiowaves.left.and.right"),
    (r"\btravel|visited \d+ countries|\bjourney", "airplane"),
    (r"\bpaint|fresco|mosaic|\bart\b|\bartist|sistine|bernini|michelangelo|raphael", "paintpalette.fill"),
    (r"library|manuscript|translat", "books.vertical.fill"),
    (r"universit|\bschools?\b|\bteach|\bpupil|\bstudent|\bcollege|\btaught", "graduationcap.fill"),
    (r"\bmusic|\bhymn|\bsongs?\b|\bsang\b|\bsing\b|\bchant|\bharp\b|\borgan\b|\bpsalm|\bchoir|compos", "music.note"),
    (r"hospital|\bsick|\bplague|lepro|\blepers?\b|\bheal|physician|medicine|\bnurs|epidemic", "cross.case.fill"),
    (r"\bbread|\bhungry|\bhunger|famine|\bstarv|\bfeed|\bfed\b|\bloaves|\bgrain|\bmanna", "basket.fill"),
    (r"\bpoor\b|beggar|\balms|charit|generos", "hand.raised.fill"),
    (r"\bchild|\bboys?\b|\bgirls?\b|orphan|\bbaby|\binfant|young people|\byouth", "figure.2.and.child.holdinghands"),
    (r"\bemperor|\bkings?\b|\bqueens?\b|\bcrown|\bprinces?s?\b|\bthrone|\broyal", "crown.fill"),
    (r"\bprison|imprison|captiv|\bchains?\b|\bjail|\bexile|deported", "lock.fill"),
    (r"\bbattle|\bwars?\b|\bsoldier|\barmy|\bknight|\bswords?\b|crusade|\bdefend", "shield.lefthalf.filled"),
    (r"\bfire|\bflame|\bburn|\btorch|furnace", "flame.fill"),
    (r"\bstars?\b|astronom|\bmagi\b", "star.fill"),
    (r"\bnight|\bdream", "moon.stars.fill"),
    (r"\bwater|\briver|\bjordan|\bspring\b|\bbaptis|\brain\b", "drop.fill"),
    (r"mountain|\bsinai|\bcarmel|\btabor|\bhills?\b", "mountain.2.fill"),
    (r"\bdesert|\bhermit|wilderness|\btents?\b", "tent.fill"),
    (r"\btrees?\b|\boak\b|\bforest|\bfig\b|sycamore|\bcedar|\bpalms?\b", "tree.fill"),
    (r"\bgarden|\bflowers?\b|\broses?\b|\blil(y|ies)\b|blossom", "camera.macro"),
    (r"\bdove|\bholy spirit|\bbirds?\b|\braven|\beagle", "bird.fill"),
    (r"\bangels?\b|archangel", "sparkles"),
    (r"\bkeys?\b", "key.fill"),
    (r"\brosary", "circle.hexagongrid.fill"),
    (r"\bchurch|basilica|cathedral|\btemple|\bchapel|\babbey|monaster|\bconvent", "building.columns.fill"),
    (r"\bbooks?\b|\bwrote|\bwritings?\b|\bletters?\b|\bgospel|scripture|\bbible|theolog", "book.closed.fill"),
    (r"\bpeace|reconcil|\bforg[ia]ve", "hands.and.sparkles.fill"),
    (r"\bmartyr|beheaded|\bkilled|\bstoned|crucif|died for", "laurel.leading"),
    (r"\bpray", "hands.and.sparkles.fill"),
    (r"\bbells?\b|\bnoon", "bell.fill"),
    (r"\bwine\b|\bcana\b|\bsupper|eucharist|communion", "wineglass.fill"),
    (r"\blight\b|\blamp|\bcandle", "lightbulb.fill"),
    (r"\bwalk|\bpilgrim|barefoot|\broads?\b", "figure.walk"),
    (r"\bmother|\bmary\b|\bfamily|\bwife|\bhusband|\bmarri", "heart.fill"),
    (r"\bcross\b|\bpassion\b|calvary|golgotha", "cross.fill"),
    (r"\bcouncil|\bsynod|conclave|\belect", "person.3.fill"),
    (r"\bbuil[dt]|rebuil|restor|renew", "hammer.fill"),
    (r"\bdays\b|\bweeks\b|\bmonths\b", "hourglass"),
    (r"\blaw\b|lawyer|jurist|\blegal|\bdecree", "scalemass.fill"),
    (r"canoni[sz]", "sparkles"),
    (r"\bmonk|benedictine|cistercian|franciscan|dominican|camaldolese|\bfriar", "leaf.fill"),
    (r"\bworld|\bnations|america|\basia|\bafrica|\bchina|\bindia|\bjapan|\bmission", "globe.europe.africa.fill"),
]

# Words → the scene behind the motifs
SCENES = [
    (r"\bsea\b|\bships?\b|\bsail|\bboats?\b|\blake\b|\bfish|\bflood|\bisland|\bjonah|\bwater|\briver|\bjordan", "sea"),
    (r"\bfire|\bflame|\bburn|pentecost|furnace|\btorch", "fire"),
    (r"\bnight|\bstars?\b|\bdream|\bmagi\b|christmas|nativity|bethlehem", "night"),
    (r"\bdesert|wilderness|\bhermit|\begypt|\bexile|\bsinai", "desert"),
    (r"mountain|\bhills?\b|\btabor|\bcarmel|\balps|\bandes", "mountain"),
    (r"\bgarden|\beden\b|\bflowers?\b|\broses?\b|\blil(y|ies)\b|\btrees?\b|\bfields?\b|harvest|vineyard", "garden"),
    (r"\brome\b|\bcity|jerusalem|basilica|\bchurch|\btemple|cathedral|vatican|\bpalace", "city"),
]

# Hand-picked pictures: card id → (main motif, second motif, scene)
OVERRIDES = {
    # Bible people
    "adam_eve": ("tree.fill", "leaf.fill", "garden"), "abel": ("heart.fill", "leaf.fill", "garden"),
    "noah": ("sailboat.fill", "rainbow", "sea"), "abraham": ("star.fill", "tent.fill", "night"),
    "sarah": ("tent.fill", "face.smiling", "desert"), "melchizedek": ("wineglass.fill", "crown.fill", "city"),
    "isaac": ("flame.fill", "mountain.2.fill", "mountain"), "rebekah": ("drop.fill", "pawprint.fill", "desert"),
    "jacob": ("star.fill", "stairs", "night"), "rachel": ("heart.fill", "drop.fill", "desert"),
    "joseph_egypt": ("crown.fill", "moon.stars.fill", "desert"), "job": ("hands.and.sparkles.fill", "cloud.bolt.fill", "desert"),
    "moses": ("scroll.fill", "flame.fill", "mountain"), "aaron": ("camera.macro", "flame.fill", "desert"),
    "miriam": ("music.note", "water.waves", "sea"), "joshua": ("bell.fill", "building.columns.fill", "city"),
    "deborah": ("tree.fill", "music.note", "garden"), "gideon": ("flame.fill", "bell.fill", "night"),
    "samson": ("pawprint.fill", "building.columns.fill", "city"), "ruth": ("basket.fill", "leaf.fill", "garden"),
    "hannah": ("hands.and.sparkles.fill", "figure.and.child.holdinghands", "city"), "samuel": ("ear.fill", "moon.stars.fill", "night"),
    "jonathan": ("arrow.up.right", "heart.fill", "garden"), "david": ("music.note", "crown.fill", "mountain"),
    "solomon": ("building.columns.fill", "crown.fill", "city"), "elijah": ("flame.fill", "bird.fill", "mountain"),
    "elisha": ("drop.fill", "figure.walk", "desert"), "jonah": ("fish.fill", "water.waves", "sea"),
    "isaiah": ("sparkles", "flame.fill", "city"), "jeremiah": ("scroll.fill", "drop.fill", "city"),
    "tobit_tobias": ("sparkles", "fish.fill", "sea"), "judith": ("shield.lefthalf.filled", "moon.stars.fill", "night"),
    "ezekiel": ("eye.fill", "wind", "desert"), "daniel": ("pawprint.fill", "hands.and.sparkles.fill", "night"),
    "esther": ("crown.fill", "heart.fill", "city"), "ezra_nehemiah": ("book.closed.fill", "hammer.fill", "city"),
    "judas_maccabeus": ("shield.lefthalf.filled", "lightbulb.fill", "city"), "maccabean_mother": ("heart.fill", "laurel.leading", "city"),
    "zechariah_elizabeth": ("bell.fill", "figure.and.child.holdinghands", "city"), "mary": ("star.fill", "camera.macro", "night"),
    "simeon_anna": ("lightbulb.fill", "figure.and.child.holdinghands", "city"), "magi": ("star.fill", "gift.fill", "night"),
    "nicodemus": ("moon.stars.fill", "heart.fill", "night"), "samaritan_woman": ("drop.fill", "sun.max.fill", "desert"),
    "zacchaeus": ("tree.fill", "house.fill", "city"), "bartimaeus": ("eye.fill", "figure.walk", "desert"),
    "good_thief": ("cross.fill", "sparkles", "night"), "joseph_arimathea": ("mountain.2.fill", "cross.fill", "garden"),
    "philip_deacon": ("drop.fill", "book.closed.fill", "desert"), "cornelius": ("shield.lefthalf.filled", "bird.fill", "city"),
    "lydia": ("heart.fill", "water.waves", "sea"), "priscilla_aquila": ("tent.fill", "house.fill", "city"),
    # Bible events
    "creation": ("sun.max.fill", "moon.stars.fill", "sky"), "fall": ("tree.fill", "leaf.fill", "garden"),
    "flood": ("sailboat.fill", "rainbow", "sea"), "babel": ("building.2.fill", "bubble.left.and.bubble.right.fill", "sky"),
    "call_abraham": ("star.fill", "figure.walk", "night"), "joseph_sold": ("crown.fill", "drop.fill", "desert"),
    "burning_bush": ("flame.fill", "leaf.fill", "mountain"), "passover": ("heart.fill", "house.fill", "night"),
    "red_sea": ("water.waves", "figure.walk", "sea"), "manna": ("basket.fill", "cloud.fill", "desert"),
    "commandments": ("scroll.fill", "cloud.bolt.fill", "mountain"), "jericho": ("bell.fill", "building.2.fill", "city"),
    "david_goliath": ("circle.fill", "shield.lefthalf.filled", "mountain"), "ark_jerusalem": ("music.note", "crown.fill", "city"),
    "temple": ("building.columns.fill", "cloud.fill", "city"), "carmel": ("flame.fill", "cloud.rain.fill", "mountain"),
    "exile": ("drop.fill", "music.note", "desert"), "return_exile": ("hammer.fill", "building.columns.fill", "city"),
    "annunciation": ("sparkles", "camera.macro", "garden"), "visitation": ("heart.fill", "figure.walk", "mountain"),
    "nativity": ("star.fill", "figure.and.child.holdinghands", "night"), "presentation": ("lightbulb.fill", "bird.fill", "city"),
    "flight_egypt": ("figure.walk", "star.fill", "desert"), "finding_temple": ("book.closed.fill", "building.columns.fill", "city"),
    "baptism_jordan": ("bird.fill", "drop.fill", "sea"), "temptation": ("mountain.2.fill", "sun.max.fill", "desert"),
    "cana": ("wineglass.fill", "heart.fill", "city"), "sermon_mount": ("mountain.2.fill", "hands.and.sparkles.fill", "mountain"),
    "loaves": ("basket.fill", "fish.fill", "garden"), "walking_water": ("figure.walk", "water.waves", "sea"),
    "transfiguration": ("sun.max.fill", "cloud.fill", "mountain"), "prodigal_son": ("heart.fill", "house.fill", "garden"),
    "good_samaritan": ("cross.case.fill", "figure.walk", "desert"), "lazarus_raised": ("lightbulb.fill", "mountain.2.fill", "garden"),
    "palm_sunday": ("tree.fill", "crown.fill", "city"), "last_supper": ("wineglass.fill", "basket.fill", "night"),
    "gethsemane": ("tree.fill", "moon.stars.fill", "night"), "trial": ("crown.fill", "hand.raised.fill", "city"),
    "way_cross": ("cross.fill", "figure.walk", "city"), "crucifixion": ("cross.fill", "heart.fill", "night"),
    "resurrection": ("sun.max.fill", "sparkles", "garden"), "emmaus": ("heart.fill", "figure.walk", "desert"),
    "ascension": ("cloud.fill", "sparkles", "sky"), "pentecost": ("flame.fill", "bird.fill", "fire"),
    "saul_conversion": ("lightbulb.fill", "eye.fill", "desert"), "council_jerusalem": ("building.columns.fill", "person.3.fill", "city"),
    "paul_rome": ("sailboat.fill", "water.waves", "sea"), "new_jerusalem": ("crown.fill", "building.2.fill", "sky"),
    # A few saints and popes with a well-known emblem
    "francis_assisi": ("bird.fill", "sun.max.fill", "garden"), "carlo_acutis": ("desktopcomputer", "sun.max.fill", "city"),
    "isidore": ("books.vertical.fill", "globe.europe.africa.fill", "city"), "clare": ("sun.max.fill", "tv.fill", "city"),
    "patrick": ("leaf.fill", "tree.fill", "garden"), "cecilia": ("music.note", "camera.macro", "city"),
    "lucy": ("eye.fill", "lightbulb.fill", "night"), "nicholas": ("gift.fill", "star.fill", "night"),
    "martin_tours": ("shield.lefthalf.filled", "hand.raised.fill", "city"), "anthony_padua": ("book.closed.fill", "magnifyingglass", "city"),
    "joan_of_arc": ("flag.fill", "shield.lefthalf.filled", "fire"), "george": ("shield.lefthalf.filled", "lizard.fill", "mountain"),
    "albert_great": ("star.fill", "leaf.fill", "night"), "hildegard": ("music.note", "leaf.fill", "garden"),
    "kolbe": ("crown.fill", "heart.fill", "city"), "john_paul_ii": ("cross.fill", "airplane", "mountain"),
    "faustina": ("rays", "heart.fill", "sky"), "bartolo_longo": ("circle.hexagongrid.fill", "building.columns.fill", "city"),
    "p_gregory13": ("key.fill", "calendar", "city"), "p_sixtus4": ("key.fill", "paintpalette.fill", "city"),
    "p_julius2": ("key.fill", "paintpalette.fill", "city"), "p_nicholas5": ("key.fill", "books.vertical.fill", "city"),
    "p_sylvester2": ("key.fill", "number", "night"), "p_pius11": ("key.fill", "antenna.radiowaves.left.and.right", "city"),
    "p_john_paul2": ("key.fill", "airplane", "mountain"), "p_francis": ("key.fill", "leaf.fill", "garden"),
    "p_leo14": ("key.fill", "globe.americas.fill", "city"), "p_peter": ("key.fill", "fish.fill", "sea"),
    "p_leo13": ("key.fill", "circle.hexagongrid.fill", "city"), "p_pius5": ("key.fill", "circle.hexagongrid.fill", "sea"),
    "p_callixtus3": ("key.fill", "bell.fill", "city"), "p_urban4": ("key.fill", "sun.max.fill", "city"),
    "p_celestine5": ("key.fill", "mountain.2.fill", "mountain"), "p_boniface8": ("key.fill", "figure.walk", "city"),
    "p_leo1": ("key.fill", "shield.lefthalf.filled", "city"), "p_gregory1": ("key.fill", "music.note", "city"),
}

ALL_SCENES = ["sea", "fire", "night", "desert", "mountain", "garden", "city", "sky"]


def picture(card_id, emblem_key, english_texts, category):
    """(main, second, scene) for one card"""
    if card_id in OVERRIDES:
        return OVERRIDES[card_id]
    text = " ".join(english_texts).lower()
    main = EMBLEMS.get(emblem_key, "sparkles")
    if category == "popes":
        main = "key.fill"
    found = []
    for pattern, motif in MOTIFS:
        match = re.search(pattern, text)
        if match and motif != main:
            found.append((match.start(), motif))
    found.sort()
    second = found[0][1] if found else ("cross.fill" if main != "cross.fill" else "star.fill")
    scene = None
    for pattern, name in SCENES:
        if re.search(pattern, text):
            scene = name
            break
    if scene is None:
        # Spread the rest over the calmer scenes, but the same card always gets the same one
        scene = ["sky", "garden", "city", "mountain"][sum(map(ord, card_id)) % 4]
    return (main, second, scene)


def add_pictures(cards, category):
    for c in cards:
        english = [c["bio"][1]] + ([c["patron"][1]] if "patron" in c else [])
        main, second, scene = picture(c["id"], c.get("symbol", ""), english, category)
        assert scene in ALL_SCENES, (c["id"], scene)
        c["art"] = {"main": main, "second": second, "scene": scene}
