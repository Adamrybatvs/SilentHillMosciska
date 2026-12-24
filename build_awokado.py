"""Build Pan Awokado, the gym lad who walks the village in the fog and at night with a stick. Run:
    blender -b --factory-startup -P build_awokado.py [-- --render <dir>]

Writes godot/characters/awokado/patrol.glb - the man on the same pivot empties as Marian (Torso, Head,
                                             shoulder_l/r, elbow_l/r, hip, knee, foot), the head mesh Mouth
                                             with the shape key Speak, and Stick: a rake handle with a phone
godot/characters/awokado/patrol.gd moves it.

The face is invented (no photograph is used). Washed-out grey-green hoodie with the hood up, dark
tracksuit trousers with a side stripe, worn trainers. Cloth has generated knit and twill textures;
fading, mud and the shade inside the hood are painted into vertex colours. Built facing -Y and turned round at the end, so
that in Godot he faces -Z. The helpers come from build_marian.py.
"""
import os

_here = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(_here, "build_marian.py"), encoding="utf-8") as f:
    _src = f.read().split("# ==================================================================== the man")[0]
exec(compile(_src, "build_marian_helpers", "exec"), globals())
OUT = os.path.join(ROOT, "godot", "characters", "awokado")

SHOULDER = (.235, 0, .442)                       # in Torso, x mirrored
ELBOW = (.03, .004, -.285)                       # in shoulder, x mirrored
GRIP = -.362                                     # fist centre below the elbow
HEAD_AT = (0, -.02, .6)                          # in Torso

# z, half width, centre y, half depth of the bare head
HEAD = [(-.014, .022, -.030, .040), (-.006, .037, -.024, .056), (.006, .050, -.020, .066),
        (.026, .062, -.014, .075), (.050, .072, -.009, .081), (.076, .078, -.004, .087),
        (.100, .079, .000, .091), (.124, .075, .002, .093), (.146, .078, .002, .098),
        (.170, .078, .003, .098), (.192, .073, .005, .093), (.212, .061, .007, .081),
        (.228, .044, .009, .060), (.237, .026, .009, .036), (.242, .004, .009, .006)]
Z0, TOP = HEAD[0][0], HEAD[-1][0]
EYE_Z, NOSE_Z, MOUTH_Z, EYE_X = .122, .081, .048, .031


def rings(parent, material, loops, closed=True, caps=(False, False)):
    """Join equal-length loops of points; no doubled seam, so smooth shading stays unbroken."""
    n = len(loops[0])
    vs = [Vector(p) for loop in loops for p in loop]
    fs = []
    for j in range(1, len(loops)):
        for i in range(n if closed else n - 1):
            a, b = (j - 1) * n + i, (j - 1) * n + (i + 1) % n
            fs.append((a, b, b + n, a + n))
    if caps[0]:
        fs.append(tuple(range(n - 1, -1, -1)))
    if caps[1]:
        fs.append(tuple(range(len(vs) - n, len(vs))))
    surface(parent, material, vs, fs)


def fade(a):
    a = min(1., max(0., a))
    return a * a * (3 - 2 * a)


def creases(seed, count, z0, z1, amp):
    amp *= 1.3
    """A few slanting folds, each only part of the way round; returns depth(t, z)."""
    r = random.Random(seed)
    folds = [(z0 + (z1 - z0) * (k + r.uniform(.1, .9)) / count, r.uniform(-pi, pi), r.uniform(-.022, .022),
              r.uniform(.6, 1.6), r.uniform(.0075, .0115), amp * r.uniform(.55, 1.0)) for k in range(count)]

    def depth(t, z):
        total = 0
        for zc, tc, tilt, span, width, a in folds:
            d = math.remainder(t - tc, 2 * pi)
            q = (z - zc - tilt * sin(d)) / width
            total += a * exp(-(d / span) ** 2 - q * q) * (1 - 1.1 * q)         # sharper under the ridge
        return total
    return depth


WAIST = creases(11, 7, -.085, .045, .0062)
BODY = creases(12, 4, .06, .30, .0028)
FOLDS = {}                                  # mesh part -> its creases, for painting their shade


# ---------------------------------------------------------------- head
def smooth_head_rows():
    """HEAD on a fine grid with the corners between its rows rounded off, so the outline is not faceted."""
    zs = np.linspace(Z0, TOP, 240)
    kernel = np.hanning(25)
    kernel /= kernel.sum()
    cols = []
    for k in (1, 2, 3):
        c = np.interp(zs, [r[0] for r in HEAD], [r[k] for r in HEAD])
        soft = np.convolve(np.pad(c, 12, mode="reflect", reflect_type="odd"), kernel, "valid")
        f = np.clip((TOP - zs) / .012, 0, 1)                          # keep the closed crown
        cols.append(soft * f + c * (1 - f))
    return zs, cols


HEAD_Z, HEAD_COLS = smooth_head_rows()


def dims(z):
    return [float(np.interp(z, HEAD_Z, c)) for c in HEAD_COLS]


def face_pt(t, z):
    w, yc, d = dims(z)
    x, y = w * sin(t), yc - d * cos(t)

    def bump(xc, zc, a, h):
        return exp(-((abs(x) - xc) / a) ** 2 - ((z - zc) / h) ** 2)
    if cos(t) > 0:
        y -= .016 * sin(t) ** 2 * cos(t) * fade((.21 - z) / .05)
        y += cos(t) * (
            .0085 * bump(EYE_X, EYE_Z, .017, .011)                     # eye sockets
            - .0035 * bump(.028, EYE_Z + .019, .026, .008)             # brow
            - .011 * bump(0, .105, .008, .024)                         # nose bridge
            - .019 * bump(0, NOSE_Z, .0105, .010)                      # tip
            - .007 * bump(.012, NOSE_Z - .002, .006, .006)
            - .005 * bump(.046, .082, .022, .020)                      # cheeks
            - .005 * bump(0, .050, .024, .014)                         # muzzle
            + .0022 * bump(0, .031, .019, .005)
            - .008 * bump(0, .012, .026, .014)                         # chin
        )
    return Vector((x, y, z))


