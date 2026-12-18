"""Draws every printed label of GS shop no. 22 into one atlas with a Workbench render (no downloads).

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python shop_labels.py

Writes godot/shop/tex/labels.png (4096 x 4096) and shop_labels.json: key -> [u0, v0, u1, v1] in
Blender UV space (v up). Keys are the product keys of shop_goods.py, "tag:<price>" for the shelf
price tags and the names in shop_goods.PRINTS. Labels are flat shapes and text set in Windows fonts.
"""
import bpy, json, math, os, sys, random, zlib

ROOT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ROOT)
import shop_goods as SG

A = SG.ATLAS
FONTS_DIR = "C:/Windows/Fonts/"
FONT_FILES = {"sans": "arialbd.ttf", "narrow": "ARIALNB.TTF", "impact": "impact.ttf", "serif": "georgiab.ttf",
              "times": "timesbd.ttf", "round": "tahomabd.ttf", "serif2": "georgia.ttf",
              "hand": "segoepr.ttf", "plain": "arial.ttf", "bahn": "bahnschrift.ttf", "tahoma": "tahomabd.ttf"}
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
FONTS = {k: bpy.data.fonts.load(FONTS_DIR + f) for k, f in FONT_FILES.items() if os.path.exists(FONTS_DIR + f)}
MATS = {}
Z = [0.0]


def lin(c):
    return tuple((x / 12.92) if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)


def mat(c):
    key = tuple(round(x, 3) for x in c)
    if key not in MATS:
        m = bpy.data.materials.new("c%d" % len(MATS))
        m.diffuse_color = (*lin(key), 1)
        MATS[key] = m
    return MATS[key]


def z():
    Z[0] += .01
    return Z[0]


def mesh(verts, faces, c):
    me = bpy.data.meshes.new("m")
    me.from_pydata(verts, [], faces)
    me.materials.append(mat(c))
    ob = bpy.data.objects.new("m", me)
    scene.collection.objects.link(ob)
    return ob


def rect(x, y, w, h, c):
    zz = z()
    return mesh([(x, y, zz), (x + w, y, zz), (x + w, y + h, zz), (x, y + h, zz)], [(0, 1, 2, 3)], c)


def frame(x, y, w, h, t, c):
    rect(x, y, w, t, c)
    rect(x, y + h - t, w, t, c)
    rect(x, y, t, h, c)
    rect(x + w - t, y, t, h, c)


def ellipse(cx, cy, rx, ry, c, n=64):
    zz = z()
    v = [(cx, cy, zz)] + [(cx + rx * math.cos(2 * math.pi * k / n), cy + ry * math.sin(2 * math.pi * k / n), zz) for k in range(n)]
    return mesh(v, [(0, k + 1, (k + 1) % n + 1) for k in range(n)], c)


def star(cx, cy, r0, r1, spikes, c):
    zz = z()
    n = spikes * 2
    v = [(cx, cy, zz)] + [(cx + (r1 if k % 2 == 0 else r0) * math.cos(math.pi * k / spikes + .2),
                           cy + (r1 if k % 2 == 0 else r0) * math.sin(math.pi * k / spikes + .2), zz) for k in range(n)]
    return mesh(v, [(0, k + 1, (k + 1) % n + 1) for k in range(n)], c)


def text(s, cx, cy, maxw, maxh, c, font="sans", align="CENTER", rot=0.0):
    """Text fitted into maxw x maxh, centred on (cx, cy) (left edge at cx for align LEFT)."""
    if not s:
        return
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = s
    cu.font = FONTS.get(font, FONTS["sans"])
    cu.align_x, cu.align_y = align, "CENTER"
    cu.size = 100
    ob = bpy.data.objects.new("t", cu)
    cu.materials.append(mat(c))
    scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    dw, dh = ob.dimensions.x, ob.dimensions.y
    k = min(maxw / max(dw, 1e-3), maxh / max(dh, 1e-3))
    ob.scale = (k, k, 1)
    ob.location = (cx, cy, z())
    ob.rotation_euler.z = rot
    return ob


