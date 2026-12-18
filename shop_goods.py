"""Goods of GS shop no. 22: one entry per product, shared by shop_labels.py (draws the printed labels
into one atlas) and build_shop_interior.py (builds the packages and maps the labels on them).
All brands are made up; none is a real one.

Kinds and sizes (metres):
  box    (w, h, d)   carton, label on the front w x h, sides and top use strips of the same label
  bag    (w, h, d)   paper bag of flour or sugar, front w x h, folded top
  packet (w, h, d)   thin paper packet standing on edge (pudding, jelly, yeast)
  bottle (r, h)      turned glass or plastic bottle, `shape` picks the profile, label band `band`
  jar    (r, h)      glass jar with a metal lid, label band `band`
  can    (r, h)      tin can with rims, label all round
Colours are sRGB. `style` picks the layout in shop_labels.py.
"""

PX_PER_M = 2800          # label resolution in the atlas
ATLAS = 4096


def P(key, kind, size, bg, fg, accent, brand, name, sub="", weight="", **kw):
    d = dict(key=key, kind=kind, size=size, bg=bg, fg=fg, accent=accent, brand=brand, name=name, sub=sub,
             weight=weight)
    d.update(kw)
    return d


W, K, R, G, B, Y = (.95, .94, .9), (.08, .08, .08), (.72, .1, .08), (.12, .42, .18), (.12, .22, .55), (.95, .78, .12)
GOODS = [
    # ---- paper bags and dry goods (bottom shelf)
    P("maka", "bag", (.11, .17, .07), W, B, R, "ZŁOTY KŁOS", "Mąka pszenna", "typ 450", "1 kg", style="bag"),
    P("cukier", "bag", (.11, .17, .07), W, R, B, "CUKROWNIA", "Cukier biały", "kryształ", "1 kg", style="bag"),
    P("kasza", "bag", (.10, .15, .06), (.92, .86, .62), (.35, .2, .05), G, "ZAGRODA", "Kasza jęczmienna", "perłowa", "1 kg", style="bag"),
    P("sol", "box", (.08, .13, .05), (.92, .95, .98), B, B, "SALINA", "Sól kuchenna", "jodowana", "1 kg", style="band"),
    P("makaron", "box", (.09, .2, .05), Y, R, B, "MAZUREK", "Makaron nitki", "4-jajeczny", "250 g", style="window"),
    P("ryz", "box", (.10, .18, .05), (.95, .95, .92), G, Y, "ZAGRODA", "Ryż długi", "", "500 g", style="band"),
    # ---- cartons (second shelf)
    P("herbata", "box", (.08, .13, .06), R, Y, Y, "CEJLON", "Herbata", "liściasta", "100 g", style="frame"),
    P("kawa", "box", (.10, .16, .06), (.3, .18, .08), Y, (.85, .5, .1), "KŁOSOWA", "Kawa zbożowa", "naturalna", "500 g", style="frame"),
    P("kakao", "box", (.07, .11, .05), (.42, .22, .1), W, (.85, .6, .3), "DOMOWE", "Kakao", "naturalne", "80 g", style="circle"),
    P("platki", "box", (.16, .24, .06), (.92, .82, .45), (.45, .2, .05), R, "RANEK", "Płatki owsiane", "górskie", "500 g", style="circle"),
    P("herbatniki", "box", (.18, .06, .08), (.95, .88, .55), R, (.55, .3, .1), "BURSZTYN", "Herbatniki", "maślane", "200 g", style="band"),
    P("zapalki", "box", (.05, .035, .015), (.9, .85, .3), K, R, "OGNIK", "Zapałki", "", "", style="band"),
    P("budyn", "packet", (.09, .12, .015), Y, R, B, "SMAK DOLINY", "Budyń", "waniliowy", "40 g", style="circle"),
    P("kisiel", "packet", (.09, .12, .015), (.7, .08, .2), W, Y, "SMAK DOLINY", "Kisiel", "wiśniowy", "38 g", style="circle"),
    P("drozdze", "packet", (.06, .045, .025), (.95, .9, .7), G, R, "ROLNIK", "Drożdże", "", "100 g", style="band"),
    # ---- jars and tins (eye level)
    P("majonez", "jar", (.045, .11), W, B, Y, "POD LIPĄ", "Majonez", "stołowy", "310 ml", band=(.25, .72), lid=(.10, .22, .62), body=(.93, .91, .82), style="wrap"),
    P("ogorki", "jar", (.05, .17), (.92, .88, .55), G, R, "ZAGRODA", "Ogórki", "konserwowe", "900 ml", band=(.25, .68), lid=(.75, .58, .2), body=(.30, .38, .10), style="wrap"),
    P("dzem", "jar", (.04, .1), (.95, .9, .8), R, G, "SAD BABCI", "Dżem", "truskawkowy", "280 g", band=(.2, .7), lid=(.75, .1, .08), body=(.45, .04, .08), style="wrap"),
    P("miod", "jar", (.042, .11), Y, (.4, .2, .02), K, "PASIEKA", "Miód", "wielokwiatowy", "400 g", band=(.2, .7), lid=(.75, .58, .2), body=(.75, .45, .05), style="wrap"),
    P("koncentrat", "can", (.03, .05), R, W, G, "POMIDOREK", "Koncentrat", "pomidorowy 30%", "70 g", style="wrap"),
    P("groszek", "can", (.037, .11), G, W, Y, "ZAGRODA", "Groszek", "konserwowy", "400 g", style="wrap"),
    P("turystyczna", "can", (.037, .1), Y, R, K, "RZEŹNIA GS", "Konserwa", "turystyczna", "300 g", style="wrap"),
    P("paprykarz", "can", (.042, .045), (.9, .45, .1), W, K, "BAŁTYK", "Paprykarz", "z ryżem", "300 g", style="wrap"),
    P("sledzie", "can", (.045, .035), B, W, R, "BAŁTYK", "Śledzie", "w pomidorach", "170 g", style="wrap"),
    P("pasztet", "can", (.04, .04), (.85, .75, .55), (.45, .15, .05), R, "RZEŹNIA GS", "Pasztet", "drobiowy", "155 g", style="wrap"),
    # ---- bottles
    P("ocet", "bottle", (.032, .26), W, B, R, "OCTOWNIA", "Ocet", "spirytusowy 10%", "0,5 l", shape="tall", band=(.22, .5), glass=(.75, .82, .82), cap=(.75, .1, .08), style="wrap"),
    P("olej", "bottle", (.04, .30), (.95, .85, .2), G, R, "RZEPAK", "Olej rzepakowy", "rafinowany", "1 l", shape="oil", band=(.2, .48), glass=(.85, .66, .10), cap=(.1, .4, .15), style="wrap"),
    P("woda", "bottle", (.042, .30), (.75, .88, .95), B, (.2, .6, .85), "MOŚCISZANKA", "Woda mineralna", "lekko gazowana", "1,5 l", shape="pet", band=(.38, .6), glass=(.6, .75, .85), cap=(.12, .22, .6), style="wrap"),
    P("oranzada", "bottle", (.034, .27), (.95, .55, .1), W, R, "WYTWÓRNIA WÓD", "Oranżada", "pomarańczowa", "0,33 l", shape="beer", band=(.25, .5), glass=(.72, .8, .8), cap=(.8, .7, .3), style="wrap"),
    P("piwo", "bottle", (.033, .25), (.12, .3, .15), Y, R, "BROWAR MOŚCISKA", "Piwo jasne", "pełne", "0,5 l", shape="beer", band=(.22, .48), glass=(.28, .12, .04), cap=(.85, .7, .2), style="wrap"),
    P("wodka", "bottle", (.035, .29), W, R, K, "GORZELNIA GS", "Wódka czysta", "40%", "0,5 l", shape="vodka", band=(.18, .5), glass=(.78, .84, .84), cap=(.85, .1, .08), style="wrap"),
    P("wino", "bottle", (.036, .30), (.4, .1, .3), W, Y, "WINIARNIA", "Wino owocowe", "aroniowe", "0,7 l", shape="wine", band=(.2, .48), glass=(.08, .25, .10), cap=(.75, .65, .2), style="wrap"),
    P("syrop", "bottle", (.036, .24), (.75, .05, .15), W, G, "SAD BABCI", "Syrop", "malinowy", "0,4 l", shape="tall", band=(.22, .55), glass=(.45, .04, .08), cap=(.9, .9, .9), style="wrap"),
    # ---- household (grey shelf on the right)
    P("proszek", "box", (.2, .28, .07), (.15, .4, .85), W, R, "BIEL", "Proszek do prania", "do tkanin białych", "600 g", style="burst"),
    P("proszek2", "box", (.18, .25, .06), (.95, .5, .1), W, B, "PRALKA", "Proszek do prania", "kolor", "400 g", style="burst"),
    P("plyn", "box", (.09, .22, .05), (.95, .9, .2), G, G, "CYTRUS", "Płyn do naczyń", "cytrynowy", "500 ml", style="circle", cap=(.1, .45, .15)),
    P("mydlo", "box", (.09, .03, .06), (.85, .92, .85), G, (.5, .2, .5), "KONWALIA", "Mydło", "toaletowe", "100 g", style="band"),
    P("pasta", "box", (.18, .04, .04), W, B, R, "MIĘTUS", "Pasta do zębów", "miętowa", "75 ml", style="band"),
    P("szampon", "box", (.08, .2, .045), (.5, .2, .55), W, Y, "RUMIANEK", "Szampon", "ziołowy", "250 ml", style="circle", cap=(.9, .9, .9)),
    P("papier", "box", (.2, .12, .1), (.85, .85, .8), (.3, .3, .3), B, "SZARY", "Papier toaletowy", "4 rolki", "", style="band"),
    P("swiece", "box", (.12, .05, .05), W, R, Y, "OGNIK", "Świece", "domowe", "6 szt.", style="band"),
    # ---- sweets in the glass case and on the stand
    P("czekolada", "box", (.16, .075, .012), (.35, .15, .55), W, Y, "BURSZTYN", "Czekolada", "mleczna", "100 g", style="band"),
    P("czekolada2", "box", (.16, .075, .012), (.1, .3, .65), W, R, "BURSZTYN", "Czekolada", "gorzka", "100 g", style="band"),
    P("wafelki", "box", (.12, .05, .03), (.85, .15, .1), Y, W, "WAFEL", "Wafelki", "kakaowe", "50 g", style="band"),
    P("krowki", "box", (.12, .09, .05), (.95, .85, .6), (.5, .25, .05), R, "MLECZARNIA", "Krówki", "ciągnące", "250 g", style="circle"),
    P("landrynki", "box", (.1, .1, .03), (.9, .3, .45), W, Y, "CUKIERNIA", "Landrynki", "owocowe", "150 g", style="circle"),
    # ---- fridge, freezer, crates
    P("lody", "box", (.16, .11, .07), (.6, .8, .95), (.6, .15, .3), Y, "MROŹNIA GS", "Lody", "śmietankowe", "1 l", style="band"),
    P("lody2", "box", (.16, .11, .07), (.95, .8, .85), (.45, .2, .1), B, "MROŹNIA GS", "Lody", "kakaowe", "1 l", style="band"),
    P("cukier_worek", "box", (.6, .2, .44), (.9, .88, .82), K, R, "CUKROWNIA", "CUKIER", "biały kryształ", "50 kg", style="sack"),
    P("zgrzewka", "box", (.4, .32, .54), (.75, .88, .95), B, (.2, .6, .85), "MOŚCISZANKA", "Woda mineralna", "6 x 1,5 l", "", style="band"),
]
# Local fruit wines. Key, name, flavour, paper, ink, fruit, glass, height, price.
WINES = [
    ("patyk", "PATYKIEM", "pisane", Y, K, R, (.13,.21,.06), .302, "2,99"),
    ("alpaga", "ALPAGA", "wiśniowa", (.48,.025,.08), W, (.88,.13,.18), (.19,.055,.04), .28, "3,50"),
    ("soltys", "SOŁTYS", "jabłkowe", (.92,.83,.57), G, (.55,.75,.09), (.2,.29,.07), .31, "4,25"),
    ("row", "MOCNY RÓW", "porzeczkowe", (.14,.06,.24), Y, (.46,.23,.55), (.09,.04,.11), .285, "4,90"),
    ("mgla", "MGŁA", "z Mościsk", (.06,.26,.33), W, (.86,.53,.08), (.06,.18,.13), .305, "3,50"),
]
for key, name, sub, bg, fg, fruit, glass, height, price in WINES:
    GOODS.append(P(key, "bottle", (.037, height), bg, fg, fruit, "WINIARNIA MOŚCISKA",
                   name, sub, "0,7 l   •   13% vol.", shape="wine", band=(.155,.535),
                   glass=glass, cap=bg, style="fruit", price=price))
BY_KEY = {g["key"]: g for g in GOODS}

# handwritten price tags clipped to the shelf edges
PRICES = ["1,20", "2,40", "3,50", "0,90", "4,90", "6,80", "12,50", "2,10", "5,60", "1,85", "3,15", "7,99",
          "9,40", "0,60", "15,90", "2,99", "4,25", "8,30"]
TAG_SIZE = (.045, .03)

# extra printed things: notices and a poster (w, h)
PRINTS = {
    "plakat": (.42, .6),
    "cennik": (.3, .42),
    "zakaz": (.3, .2),
    "kalendarz": (.42, .6),
}


def label_px(g):
    """Printed area of a product's label in pixels (w, h)."""
    k, s = g["kind"], g["size"]
    if k in ("box", "bag", "packet"):
        w, h = s[0], s[1]
    else:
        import math
        b = g.get("band", (0, 1))
        w, h = 2 * math.pi * s[0], s[1] * (b[1] - b[0])
    return max(48, round(w * PX_PER_M)), max(32, round(h * PX_PER_M))