def build_head(head):
    """One grid split along the lip line, so that Speak can drop the jaw. Returns the jaw motion."""
    n = 128
    lower = np.linspace(Z0, MOUTH_Z, 33)
    upper = np.linspace(MOUTH_Z, TOP, 76)
    seam = len(lower)
    vs, motion, raw, faces = [], [], [], {"Skin": [], "Lips": [], "Dark": []}
    for j, z in enumerate([*lower, *upper]):
        for i in range(n + 1):
            q = 2 * i / n - 1
            t = pi * (.56 * q + .44 * q ** 3)
            x, y, h = face_pt(t, z)
            a = abs(x)
            dz = 0
            front = abs(t) < 1.4
            lip = max(0, 1 - (a / .025) ** 2) if front else 0
            if front:
                near = exp(-((z - MOUTH_Z) / .010) ** 2)
                h += .0050 * min(1.3, a / .025) ** 2 * near * exp(-(x / .034) ** 4)        # a ready smile
                y -= .0022 * lip * exp(-((z - MOUTH_Z - .0035) / .0035) ** 2)
                y -= .0026 * lip * exp(-((z - MOUTH_Z + .0045) / .0040) ** 2)
                y += .0035 * lip * exp(-((z - MOUTH_Z) / .0012) ** 2)
                # the rows close up towards the corners, so the lips end in a clean taper
                h -= (z - MOUTH_Z) * .8 * min(1, a / .024) ** 2 * exp(-((z - MOUTH_Z) / .012) ** 2 - (a / .032) ** 8)
                if z == MOUTH_Z:
                    h += (.00015 if j >= seam else -.00015) * lip
                if j < seam:
                    chin = .008 * exp(-(x / .034) ** 2 - ((z - .018) / .025) ** 2)
                    dz = -chin - (.011 * lip - chin) * exp(-((z - MOUTH_Z) / .016) ** 2)
                else:
                    dz = .0018 * lip * near
            vs.append(Vector((x, y, h)))
            motion.append(dz)
            raw.append(z)
            if i and j:
                k = len(vs) - 1
                face = (k - n - 2, k - n - 1, k, k - 1)
                xm = sum(vs[v].x for v in face) / 4
                zm = sum(raw[v] for v in face) / 4                    # rows, not the warped height
                if j == seam:
                    if abs(t) < .36:
                        faces["Dark"].append(face)
                elif abs(t) < 1 and abs(xm) < .0235 and -.0076 < zm - MOUTH_Z < .0062:
                    faces["Lips"].append(face)
                else:
                    faces["Skin"].append(face)
    faces["Skin"].append(tuple(range(n - 1, -1, -1)))
    # beyond the corners of the mouth the two halves share their vertices, or a crease shows
    weld = {}
    for i in range(n + 1):
        low, high = (seam - 1) * (n + 1) + i, seam * (n + 1) + i
        if (vs[low] - vs[high]).length < 1e-6 and abs(motion[low] - motion[high]) < 1e-4:
            weld[high] = low
    faces = {m: [tuple(weld.get(v, v) for v in f) for f in fs] for m, fs in faces.items()}
    faces = {m: [f for f in fs if len(set(f)) == len(f)] for m, fs in faces.items()}     # welded flat faces go
    group = groups.setdefault(head, ([], [], [], []))
    group[0].extend(vs)
    group[3].extend([(v.x, v.z) for v in vs])
    for material, fs in faces.items():
        group[1].extend(fs)
        group[2].extend([material] * len(fs))
    return motion


def hairline(t):
    a = abs(t)
    edge = .181 + .009 * fade((a - .35) / .5) - .012 * fade((a - .95) / .25)
    return edge - .10 * fade((a - 1.45) / .9) + .0006 * sin(9 * t)


def hair(p, n=128, m=18):
    """A close crop: a shell just above the skull, down to the hairline."""
    loops = []
    for j in range(m + 1):
        f = j / m
        loop = []
        for i in range(n):
            t = 2 * pi * i / n - pi
            low = hairline(t)
            z = low + (TOP - low) * sin(f * pi / 2)
            v = face_pt(t, z)
            out = (v - Vector((0, .003, .12))).normalized()
            thick = .0002 + .0046 * fade(f * 3.2) + .0005 * fade(f * 4) * sin(17 * t + 190 * z) * sin(29 * t - 310 * z)
            loop.append(v + out * thick)
        loops.append(loop)
    rings(p, "Dark", loops, caps=(False, True))


def front_y(x, z):
    w = dims(z)[0]
    return face_pt(asin(max(-.99, min(.99, x / w))), z).y


def features(p):
    """Eyes, lids and brows laid on the face."""
    for s in (-1, 1):
        y = front_y(s * EYE_X, EYE_Z)
        oval(p, "White", (s * EYE_X, y + .0022, EYE_Z), (.0112, .0055, .0054), 20)
        oval(p, "Dark", (s * (EYE_X - .0008), y - .0031, EYE_Z - .0002), (.0047, .0016, .0047), 14)
        lid = [(s * (EYE_X + dx), front_y(s * (EYE_X + dx), EYE_Z) - off, EYE_Z + dz) for dx, dz, off in
               [(-.0122, -.0004, .0004), (-.007, .0047, .0030), (.0, .0062, .0042), (.007, .0050, .0030), (.0125, .0006, .0004)]]
        cord(p, "Skin", lid, [.0012, .0021, .0024, .0021, .0012], 8)
        cord(p, "Dark", [(x, y_ - .0018, z - .0011) for x, y_, z in lid], [.0005, .0009, .0010, .0009, .0005], 6)
        low = [(s * (EYE_X + dx), front_y(s * (EYE_X + dx), EYE_Z) - off, EYE_Z + dz) for dx, dz, off in
               [(-.0115, -.0012, .0002), (.0, -.0062, .0022), (.012, -.0010, .0002)]]
        cord(p, "Skin", low, [.0009, .0016, .0009], 6)
        brow = [(s * x, front_y(s * x, z) - .0006, z) for x, z in [(.012, .1385), (.024, .1425), (.037, .1435), (.050, .1385)]]
        cord(p, "Dark", brow, [.0024, .0028, .0024, .0010], 8)
        oval(p, "Dark", (s * .0065, front_y(s * .0065, NOSE_Z - .008) + .0006, NOSE_Z - .0085), (.0030, .0030, .0016), 10)