def fine_print(x, y, w, h, c, rows, seed):
    """Lines of tiny 'ingredients' text as grey bars."""
    r = random.Random(seed)
    for i in range(rows):
        yy = y + h - (i + 1) * h / (rows + .5)
        rect(x, yy, w * r.uniform(.55, 1.0), max(1.5, h / rows * .38), c)


def mix(a, b, t):
    return tuple(x * (1 - t) + y * t for x, y in zip(a, b))


# ---------------------------------------------------------------- label styles
def lab_box(g, x, y, w, h):
    st, bg, fg, ac = g["style"], g["bg"], g["fg"], g["accent"]
    seed = zlib.crc32(g["key"].encode())
    r = random.Random(seed)
    fonts = ["sans", "impact", "serif", "times", "serif2", "narrow", "bahn", "tahoma"]
    f_name = fonts[seed % len(fonts)]
    f_brand = fonts[(seed // 7) % len(fonts)]
    rect(x, y, w, h, bg)
    tall = h > w * 1.15
    if st == "band":
        rect(x, y + h * .74, w, h * .26, ac)
        text(g["brand"], x + w / 2, y + h * .87, w * .86, h * .16, bg if sum(ac) < 1.6 else fg, f_brand)
        text(g["name"], x + w / 2, y + h * .52, w * .9, h * .26, fg, f_name)
        text(g["sub"], x + w / 2, y + h * .3, w * .8, h * .11, mix(fg, bg, .25), "plain")
        rect(x, y + h * .05, w, h * .025, ac)
        text(g["weight"], x + w * .92, y + h * .14, w * .4, h * .1, fg, "sans", "RIGHT")
    elif st == "frame":
        frame(x + w * .06, y + h * .05, w * .88, h * .9, max(2, w * .025), ac)
        frame(x + w * .09, y + h * .07, w * .82, h * .86, max(1, w * .008), ac)
        text(g["brand"], x + w / 2, y + h * .8, w * .7, h * .1, ac, f_brand)
        ellipse(x + w / 2, y + h * .55, w * .3, h * .12, ac)
        text(g["name"][:1], x + w / 2, y + h * .55, w * .3, h * .16, bg, "serif")
        text(g["name"], x + w / 2, y + h * .33, w * .76, h * .12, fg, f_name)
        text(g["sub"], x + w / 2, y + h * .22, w * .6, h * .07, fg, "plain")
        text(g["weight"], x + w / 2, y + h * .13, w * .4, h * .06, fg, "sans")
    elif st in ("circle", "burst"):
        if st == "burst":
            for i in range(5):
                rect(x, y + h * (.1 + i * .12), w, h * .05, mix(bg, (1, 1, 1), .18))
            star(x + w * .7, y + h * .68, w * .16, w * .28, 14, ac)
            text(g["weight"], x + w * .7, y + h * .68, w * .3, h * .1, (1, 1, 1), "impact")
        else:
            ellipse(x + w * .5, y + h * .6, w * .36, w * .36 if tall else h * .26, ac)
            ellipse(x + w * .5, y + h * .6, w * .28, w * .28 if tall else h * .2, mix(ac, (1, 1, 1), .35))
            text(g["sub"], x + w * .5, y + h * .6, w * .46, h * .12, fg if sum(ac) > 1.6 else bg, "round")
        text(g["brand"], x + w / 2, y + h * .92, w * .8, h * .08, fg, f_brand)
        text(g["name"], x + w / 2, y + h * .26, w * .9, h * .18, fg if st == "circle" else (1, 1, 1), f_name)
        if st == "burst":
            text(g["sub"], x + w / 2, y + h * .1, w * .8, h * .07, (1, 1, 1), "plain")
        else:
            text(g["weight"], x + w * .5, y + h * .08, w * .5, h * .07, fg, "sans")
    elif st == "window":
        rect(x, y + h * .78, w, h * .22, ac)
        text(g["brand"], x + w / 2, y + h * .89, w * .8, h * .13, (1, 1, 1), f_brand)
        ellipse(x + w / 2, y + h * .48, w * .36, h * .2, (.9, .82, .55))
        for i in range(9):
            rect(x + w * .17, y + h * (.32 + i * .035), w * .66, h * .008, (.82, .7, .4))
        text(g["name"], x + w / 2, y + h * .17, w * .9, h * .1, fg, f_name)
        text(g["weight"], x + w * .5, y + h * .06, w * .4, h * .05, fg)
    elif st == "bag":
        for i in range(3):                                    # ears of grain
            cx = x + w * (.3 + i * .2)
            for k in range(5):
                ellipse(cx + (k % 2 - .5) * w * .05, y + h * (.55 + k * .045), w * .03, h * .025, ac)
            rect(cx - 1, y + h * .45, 2, h * .12, ac)
        text(g["brand"], x + w / 2, y + h * .9, w * .86, h * .09, ac, f_brand)
        text(g["name"], x + w / 2, y + h * .36, w * .9, h * .14, fg, f_name)
        text(g["sub"], x + w / 2, y + h * .26, w * .5, h * .06, fg, "plain")
        text(g["weight"], x + w / 2, y + h * .12, w * .6, h * .12, fg, "impact")
        fine_print(x + w * .08, y + h * .02, w * .84, h * .04, mix(fg, bg, .5), 2, seed)
    elif st == "sack":
        rect(x + w * .05, y + h * .1, w * .9, h * .8, mix(bg, (.6, .5, .35), .15))
        text(g["name"], x + w / 2, y + h * .58, w * .8, h * .38, fg, "impact")
        text(g["sub"] + "   " + g["weight"], x + w / 2, y + h * .25, w * .8, h * .14, ac, "narrow")
        text(g["brand"], x + w / 2, y + h * .93, w * .3, h * .06, fg, "narrow")


def fruit_label(g, x, y, w, h):
    bg, ink, fruit = g["bg"], g["fg"], g["accent"]
    cx = x + w * .5
    gold = (.94,.73,.32)
    rect(x, y+h*.945, w, h*.045, fruit)
    rect(x, y+h*.01, w, h*.045, fruit)
    frame(x+w*.33, y+h*.055, w*.34, h*.89, 3, gold)
    text(g["brand"], cx, y+h*.87, w*.27, h*.05, ink, "narrow")
    # Fruit vignette with a printed shadow, highlights and two leaves.
    ellipse(cx, y+h*.68, h*.195, h*.113, gold)
    ellipse(cx, y+h*.68, h*.18, h*.103, (1,.94,.75))
    for dx, dy, r in [(-.06,.68,.069),(.055,.676,.076),(0,.64,.06)]:
        a,b = cx+h*dx, y+h*dy
        ellipse(a,b,h*r,h*r,mix(fruit,(0,0,0),.48))
        ellipse(a,b+2,h*r*.91,h*r*.88,fruit)
        ellipse(a-h*r*.32,b+h*r*.43,h*r*.19,h*r*.125,(1,.9,.74))
    for d in (-1,1):
        ellipse(cx+d*h*.042,y+h*.762,h*.047,h*.017,(.16,.39,.07))
    text(g["name"],cx,y+h*.475,w*.3,h*.135,ink,"impact" if g["key"] in ("patyk","row") else "serif", rot=.045)
    text(g["sub"],cx,y+h*.34,w*.26,h*.09,ink,"hand",rot=.07)
    rect(cx-w*.16,y+h*.175,w*.32,h*.096,ink)
    text("WINO OWOCOWE",cx,y+h*.223,w*.28,h*.06,bg,"narrow")
    text(g["weight"],cx,y+h*.115,w*.24,h*.055,ink)
    text("ZAWIERA SIARCZYNY",x+w*.165,y+h*.72,w*.22,h*.07,ink)
    fine_print(x+w*.056,y+h*.29,w*.215,h*.35,ink,8,19)
    for i in range(46):
        rect(x+w*.74+i*2.7,y+h*.32,1+(i*i%5)//2,h*.28,ink)


def lab_wrap(g, x, y, w, h):
    """All-round label of a bottle, jar or can; the front panel is the middle of the strip."""
    bg, fg, ac = g["bg"], g["fg"], g["accent"]
    seed = zlib.crc32(g["key"].encode())
    fonts = ["sans", "impact", "serif", "times", "serif2", "narrow", "bahn", "tahoma"]
    f_name = fonts[seed % len(fonts)]
    rect(x, y, w, h, bg)
    if g.get("style") == "fruit":
        fruit_label(g, x, y, w, h)
        return
    rect(x, y + h * .86, w, h * .08, ac)
    rect(x, y + h * .06, w, h * .05, ac)
    pw = min(w * .45, h * 1.5)
    px = x + w / 2 - pw / 2
    rect(px, y + h * .14, pw, h * .7, mix(bg, (1, 1, 1), .25))
    frame(px, y + h * .14, pw, h * .7, max(1, h * .015), ac)
    text(g["brand"], x + w / 2, y + h * .74, pw * .84, h * .13, ac if sum(ac) < 2.2 else fg, "sans")
    text(g["name"], x + w / 2, y + h * .5, pw * .9, h * .26, fg, f_name)
    text(g["sub"], x + w / 2, y + h * .31, pw * .8, h * .11, mix(fg, bg, .2), "plain")
    text(g["weight"], x + w / 2, y + h * .19, pw * .5, h * .08, fg, "sans")
    for side in (-1, 1):                                       # back of the label: ingredients and a code
        cx = x + w / 2 + side * w * .3
        text(g["name"], cx, y + h * .7, w * .18, h * .12, fg, f_name)
        fine_print(cx - w * .09, y + h * .2, w * .18, h * .4, mix(fg, bg, .45), 6, seed + side)
    bx = x + w * .9
    for i in range(18):                                         # bar code
        bw = 1 + (seed >> i) % 3
        rect(bx + i * 2.6, y + h * .2, bw, h * .22, (.05, .05, .05))


def lab_tag(price, x, y, w, h):
    rect(x, y, w, h, (.97, .96, .92))
    rect(x, y + h * .78, w, h * .22, (.8, .12, .1))
    text("CENA", x + w * .5, y + h * .89, w * .5, h * .16, (1, 1, 1), "sans")
    text(price + " zł", x + w * .5, y + h * .4, w * .88, h * .5, (.1, .15, .55), "hand")


def lab_print(name, x, y, w, h):
    if name == "plakat":
        rect(x, y, w, h, (.93, .9, .8))
        rect(x, y + h * .72, w, h * .28, (.7, .12, .08))
        text("ŚWIEŻE", x + w / 2, y + h * .9, w * .8, h * .1, (1, .95, .8), "impact")
        text("PIECZYWO", x + w / 2, y + h * .79, w * .85, h * .1, (1, .95, .8), "impact")
        for i in range(3):
            ellipse(x + w * (.28 + i * .22), y + h * .5, w * .12, h * .07, (.62, .38, .14))
            ellipse(x + w * (.28 + i * .22), y + h * .52, w * .09, h * .04, (.78, .52, .22))
        text("codziennie od 6:00", x + w / 2, y + h * .3, w * .8, h * .07, (.2, .15, .1), "serif2")
        text("GS „SAMOPOMOC CHŁOPSKA”", x + w / 2, y + h * .12, w * .85, h * .05, (.2, .15, .1), "narrow")
    elif name == "cennik":
        rect(x, y, w, h, (.96, .95, .9))
        text("CENNIK", x + w / 2, y + h * .92, w * .6, h * .08, (.1, .1, .1), "sans")
        r = random.Random(7)
        items = ["Chleb zwykły", "Bułka", "Mleko 1 l", "Masło", "Jajka 10 szt.", "Cukier 1 kg", "Mąka 1 kg",
                 "Kiełbasa zwycz.", "Ser żółty", "Piwo jasne", "Oranżada", "Zapałki"]
        for i, it in enumerate(items):
            yy = y + h * (.82 - i * .065)
            text(it, x + w * .08, yy, w * .5, h * .04, (.1, .1, .3), "hand", "LEFT")
            text(r.choice(SG.PRICES), x + w * .86, yy, w * .2, h * .04, (.1, .1, .3), "hand", "RIGHT")
            rect(x + w * .06, yy - h * .025, w * .88, 1.5, (.6, .6, .6))
    elif name == "zakaz":
        rect(x, y, w, h, (.97, .97, .95))
        ellipse(x + w * .17, y + h / 2, h * .32, h * .32, (.8, .1, .08))
        ellipse(x + w * .17, y + h / 2, h * .25, h * .25, (.97, .97, .95))
        text("PSA", x + w * .17, y + h / 2, h * .36, h * .18, (.1, .1, .1), "sans")
        rect(x + w * .17 - h * .27, y + h / 2 - h * .03, h * .54, h * .06, (.8, .1, .08))
        text("ZAKAZ WPROWADZANIA", x + w * .66, y + h * .6, w * .58, h * .14, (.1, .1, .1), "narrow")
        text("ZWIERZĄT", x + w * .66, y + h * .38, w * .5, h * .16, (.8, .1, .08), "impact")
    elif name == "kalendarz":
        rect(x, y, w, h, (.97, .97, .95))
        rect(x + w * .05, y + h * .5, w * .9, h * .45, (.45, .6, .75))           # winter landscape
        ellipse(x + w * .5, y + h * .5, w * .55, h * .12, (.92, .94, .96))
        for i in range(5):
            cx = x + w * (.15 + i * .17)
            zz = z()
            mesh([(cx - w * .05, y + h * .55, zz), (cx + w * .05, y + h * .55, zz), (cx, y + h * .72, zz)], [(0, 1, 2)], (.12, .3, .18))
        text("GRUDZIEŃ", x + w / 2, y + h * .44, w * .5, h * .05, (.75, .1, .08), "sans")
        for r_ in range(5):
            for c_ in range(7):
                d = r_ * 7 + c_ - 1
                if 1 <= d <= 31:
                    colr = (.75, .1, .08) if c_ == 6 else (.15, .15, .15)
                    text(str(d), x + w * (.12 + c_ * .127), y + h * (.36 - r_ * .065), w * .07, h * .035, colr, "plain")
        text("GS SAMOPOMOC CHŁOPSKA", x + w / 2, y + h * .03, w * .7, h * .025, (.3, .3, .3), "plain")


# ---------------------------------------------------------------- pack and draw
items = []
for g in SG.GOODS:
    items.append((g["key"], *SG.label_px(g), "goods", g))
for p in SG.PRICES:
    items.append(("tag:" + p, round(SG.TAG_SIZE[0] * SG.PX_PER_M * 2), round(SG.TAG_SIZE[1] * SG.PX_PER_M * 2), "tag", p))
for name, (w, h) in SG.PRINTS.items():
    items.append((name, round(w * 1500), round(h * 1500), "print", name))
items.sort(key=lambda t: -t[2])
PAD = 8
x = y = PAD
row_h = 0
rects = {}
for key, w, h, kind, data in items:
    if x + w + PAD > A:
        x, y = PAD, y + row_h + PAD
        row_h = 0
    if y + h + PAD > A:
        raise SystemExit("atlas full at " + key)
    rects[key] = (x, y, w, h, kind, data)
    x += w + PAD
    row_h = max(row_h, h)
print("atlas used up to row y =", y + row_h, "of", A)

uv = {}
for key, (x, y, w, h, kind, data) in rects.items():
    if kind == "goods":
        (lab_wrap if data["kind"] in ("bottle", "jar", "can") else lab_box)(data, x, y, w, h)
    elif kind == "tag":
        lab_tag(data, x, y, w, h)
    else:
        lab_print(data, x, y, w, h)
    uv[key] = [x / A, y / A, (x + w) / A, (y + h) / A]

# ---------------------------------------------------------------- render
world = bpy.data.worlds.new("W")
scene.world = world
world.color = (.5, .5, .5)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = A
cam.location = (A / 2, A / 2, 500)
cam.data.clip_end = 1000
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "FLAT"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_object_outline = False
scene.display.render_aa = "16"
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = scene.render.resolution_y = A
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
out = os.path.join(ROOT, "godot", "shop", "tex", "labels.png")
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
if not os.path.exists(out + ".import"):
    with open(out + ".import", "w", newline="\n") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\n'
            'compress/high_quality=true\ncompress/normal_map=2\nmipmaps/generate=true\n')
with open(os.path.join(ROOT, "shop_labels.json"), "w", encoding="utf-8") as f:
    json.dump(uv, f, ensure_ascii=False, indent=0)
print("labels:", len(uv), "->", out)