def hood_loop(y, w, low, high, n=64, sag=0.0):
    """One ring of the hood, seen from the front: superellipse w wide, from low to high."""
    zc, h = (low + high) / 2, (high - low) / 2
    pts = []
    for i in range(n):
        a = 2 * pi * i / n                                             # 0 at the bottom
        sx, cz = sin(a), -cos(a)
        x = w * math.copysign(abs(sx) ** .86, sx)
        z = zc + h * math.copysign(abs(cz) ** .9, cz)
        fold = 1 + .022 * sin(7 * a + 60 * y) * sag
        pts.append((x * fold, y + .018 * max(0, -cz) ** 2 * (1 - sag), zc + (z - zc) * fold))
    return pts


def hood(p):
    # y, half width, bottom, top: from the rim round to the closed back
    shape = [(-.128, .100, -.046, .274, 0), (-.110, .112, -.058, .289, .4), (-.075, .122, -.070, .297, 1),
             (-.030, .127, -.082, .298, 1), (.020, .128, -.086, .290, 1), (.065, .122, -.084, .272, 1),
             (.102, .106, -.078, .242, 1), (.128, .078, -.062, .200, .6), (.141, .046, -.030, .148, .2),
             (.146, .012, .040, .070, 0)]
    # reversed order of the loop keeps the outside facing out
    rings(p, "Hoodie", [hood_loop(y, w, a, b, sag=s)[::-1] for y, w, a, b, s in shape][::-1], caps=(True, False))
    lining = [(y + .001 if y < 0 else y - .008, w - .008, a + .008, b - .008, s) for y, w, a, b, s in shape]
    rings(p, "Rib", [hood_loop(y, w, a, b, sag=s) for y, w, a, b, s in lining], caps=(False, True))
    # the rolled hem round the face
    edge = hood_loop(-.128, .096, -.042, .270)
    cord(p, "Hoodie", edge, [.0075] * len(edge), 8, closed=True)
    # seam over the crown
    top = [Vector(hood_loop(y, w, a, b, sag=s)[32]) + Vector((0, 0, .0004)) for y, w, a, b, s in shape[:-2]]
    cord(p, "Hoodie", top, [.0026] * len(top), 6)
    # cowl: a round band about the neck's axis, so turning the head never opens a gap
    loops = []
    for z, r in [(-.105, .128), (-.085, .122), (-.060, .110), (-.040, .103), (-.026, .098)]:
        loops.append([((r + .003 * sin(5 * a + 90 * z)) * sin(a), -(r * .96) * cos(a), z + .006 * sin(2 * a) ** 2)
                      for a in [2 * pi * i / 64 - pi for i in range(64)]])
    rings(p, "Hoodie", loops)


# ---------------------------------------------------------------- torso
# z, centre y, half width, half depth
TORSO = [(-.150, -.004, .196, .132), (-.115, -.006, .200, .137), (-.060, -.010, .203, .142), (.010, -.014, .200, .138),
         (.090, -.014, .204, .132), (.170, -.008, .220, .134), (.250, .000, .243, .142), (.320, .006, .262, .150),
         (.385, .010, .272, .152), (.440, .010, .268, .143), (.480, .006, .238, .127), (.515, .002, .188, .112),
         (.545, -.008, .132, .100), (.572, -.018, .092, .088)]


def torso_pt(t, z, off=0.0):
    y, w, d = lerp_profile(TORSO, z)
    s, c = sin(t), cos(t)
    p = .82                                                            # squarer than an ellipse
    x = w * math.copysign(abs(s) ** p, s)
    v = y - d * math.copysign(abs(c) ** p, c)
    if c < 0:                                                          # shoulder blades and spine
        v += -c * (.030 * exp(-((abs(x) - .12) / .095) ** 2 - ((z - .36) / .115) ** 2)
                   - .007 * exp(-(x / .022) ** 2 - ((z - .30) / .17) ** 2))
    # slack cloth: it bunches above the hem, with a few stray creases higher up
    g = WAIST(t, z) + BODY(t, z)
    out = Vector((s / w, -c / d, 0)).normalized()
    return Vector((x, v, z)) + out * (g + off)


def on_front(x, z, off):
    w = lerp_profile(TORSO, z)[1]
    t = asin(max(-.98, min(.98, math.copysign(abs(x / w) ** (1 / .82), x))))
    return torso_pt(t, z, off)


def build_torso(body):
    n = 72
    zs = []
    for (a, *_), (b, *_) in zip(TORSO, TORSO[1:]):
        zs += list(np.linspace(a, b, max(2, int(round((b - a) / .012)) + 1))[:-1])
    zs.append(TORSO[-1][0])
    rings(body, "Hoodie", [[torso_pt(2 * pi * i / n - pi, z) for i in range(n)] for z in zs])
    # ribbed hem, pulled in a little
    hem = []
    for z, off in [(-.192, -.012), (-.188, -.006), (-.152, -.004), (-.146, .002)]:
        loop = []
        for i in range(144):
            t = 2 * pi * i / 144 - pi
            y, w, d = -.004, .196, .132
            r = 1 + (.012 if i % 2 else -.006)
            x = math.copysign(abs(sin(t)) ** .82, sin(t)) * (w + off) * r
            v = y - math.copysign(abs(cos(t)) ** .82, cos(t)) * (d + off) * r
            loop.append((x, v, z))
        hem.append(loop)
    rings(body, "Rib", hem)

    # kangaroo pocket: a slack pouch with slanted openings
    rows, cols = 14, 20
    pv = []
    for j in range(rows + 1):
        f = j / rows
        z = -.135 + .245 * f
        half = .150 if f < .38 else .150 - .062 * (f - .38) / .62
        row = []
        for i in range(cols + 1):
            u = 2 * i / cols - 1
            puff = .004 + .016 * (1 - f) ** .7 * (1 - u * u) * min(1, f * 5)
            row.append(on_front(u * half, z - .008 * (1 - u * u) * (j == 0), puff if 0 < j else .003))
        pv.append(row)
    rings(body, "Hoodie", pv, closed=False)
    for i in (0, cols):
        side = [pv[j][i] + Vector((0, -.002, 0)) for j in range(rows + 1)]
        cord(body, "Rib", side[5:], [.0062] * len(side[5:]), 8)
        cord(body, "Rib", side[:6], [.0022] * 6, 5)
    cord(body, "Rib", [v + Vector((0, -.001, 0)) for v in pv[-1]], [.0024] * (cols + 1), 5)

    # neck, hidden by the hood's cowl except for the throat
    loft(body, "Skin", [(.50, 0, -.004, .066, .060), (.56, 0, -.012, .055, .052), (.61, 0, -.012, .050, .050),
                        (.645, 0, -.012, .046, .046)], 32)
    # collar round the neck, under the cowl
    loops = []
    for z, r in [(.515, .130), (.548, .104), (.582, .091), (.595, .083), (.588, .072)]:
        loops.append([(r * sin(a), -.020 - r * .94 * cos(a), z - .008 * max(0, cos(a)) ** 3) for a in
                      [2 * pi * i / 48 - pi for i in range(48)]])
    rings(body, "Hoodie", loops)
    # drawstrings from the hood opening, one longer than the other
    for s, end in ((-1, .255), (1, .295)):
        pts = [Vector((s * .030, -.112, .552)), Vector((s * .040, -.140, .515))]
        for z in (.47, .42, .37, .32, end):
            if z >= end:
                pts.append(on_front(s * (.045 + .010 * sin(17 * z)), z, .008))
        cord(body, "White", pts, [.0036] * len(pts), 7)
        tip = pts[-1]
        cord(body, "Tape", [tip, tip + Vector((0, -.001, -.028))], [.0052, .0046], 8)


# ---------------------------------------------------------------- arms
def sleeve(p, rows, s, fold, n=40):
    FOLDS[p.name] = fold
    """rows: z, centre x (mirrored), centre y, radius; `fold` gives the creases."""
    zs = []
    for (a, *_), (b, *_) in zip(rows, rows[1:]):
        zs += list(np.linspace(a, b, max(2, int(round((b - a) / .009)) + 1))[:-1])
    zs.append(rows[-1][0])
    loops = []
    for z in zs:
        x, y, r = lerp_profile(rows, z)
        loop = []
        for i in range(n):
            t = 2 * pi * i / n - pi
            g = fold(t, z)
            loop.append((s * x + (r + g) * sin(t), y - (r + g) * 1.05 * cos(t), z))
        loops.append(loop)
    rings(p, "Hoodie", loops, caps=(True, True))


def fist(p, s):
    """A closed hand round a channel along Y through (0, 0, GRIP), which the stick fills."""
    loft(p, "Skin", [(-.318, s * .012, 0, .020, .034), (-.265, s * .004, 0, .027, .032)], 20)
    oval(p, "Skin", (s * .012, 0, -.320), (.027, .044, .029), 24)
    arc = [math.radians(d) for d in (66, 40, 15, -10, -35, -60, -85, -110, -135, -160, -185, -210, -230)]
    # flesh joining the four fingers
    rings(p, "Skin", [[(s * .0255 * cos(a), y, GRIP + .0255 * sin(a)) for a in arc] for y in (-.031, -.011, .011, .031)], closed=False)
    for k in range(4):
        y = (k - 1.5) * .0206
        r = .0268 - .0008 * abs(k - 1.5)
        pts = [(s * r * cos(a), y, GRIP + r * sin(a)) for a in arc]
        cord(p, "Skin", pts, [.0118, .0124, .0122, .0118, .0114, .0113, .0112, .0108, .0106, .0104, .0100, .0092, .0076], 12)
    for end in (-1, 1):                                                # the curled ends hide the channel
        oval(p, "Skin", (-s * .001, end * .0315, GRIP + .001), (.0368, .0158, .0368), 28)
    # thumb, folded over the front of the fist
    cord(p, "Skin", [(s * .014, -.030, -.308), (s * .004, -.047, -.325), (-s * .008, -.052, -.342), (-s * .016, -.049, -.358)],
         [.0180, .0148, .0118, .0080], 12)


def build_arms(body):
    for s in (-1, 1):
        side = "r" if s < 0 else "l"
        arm = node("shoulder_" + side, (s * SHOULDER[0], 0, SHOULDER[2]), body)
        elbow = node("elbow_" + side, (s * ELBOW[0], ELBOW[1], ELBOW[2]), arm)
        sleeve(arm, [(-.322, .030, .004, .040), (-.305, .030, .004, .058), (-.275, .029, .004, .066), (-.21, .024, .002, .069),
                     (-.12, .016, 0, .074), (-.03, .002, .002, .082), (.02, -.014, .004, .078), (.045, -.028, .004, .066),
                     (.062, -.042, .004, .048), (.073, -.058, .004, .020)], s, creases(21 + s, 4, -.30, -.19, .0060))
        sleeve(elbow, [(-.268, 0, 0, .044), (-.248, 0, 0, .060), (-.215, 0, 0, .066), (-.14, 0, 0, .062),
                       (-.05, 0, .002, .064), (.0, 0, .004, .062), (.028, 0, .004, .048), (.042, 0, .004, .020)], s, creases(31 + s, 5, -.245, -.02, .0052))
        # ribbed cuff
        loops = []
        for z, r in [(-.305, .0335), (-.300, .0370), (-.268, .0400), (-.252, .0440)]:
            loops.append([((r + (.0012 if i % 2 else -.0006)) * sin(t), -(r + (.0012 if i % 2 else -.0006)) * 1.08 * cos(t), z)
                          for i, t in ((i, 2 * pi * i / 64 - pi) for i in range(64))])
        rings(elbow, "Rib", loops)
        fist(elbow, s)


# ---------------------------------------------------------------- legs
def leg_part(p, rows, s, fold):
    FOLDS[p.name] = fold
    """rows: z, centre x (mirrored), centre y, half width, half depth. Adds the side stripe."""
    zs = []
    for (a, *_), (b, *_) in zip(rows, rows[1:]):
        zs += list(np.linspace(a, b, max(2, int(round((b - a) / .012)) + 1))[:-1])
    zs.append(rows[-1][0])

    def pt(t, z, off=0.0):
        x, y, w, d = lerp_profile(rows, z)
        g = fold(t, z) + off
        return (s * x + (w + g) * sin(t), y - (d + g) * cos(t), z)
    rings(p, "Trousers", [[pt(2 * pi * i / 28 - pi, z) for i in range(28)] for z in zs], caps=(True, True))
    return zs, pt


def stripe(p, s, zs, pt):
    # two thin lines down the outer side
    for a, b in ((-.20, -.06), (.06, .20)):
        rings(p, "White", [[pt(s * pi / 2 + a + (b - a) * i / 2, z, .0016) for i in range(3)] for z in zs], closed=False)


def build_legs(base):
    loft(base, "Trousers", [(.775, 0, -.002, .050, .050), (.80, 0, -.004, .105, .086), (.85, 0, -.006, .148, .106),
                            (.91, 0, -.006, .156, .108), (.97, 0, -.006, .150, .104)], 40)
    for s in (-1, 1):
        side = "r" if s < 0 else "l"
        hip = node("hip_" + side, (s * .094, 0, .885), base)
        knee = node("knee_" + side, (s * .004, 0, -.415), hip)
        foot = node("foot_" + side, (0, .006, -.385), knee)
        zs, pt = leg_part(hip, [(-.458, .004, 0, .030, .032), (-.44, .004, 0, .045, .048), (-.415, .004, -.001, .050, .053),
                                (-.34, .003, -.002, .052, .056), (-.22, .001, -.002, .061, .068), (-.09, -.002, -.002, .070, .080),
                                (.0, -.008, -.002, .068, .082), (.04, -.012, -.002, .050, .064)], s, creases(41 + s, 4, -.43, -.30, .0042))
        stripe(hip, s, zs[2:-4], pt)
        zs, pt = leg_part(knee, [(-.368, 0, .008, .037, .042), (-.345, 0, .008, .040, .046), (-.325, 0, .008, .0365, .041),
                                 (-.26, 0, .012, .040, .045), (-.16, 0, .016, .047, .056), (-.07, 0, .010, .047, .052),
                                 (-.01, 0, .002, .050, .053), (.028, 0, 0, .042, .044), (.046, 0, 0, .020, .022)], s, creases(51 + s, 5, -.355, -.20, .0050))
        stripe(knee, s, zs[1:-3], pt)
        # trainers: worn mesh upper, thick dirty sole
        last = lambda v, t, j: Vector((v.x * (1 + .10 * cos(t) - .12 * max(0, -cos(t))) + s * .006 * cos(t), v.y, v.z))
        toe = lambda v, t, j: Vector((last(v, t, j).x, v.y, v.z + .010 * max(0, cos(t)) ** 6))
        loft(foot, "White", [(-.0850, 0, -.050, .048, .134), (-.0815, 0, -.050, .053, .141), (-.0620, 0, -.050, .053, .141),
                             (-.0560, 0, -.050, .050, .138)], 40, toe)
        loft(foot, "Shoe", [(-.0580, 0, -.050, .0495, .1365), (-.040, 0, -.048, .0505, .1340), (-.024, 0, -.035, .048, .1140),
                            (-.008, 0, -.014, .044, .0860), (.008, 0, .002, .041, .0640), (.028, 0, .010, .040, .0530),
                            (.040, 0, .010, .0385, .050)], 40, last)
        loft(foot, "Shoe", [(.034, 0, .010, .041, .052), (.047, 0, .010, .040, .051)], 40, caps=False)        # padded collar
        for q in (-1, 1):                                              # side flash, faded
            cord(foot, "Rib", [(q * .045, -.108, -.054), (q * .052, -.070, -.048), (q * .050, -.020, -.040), (q * .040, .025, -.033)],
                 [.0030] * 4, 6)
        for k in range(4):
            y = -.104 + .019 * k
            z = -.0085 + .0092 * k
            cord(foot, "White", [(-.024, y + .006, z - .008), (-.010, y, z + .001), (.010, y + .002, z + .001), (.024, y - .004, z - .008)], [.0024] * 4, 6)
        for q in (-1, 1):                                              # loose ends of the knot
            cord(foot, "White", [(0, -.050, .018), (q * .020, -.062, .018), (q * .034, -.070, .000), (q * .040, -.078, -.018)], [.0022] * 4, 6)


# ---------------------------------------------------------------- the stick
def build_stick(base):
    """Origin at the right hand's grip; up to the phone, down to the butt. The screen looks at the holder."""
    at = (-(SHOULDER[0] + ELBOW[0]), ELBOW[1], .93 + SHOULDER[2] + ELBOW[2] + GRIP)
    stick = node("Stick", at, base)
    zs = [-.45 + 1.50 * k / 24 for k in range(25)]
    cord(stick, "Wood", [(.0012 * sin(7 * z), .0012 * sin(5 * z + 1), z) for z in zs],
         [(.0158 - .0026 * (z + .45) / 1.5) * (.9 if k in (0, 24) else 1) for k, z in enumerate(zs)], 14)
    pz = 1.01
    y0 = .0012 * sin(5 * pz + 1)
    box(stick, "Dark", (-.079, y0 + .0135, pz - .038), (.079, y0 + .0225, pz + .038))
    surface(stick, "Screen", [Vector((x, y0 + .0231, pz + z)) for x, z in [(.073, -.034), (-.073, -.034), (-.073, .034), (.073, .034)]],
            [(0, 1, 2, 3)])
    # silver tape wound round handle and phone
    for dx, half in ((-.004, .016), (.008, .013)):
        loops = []
        for z in (pz - .041 + dx, pz + .041 + dx * .5):
            loops.append([(x + dx, y0 + y, z) for x, y in
                          [(-half, -.012), (-.006, -.0165), (.006, -.0165), (half, -.012), (half, .0245), (.006, .0252), (-.006, .0252), (-half, .0245)]])
        for k in range(8):                                             # flat facets
            surface(stick, "Tape", [Vector(loops[0][k]), Vector(loops[0][(k + 1) % 8]), Vector(loops[1][(k + 1) % 8]), Vector(loops[1][k])],
                    [(0, 1, 2, 3)])
    cord(stick, "Tape", [(0, y0, .948), (0, y0, .972)], [.0158, .0162], 14, caps=False)


# ---------------------------------------------------------------- surface
def value_noise(x, y, z, size, seed):
    """Smooth noise 0..1 with features of about `size` metres."""
    def h(i, j, k):
        n = math.sin(i * 127.1 + j * 311.7 + k * 74.7 + seed * 19.3) * 43758.5453
        return n - math.floor(n)
    x, y, z = x / size, y / size, z / size
    i, j, k = math.floor(x), math.floor(y), math.floor(z)
    fx, fy, fz = [f * f * (3 - 2 * f) for f in (x - i, y - j, z - k)]

    def mix(a, b, f):
        return a + (b - a) * f
    return mix(mix(mix(h(i, j, k), h(i + 1, j, k), fx), mix(h(i, j + 1, k), h(i + 1, j + 1, k), fx), fy),
               mix(mix(h(i, j, k + 1), h(i + 1, j, k + 1), fx), mix(h(i, j + 1, k + 1), h(i + 1, j + 1, k + 1), fx), fy), fz)


def soft_noise(n, cells, rng):
    """Tileable noise, -1..1."""
    f = np.fft.fftfreq(n) * n
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-(f[None, :] ** 2 + f[:, None] ** 2) / cells ** 2)).real
    return a / np.abs(a).max()


def cloth_picture(name, n, kind):
    """Nearly white cloth: the colour comes from the vertices. Returns the image and its mean linear value."""
    rng = np.random.default_rng(5 if kind == "knit" else 9)
    v, u = np.mgrid[0:n, 0:n] / n
    if kind == "knit":                                                 # columns of small V stitches
        col = np.sin(2 * pi * u * 56)
        stitch = np.sin(2 * pi * (v * 48 + np.abs((u * 56) % 1 - .5)))
        a = .80 + .07 * col + .06 * stitch * (.5 + .5 * col)
    else:                                                              # fine diagonal twill
        a = .82 + .055 * np.sin(2 * pi * (u + v) * 64) + .02 * np.sin(2 * pi * u * 128)
    a = a + .09 * soft_noise(n, 7, rng) + .07 * soft_noise(n, 28, rng) + .08 * soft_noise(n, n / 3, rng)
    a = np.clip(a, 0, 1)
    linear = np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
    return picture(name, np.repeat(a[:, :, None], 3, axis=2) * 255), float(linear.mean())


def face_shade(x, y, z):
    """Light left on a face deep in a hood: nose, cheekbones, mouth and chin; the rest falls away."""
    def spot(cx, cz, w, h):
        return exp(-((abs(x) - cx) / w) ** 2 - ((z - cz) / h) ** 2)
    lit = (.34 + .66 * spot(0, .092, .018, .040) + .52 * spot(.043, .093, .023, .018) + .55 * spot(0, .050, .040, .026)
           + .34 * spot(0, .012, .030, .022) + .20 * spot(EYE_X, EYE_Z, .020, .014))
    lit = min(1.0, lit)
    lit *= 1 - .72 * fade((z - .132) / .050)                           # forehead under the hood
    lit *= 1 - .62 * fade((abs(x) - .048) / .028)                      # temples and jaw sides
    lit *= .35 + .65 * fade((y + .005) / .065)                         # he faces +Y by now
    return max(.10, lit)


def mix3(a, b, f):
    f = min(1., max(0., f))
    return [p + (q - p) * f for p, q in zip(a, b)]


MUD = (.078, .055, .032)


def crease_shade(part, co):
    """Darker in the grooves, paler on the ridges."""
    if part == "Torso":
        y, w, d = lerp_profile(TORSO, co[2])
        t = math.atan2(-co[0] / w, (y + co[1]) / d)                   # co is already turned round
        g = WAIST(t, co[2]) + BODY(t, co[2])
    elif part in FOLDS:
        x = -co[0]
        if part.startswith("shoulder"):                                # the upper sleeve leans off its joint
            x -= (-.02 if part.endswith("_r") else .02) * min(1, max(0, -co[2] / .25)) * 1.3
        g = FOLDS[part](math.atan2(x, co[1]), co[2])
    else:
        return 1.0
    return 1 + max(-.35, min(.22, 34 * g))


def colour_at(material, part, p, co):
    """Linear colour of one corner: p is the point on the standing man, co the point in the part."""
    x, y, z = p
    big = value_noise(x, y, z, .09, 1)
    mid = value_noise(x, y, z, .032, 2)
    fine = value_noise(x, y, z, .009, 3)
    head = part in ("Mouth", "Details", "Hood")

    def muddy(c, amount):
        splash = value_noise(x, y, z * .6, .022, 4) * .45 + fine * .35 + value_noise(x, y, z, .0045, 5) * .35
        blot = fade((splash - .76 + .28 * amount) / .24)
        film = .42 * fade((amount - .30) / .70) * (.6 + .8 * big)
        return mix3(c, MUD, min(.8, blot * min(1, amount * 2) * .55 + film))
    if material in ("Hoodie", "Rib"):
        c, pale = (.098, .112, .080), (.205, .212, .165)
        wear = 0.
        if part.startswith("shoulder"):
            wear = .9 * fade((co[2] + .08) / .12)                                              # top of the shoulder
            wear = max(wear, .85 * exp(-((co[2] + .285) / .045) ** 2) * fade((.01 - co[1]) / .05))
        elif part.startswith("elbow"):
            wear = .9 * exp(-((co[2] - .0) / .055) ** 2) * fade((.015 - co[1]) / .05)          # elbow
            wear = max(wear, .5 * exp(-((co[2] + .285) / .03) ** 2))
        elif part == "Torso":
            wear = .85 * fade((z - 1.33) / .13) * fade((abs(x) - .05) / .12)                   # shoulders
            wear = max(wear, .65 * exp(-((z - .775) / .022) ** 2))                             # hem
            wear = max(wear, .6 * exp(-((abs(x) - .11) / .03) ** 2 - ((z - .95) / .10) ** 2) * fade(y / .06))
            wear = max(wear, .45 * exp(-((abs(x) - .215) / .022) ** 2) * fade((z - 1.0) / .2))  # side seams
        elif part == "Hood":
            wear = .6 * fade((z - 1.70) / .12) + .35 * fade((y - .09) / .04)
        wear = min(1, wear * (.6 + .8 * big) + .16 * fade((big - .55) / .3))
        c = mix3(c, pale, wear)
        if material == "Rib":
            c = [v * .62 for v in c]
        c = [v * (.94 + .12 * mid) * (.95 + .10 * fine) * crease_shade(part, co) for v in c]
        if part == "Torso":
            c = muddy(c, .75 * fade((.86 - z) / .09))
        elif part.startswith("elbow"):
            c = muddy(c, .72 * fade((-.19 - co[2]) / .10))
        elif part == "Hood":
            if material == "Rib":
                c = [v * .42 for v in c]                                                       # deep inside
        return c
    if material == "Trousers":
        c, pale = (.0168, .0182, .0235), (.048, .052, .061)
        wear = 0.
        if part.startswith("knee"):
            wear = .9 * exp(-((co[2] - .0) / .06) ** 2) * fade((co[1] - .0) / .04)
        elif part.startswith("hip"):
            wear = .7 * exp(-((co[2] + .40) / .08) ** 2) * fade(co[1] / .05) + .4 * exp(-((co[2] + .14) / .10) ** 2) * fade(co[1] / .05)
        else:
            wear = .5 * fade(-y / .07)
        c = mix3(c, pale, wear * (.6 + .8 * big))
        c = [v * (.92 + .16 * mid) * crease_shade(part, co) for v in c]
        return muddy(c, 1.0 * fade((.40 - z) / .30))
    if material in ("Skin", "Lips"):
        c = (.44, .245, .165) if material == "Skin" else (.395, .165, .125)
        if head:
            hx, hy, hz = co
            c = mix3(c, (.42, .17, .12), .45 * exp(-((abs(hx) - .042) / .022) ** 2 - ((hz - .082) / .022) ** 2))   # cheeks
            c = mix3(c, (.40, .17, .12), .30 * exp(-(hx / .014) ** 2 - ((hz - .080) / .014) ** 2))                # nose
            if material == "Skin":                                                                                 # stubble
                c = mix3(c, (.16, .11, .09), .40 * fade((.066 - hz) / .022) * (.85 + .3 * value_noise(x, y, z, .006, 8)))
        c = [v * (.87 + .26 * value_noise(x, y, z, .014, 6)) * (.95 + .10 * value_noise(x, y, z, .004, 7)) for v in c]
        if head:
            return [v * face_shade(*co) for v in c]
        if part == "Torso":
            return [v * .28 for v in c]                                                        # throat
        return muddy(c, .12)
    if material == "Dark":
        c = (.022, .014, .010)
        if part == "Details":
            hx, hy, hz = co
            t = math.atan2(hx, hy)
            if hz > hairline(t) - .002 and hz > .09:                                           # the crop fades into the skin
                skin = [v * face_shade(*co) for v in (.34, .19, .13)]
                return mix3(skin, [v * (.7 + .6 * value_noise(x, y, z, .004, 9)) for v in c], fade((hz - hairline(t)) / .009))
        return list(c)
    if material == "White":
        c = [.45, .43, .36]
        if head:
            return [v * max(.22, face_shade(*co) * .8) for v in c]
        c = [v * (.8 + .4 * mid) for v in c]
        return muddy(c, fade((.45 - z) / .35))
    c = [v * (.8 + .4 * mid) for v in (.105, .10, .095)]                                        # Shoe
    return muddy(c, .55 * fade((.16 - z) / .14))


def paint():
    """Vertex colours for skin and cloth, knit textures over them, box-projected UVs."""
    painted = ["Skin", "Lips", "Dark", "Hoodie", "Rib", "Trousers", "White", "Shoe"]
    knit, knit_mean = cloth_picture("Knit", 1024, "knit")
    twill, twill_mean = cloth_picture("Twill", 512, "twill")
    cloth = {"Hoodie": (knit, knit_mean, .17), "Trousers": (twill, twill_mean, .12)}
    for name in ("Skin", "Dark", "Hoodie", "Trousers", "White", "Shoe"):
        m = mats[name]
        tree = m.node_tree
        shader = tree.nodes.get("Principled BSDF")
        col = tree.nodes.new("ShaderNodeVertexColor")
        col.layer_name = "Col"
        out = col.outputs["Color"]
        if name in cloth:
            tex = tree.nodes.new("ShaderNodeTexImage")
            tex.image = cloth[name][0]
            mul = tree.nodes.new("ShaderNodeMix")
            mul.data_type, mul.blend_type = "RGBA", "MULTIPLY"
            mul.inputs["Factor"].default_value = 1
            tree.links.new(tex.outputs["Color"], mul.inputs["A"])
            tree.links.new(out, mul.inputs["B"])
            out = mul.outputs["Result"]
            shader.inputs["Roughness"].default_value = 1.0
            shader.inputs["Specular IOR Level"].default_value = .15
        tree.links.new(out, shader.inputs["Base Color"])
    bpy.context.view_layer.update()
    for ob in [o for o in scene.objects if o.type == "MESH"]:
        me = ob.data
        part = "Mouth" if ob.name == "Mouth" else ob.parent.name
        names = [m.name for m in me.materials]
        if not any(n in painted for n in names):
            continue
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        uv = me.uv_layers.active.data
        for poly in me.polygons:
            name = names[poly.material_index]
            if name not in painted:
                continue
            # lips share the skin material, ribbing shares the hoodie's: only the colour differs
            host = {"Lips": "Skin", "Rib": "Hoodie"}.get(name, name)
            mean = cloth[host][1] if host in cloth else 1.0
            axis = max(range(3), key=lambda k: abs(poly.normal[k]))
            for li in poly.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                c = colour_at(name, part, ob.matrix_world @ co, co)
                attr.data[li].color = (*[min(1, v / mean) for v in c], 1)
                if host in cloth:
                    q = [co[k] for k in range(3) if k != axis]
                    uv[li].uv = (q[0] / cloth[host][2], q[1] / cloth[host][2])
        for i, name in enumerate(names):
            host = {"Lips": "Skin", "Rib": "Hoodie"}.get(name)
            if not host:
                continue
            if host not in [m.name for m in me.materials]:
                me.materials[i] = mats[host]
            else:
                j = [m.name for m in me.materials].index(host)
                for poly in me.polygons:
                    if poly.material_index == i:
                        poly.material_index = j


def build_awokado():
    start()
    for name, c, rough in [("Skin", (.47, .255, .17), .7), ("Lips", (.33, .11, .095), .55), ("Dark", (.022, .014, .010), .6),
                           ("Hoodie", (.088, .105, .052), .95), ("Rib", (.040, .050, .026), .95), ("Trousers", (.013, .019, .042), .9),
                           ("White", (.45, .43, .36), .85), ("Shoe", (.105, .10, .095), .85), ("Wood", (.30, .19, .095), .75)]:
        mat(name, c, rough)
    mat("Tape", (.36, .37, .38), .38, .5)
    mat("Screen", (.50, .68, .52), .15, glow=1.0)

    base = node("PatrolModel", (0, 0, 0))
    body = node("Torso", (0, 0, .93), base)
    head = node("Head", HEAD_AT, body)
    motion = build_head(head)
    details = node("Details", (0, 0, 0), head)
    features(details)
    hair(details)
    hood(node("Hood", (0, 0, 0), head))
    build_torso(body)
    build_arms(body)
    build_legs(base)
    build_stick(base)

    for ob in list(scene.objects):
        if ob.type == "EMPTY" and ob is not base:
            ob.location = (-ob.location.x, -ob.location.y, ob.location.z)
    write_meshes(True)
    face = next(c for c in head.children if c.type == "MESH")
    face.name = "Mouth"
    paint()
    face.shape_key_add(name="Basis")
    speak = face.shape_key_add(name="Speak")
    speak.value = 0
    for k, dz in enumerate(motion):
        speak.data[k].co.z += dz
        speak.data[k].co.y += .24 * dz
    export("patrol.glb")


# ---------------------------------------------------------------- pictures
def pose_two_hands():
    """Stick held across the front in both fists; the arm angles are found by a plain descent."""
    ob = bpy.data.objects
    hi = Vector((.10, .34, 1.20))                                      # right fist (he faces +Y here)
    axis = Vector((-.50, .22, .84)).normalized()
    targets = {"r": hi, "l": hi - axis * .27}

    def solve(side):
        sh, el = ob["shoulder_" + side], ob["elbow_" + side]

        def cost(a):
            sh.rotation_euler = a[0:3]
            el.rotation_euler = a[3:6]
            bpy.context.view_layer.update()
            m = el.matrix_world
            grip = m @ Vector((0, 0, GRIP))
            along = m.to_3x3() @ Vector((0, 1, 0))
            return (grip - targets[side]).length + .15 * (1 - abs(along.dot(axis))) + .004 * sum(v * v for v in a)
        best, bc = [0.0] * 6, 1e9
        r = random.Random(7)
        for attempt in range(6):
            a = [.8, 0, 0, 1.4, 0, 0] if attempt == 0 else [r.uniform(-1, 1.5), r.uniform(-.6, .6), r.uniform(-1, 1), r.uniform(0, 2.2), 0, r.uniform(-1.5, 1.5)]
            c, step = cost(a), .5
            while step > .01:
                moved = False
                for k in range(6):
                    for d in (step, -step):
                        b = list(a)
                        b[k] += d
                        if k == 3 and not 0 <= b[k] <= 2.5 or k == 4 and abs(b[k]) > .3:
                            continue
                        cb = cost(b)
                        if cb < c:
                            a, c, moved = b, cb, True
                if not moved:
                    step /= 2
            if c < bc:
                best, bc = a, c
        cost(best)
        print("pose", side, [round(v, 2) for v in best], "miss", round((ob["elbow_" + side].matrix_world @ Vector((0, 0, GRIP)) - targets[side]).length, 3))
    solve("r")
    solve("l")
    stick = ob["Stick"]
    stick.location = hi
    stick.rotation_euler = Vector((0, 0, 1)).rotation_difference(axis).to_euler()


def renders(folder):
    os.makedirs(folder, exist_ok=True)
    scene.render.engine = "BLENDER_EEVEE"
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.42, .46, .50, 1)
    scene.view_settings.view_transform = "Khronos PBR Neutral"
    for azimuth, elevation, energy in [(-30, 35, 2.0), (50, 15, .8), (160, 45, 1.3)]:
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.angle = math.radians(40)
        sun.data.energy = energy
        sun.rotation_euler = (math.radians(elevation - 90), 0, math.radians(azimuth))
        scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    ob = bpy.data.objects
    keys = ob["Mouth"].data.shape_keys.key_blocks

    def shot(name, ang, zc=.93, lens=75, dist=4.2, size=(700, 900), aim=(0, 0)):
        a = math.radians(ang)
        cam.location = (aim[0] + dist * sin(a), aim[1] + dist * cos(a), zc)
        cam.rotation_euler = (math.radians(90), 0, math.radians(180) - a)
        cam.data.lens = lens
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)
    for name, ang in (("front", 0), ("quarter", 38), ("side", 90), ("back", 180)):
        shot(name, ang)
    shot("face", 0, 1.62, 110, 1.3, (700, 700))
    shot("face_quarter", 38, 1.62, 110, 1.3, (700, 700))
    background = world.node_tree.nodes.get("Background")
    suns = [o for o in scene.objects if o.type == "LIGHT"]
    background.inputs["Color"].default_value = (.10, .12, .15, 1)
    for sun in suns:
        sun.data.energy *= .3
    shot("dim", 25, .95)
    background.inputs["Color"].default_value = (.42, .46, .50, 1)
    for sun in suns:
        sun.data.energy /= .3
    keys["Speak"].value = 1
    shot("speak", 12, 1.62, 110, 1.3, (700, 700))
    keys["Speak"].value = 0
    shot("hands", 62, .72, 120, 1.6, (700, 700), (.26, 0))
    shot("fist_left", 0, .72, 120, 1.3, (600, 600), (-.265, 0))
    shot("feet", 40, .12, 90, 1.5, (700, 600))
    head = ob["Head"]
    head.rotation_euler = (0, 0, 1.0)
    shot("turn", 0, 1.55, 90, 1.8, (700, 700))
    shot("turn_back", 150, 1.55, 90, 1.8, (700, 700))
    head.rotation_euler = (-.4, 0, 0)                                  # nod down (he faces +Y)
    shot("nod_down", 75, 1.55, 90, 1.8, (700, 700))
    head.rotation_euler = (.4, 0, 0)
    shot("nod_up", 75, 1.55, 90, 1.8, (700, 700))
    head.rotation_euler = (0, 0, 0)
    pose_two_hands()
    shot("pose", 24, 1.0, 70, 4.2)
    shot("pose_side", 80, 1.0, 70, 4.2)


build_awokado()
if "--render" in ARGS:
    renders(ARGS[ARGS.index("--render") + 1])
