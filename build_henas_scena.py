"""Build the instruments of Henas and the stage of the band Czar PRL on a farm trailer. Run:
    python make_henas.py                                             (the prints, once)
    blender -b --factory-startup -P build_henas_scena.py [-- --render <dir>]

Writes godot/characters/henas/instrumenty.glb - Akordeon (shape key Open draws the bellows), AkordeonPas and GitaraPas
                                                (straps, in the frame of the torso bone), Gitara, Skrzypce, Smyczek, Trabka
       godot/characters/henas/scena.glb       - Scena: a farm trailer with its side let down, stairs, bales of straw,
                                                banner, loudspeaker, drums, amplifier, cassettes; empties
                                                Rest_* say where each instrument waits, Mikrofon where the microphone is
Everything here is written straight in Godot axes: x right, y up, z back; metres. The origin of the stage is on the
ground under Henas, who stands on the boards (DECK) and faces -Z. Helpers come from build_henas.py.

Frames of the instruments:
  Akordeon  origin between the bellows and the treble box, +x to the keyboard (his right), -z away from his chest
  Gitara    origin on the top plate between hole and bridge, +x along the neck, +y to the bass string, +z out of the top
  Skrzypce  origin on the edge under the chin, +x to the scroll, +z out of the top, +y to the G string
  Smyczek   origin in the grip, +x to the tip, -z to the hair
  Trabka    origin at the mouthpiece, +x to the bell, +y up along the valves
"""
import os

_here = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(_here, "build_henas.py"), encoding="utf-8") as f:
    _src = f.read().split("\n\nbuild()\n")[0]
exec(compile(_src, "build_henas_helpers", "exec"), globals())

V = lambda *a: np.array(a, dtype=float)
SHEET = (2048, 1664)
rng = random.Random(77)


def rect(x0, y0, x1, y1):
    """Pixels of the print sheet as u0, v0, u1, v1."""
    return x0 / SHEET[0], 1 - y1 / SHEET[1], x1 / SHEET[0], 1 - y0 / SHEET[1]


BANNER, DRUM, POSTER, TAPE = rect(0, 0, 2048, 560), rect(0, 570, 820, 1390), rect(840, 570, 1400, 1390), rect(1420, 570, 1900, 870)
PLATE, AMP, CARD = rect(1420, 890, 1990, 1010), rect(1420, 1030, 2030, 1390), rect(1420, 1400, 1800, 1640)


# ---------------------------------------------------------------- shapes
def box(m, a, b, mat, scale=.5, turn=None, at=None, uv=None):
    """A box from a to b with sharp edges; uv in metres / scale, the long side along v."""
    a, b = np.minimum(a, b), np.maximum(a, b)
    size = b - a
    du = rng.random(), rng.random()
    for axis in range(3):
        i, j = (axis + 1) % 3, (axis + 2) % 3
        for side in (0, 1):
            p = np.zeros((4, 3))
            for k, (s, t) in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
                p[k, axis] = (a, b)[side][axis]
                p[k, i] = (a, b)[s][i]
                p[k, j] = (a, b)[t][j]
            q = p[:, [i, j]] / scale
            if size[i] > size[j]:
                q = q[:, ::-1]
            f = (0, 1, 2, 3) if side else (3, 2, 1, 0)
            if turn is not None:
                p = (p - at) @ np.asarray(turn).T + at
            m.add(p, [f], [[tuple(q[k] + du) for k in f]], mat, {})


def lathe(m, origin, axis, rows, mat, n=24, caps=(True, True), uv=None):
    """Rows of distance along the axis and radius."""
    d = np.asarray(axis, dtype=float)
    d /= np.linalg.norm(d)
    r = V(0, 1, 0) if abs(d[1]) < .9 else V(1, 0, 0)
    r = r - d * r.dot(d)
    r /= np.linalg.norm(r)
    b = np.cross(d, r)
    a = 2 * pi * np.arange(n) / n
    ring = np.outer(np.cos(a), r) + np.outer(np.sin(a), b)
    p = np.array([origin + d * s + q * ring for s, q in rows])
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(np.array(rows), axis=0).T))])
    w = np.stack(np.broadcast_arrays(np.linspace(0, 1, n + 1)[None, :], (along / .3)[:, None]), 2)
    m.grid(p, mat, {}, w, True, caps)


def quad(m, p, mat, r=(0, 0, 1, 1)):
    """Four corners from the lower left round to the upper left, seen from the front."""
    u0, v0, u1, v1 = r
    m.add(np.array(p), [(0, 1, 2, 3)], [[(u0, v0), (u1, v0), (u1, v1), (u0, v1)]], mat, {})


def disc(m, c, u, v, radius, mat, r=(0, 0, 1, 1), n=40):
    a = 2 * pi * np.arange(n) / n
    p = [c + radius * (np.cos(t) * u + np.sin(t) * v) for t in a] + [c]
    w = [(r[0] + (r[2] - r[0]) * (.5 + .5 * math.cos(t)), r[1] + (r[3] - r[1]) * (.5 + .5 * math.sin(t))) for t in a] + [((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)]
    faces = [(k, (k + 1) % n, n) for k in range(n)]
    m.add(np.array(p), faces, [[w[i] for i in f] for f in faces], mat, {})


def curve(pts, n):
    """A smooth line through the points (centripetal enough for our purposes)."""
    pts = np.array(pts, dtype=float)
    k = np.concatenate([[2 * pts[0] - pts[1]], pts, [2 * pts[-1] - pts[-2]]])
    out = []
    for t in np.linspace(0, len(pts) - 1, n):
        i = min(int(t), len(pts) - 2)
        f = t - i
        a, b, c, d = k[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def outline_body(m, side, depth, top_mat, back_mat, rib_mat, arch=0.0, uv=None, rim=None, edge=.0022):
    """A flat-sided wooden box: `side` lists x and half width from tail to neck; top at z 0, back at -depth."""
    x, h = side[:, 0], side[:, 1]
    cols = np.linspace(-1, 1, 25)
    lift = lambda f: arch * (1 - f * f) ** 1.2
    ends = np.minimum(1, h / h.max() * 2.2)[:, None]
    top = np.stack([np.repeat(x[:, None], 25, 1), h[:, None] * cols, lift(cols)[None, :] * ends], 2)
    w = uv(top[..., 0], top[..., 1])
    m.grid(top.transpose(1, 0, 2), top_mat, {}, w.transpose(1, 0, 2))
    back = top.copy()
    back[..., 2] = -depth - lift(cols)[None, :] * ends * .8
    m.grid(back.transpose(1, 0, 2)[::-1], back_mat, {}, np.stack([back[..., 1] / .3, back[..., 0] / .3], 2).transpose(1, 0, 2)[::-1])
    for s in (-1, 1):
        a = np.stack([x, s * h, np.zeros(len(x))], 1)
        b = a - V(0, 0, depth)
        u = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(h)))]) / .3
        g = np.array([b, a])
        t = np.stack([np.stack([np.zeros(len(x)), u], 1), np.stack([np.full(len(x), depth / .3), u], 1)])
        m.grid(g, rib_mat, {}, t, flip=s > 0)
        for q in (a, b):
            m.tube(q + V(0, 0, 0), [edge] * len(q), rim or rib_mat, {}, 6)


# ---------------------------------------------------------------- pictures
def wood(name, light, dark, grain=26, n=512, seed=1, glossy_burst=None):
    v, u = np.mgrid[0:n, 0:n] / n
    warp = .030 * noise(n, 5, seed, (1, 3))
    ring = np.sin(2 * pi * (u * grain / 4 + warp * 3.0))
    fine = noise(n, 200, seed + 1, (1, 12))
    f = np.clip(.5 + .25 * ring + .16 * fine, 0, 1)[..., None]
    return picture(name, np.array(dark) * f + np.array(light) * (1 - f))


def guitar_top():
    """Spruce with a sunburst, rosette and hole. The picture covers x -.27...23 along v and y -.19...19 along u."""
    n = 1024
    v, u = np.mgrid[0:n, 0:n] / n
    x, y = -.27 + .50 * v, (u - .5) * .38
    grain = .5 + .5 * np.sin(2 * pi * (u * 95 + .15 * noise(n, 4, 61, (1, .3)))) * .6 + .1 * noise(n, 240, 62, (1, 14))
    c = np.array([212, 150, 78.]) * (.90 + .14 * grain[..., None])
    side = guitar_side()
    h = np.interp(x, side[:, 0], side[:, 1])
    rim = np.minimum(h - np.abs(y), np.minimum(x - side[0, 0], side[-1, 0] - x) * 1.1)
    k = fade((.075 - rim) / .075)[..., None]
    c = c * (1 - k) + np.array([92, 26, 14.]) * k
    k = fade((.022 - rim) / .022)[..., None]
    c = c * (1 - k) + np.array([26, 10, 8.]) * k
    r = np.hypot(x - .060, y)
    c[(r > .0480) & (r < .0600)] = [38, 22, 16]
    c[(np.abs(r - .0490) < .0009) | (np.abs(r - .0590) < .0009)] = [226, 206, 160]
    a = np.arctan2(y, x - .060)
    c[(np.abs(r - .0540) < .0028) & (np.cos(a * 30) > .1)] = [206, 164, 92]
    k = fade((.0445 - r) / .001)[..., None]
    c = c * (1 - k) + (np.array([20, 12, 8.]) * (1 + .9 * fade((x - .060) / .04))[..., None]) * k
    # worn varnish where the hand strums
    k = np.clip(np.exp(-((x - .015) / .035) ** 2 - ((y + .068) / .022) ** 2) * (1 + .3 * noise(n, 30, 63)), 0, .8)[..., None]
    c = c * (1 - k) + np.array([222, 178, 116.]) * k
    return picture("GitaraTop", c)


def violin_top():
    """x 0...36 along v, y -.11...11 along u; f-holes and the dark varnish."""
    n = 512
    v, u = np.mgrid[0:n, 0:n] / n
    x, y = .36 * v, np.abs(u - .5) * .22
    grain = np.sin(2 * pi * u * 70) * .5 + .3 * noise(n, 200, 65, (1, 12))
    c = np.array([146, 66, 26.]) * (1 + .07 * grain + .10 * noise(n, 6, 66))[..., None]
    side = violin_side()
    h = np.interp(x, side[:, 0], side[:, 1])
    rim = h - y
    c = np.where((np.abs(rim - .005) < .0008)[..., None], np.array([30, 14, 8.]), c)
    k = fade((.030 - rim) / .03)[..., None]
    c = c * (1 - .45 * k)
    s = (x - .190) / .036                          # the f: a slanted stroke with a dot at each end
    stroke = np.abs(y - (.036 - .012 * s - .006 * np.sin(s * 2.4))) < .0026 * np.clip(1.25 - np.abs(s), 0, 1) ** .4
    dots = (np.hypot(x - .226, y - .0215) < .0040) | (np.hypot(x - .154, y - .0490) < .0048)
    c[(stroke & (np.abs(s) < 1.12)) | dots] = [14, 8, 6]
    return picture("SkrzypceTop", c)


def pearl():
    """Red celluloid, the pride of every PRL accordion."""
    n = 512
    a, b = noise(n, 14, 71), noise(n, 34, 72)
    f = np.abs(np.sin(2.1 * a + 1.3 * b))
    f = (f ** 2.2)[..., None]
    c = np.array([112, 8, 14.]) * (1 - f) + np.array([206, 52, 54.]) * f
    return picture("Perloid", c * (1 + .05 * noise(n, 160, 73))[..., None])


def bellows_cloth():
    n = 256
    v, u = np.mgrid[0:n, 0:n] / n
    c = np.ones((n, n, 3)) * np.array([34, 30, 32.])
    d = np.abs(((u * 8) % 1) - .5) + np.abs(((v * 8) % 1) - .5)
    c[np.abs(d - .30) < .07] = [150, 34, 32]
    c[d < .10] = [206, 170, 90]
    return picture("Miech", c * (1 + .08 * noise(n, 90, 74))[..., None])


# ---------------------------------------------------------------- the accordion
ACC_H, OPEN_X, OPEN_TURN = .205, -.300, math.radians(27)
CLOSED = .130                                      # width of the closed bellows


def bass_place(p, k):
    """Where a point of the bass side goes when the bellows is drawn by k (0..1)."""
    pivot = V(-CLOSED, -.26, 0)
    a = OPEN_TURN * k
    q = p - pivot
    r = np.stack([q[..., 0] * cos(a) - q[..., 1] * sin(a), q[..., 0] * sin(a) + q[..., 1] * cos(a), q[..., 2]], -1)
    return r + pivot + V(OPEN_X * .62 * k, 0, 0)


def rounded(y, z, r, n=5):
    """A rectangle -y..y, z0..z1 with round corners, as points (y, z) going round."""
    z0, z1 = z
    out = []
    for cy, cz, a0 in ((y - r, z1 - r, 0), (-y + r, z1 - r, pi / 2), (-y + r, z0 + r, pi), (y - r, z0 + r, 1.5 * pi)):
        for k in range(n):
            a = a0 + pi / 2 * k / (n - 1)
            out.append((cy + r * cos(a), cz + r * sin(a)))
    return np.array(out)


def shell(m, xs, y, z, r, mat, caps=(True, True), shrink=None, tile=.16):
    """A rounded box along x."""
    rows = []
    for k, x in enumerate(xs):
        g = shrink[k] if shrink else 0
        ring = rounded(y - g, (z[0] + g, z[1] - g), r)
        rows.append([(x, a, b) for a, b in ring])
    p = np.array(rows)
    ring = np.concatenate([p[0], p[0][:1]])
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))]) / tile
    uv = np.stack(np.broadcast_arrays(u[None, :], (np.array(xs) / tile)[:, None]), 2)
    m.grid(p, mat, {}, uv, True)
    for j, use in ((0, caps[0]), (-1, caps[1])):
        if use:
            q = p[j] if j else p[j][::-1]
            m.add(q, [tuple(range(len(q)))], [[(a[1] / tile, a[2] / tile) for a in q]], mat, {})


def accordion():
    m = Mesh()
    Z = (-.108, .078)
    # treble box with a rounded front, the grille and the switches
    shell(m, [.004, .007, .020, .158, .172, .176], ACC_H + .004, Z, .030, "Pearl", (True, True), [.006, .001, 0, 0, .002, .010])
    m.tube([(.011, a, b) for a, b in np.concatenate([rounded(ACC_H + .0055, (Z[0] - .0015, Z[1] + .0015), .031), rounded(ACC_H + .0055, (Z[0] - .0015, Z[1] + .0015), .031)[:1]])],
           [.0030] * 21, "Chrome", {}, 6)
    for k in range(7):                             # chrome fins
        x = .036 + .0185 * k
        box(m, V(x, -.150, Z[0] - .0065), V(x + .0085, .100, Z[0] + .002), "Chrome")
    box(m, V(.028, -.158, Z[0] - .0015), V(.158, .108, Z[0] + .002), "Black")
    quad(m, [V(.158, .120, Z[0] - .004), V(.030, .120, Z[0] - .004), V(.030, .150, Z[0] - .004), V(.158, .150, Z[0] - .004)], "Print", PLATE)
    box(m, V(.029, .119, Z[0] - .0036), V(.159, .151, Z[0] + .002), "Black")
    for k in range(5):
        box(m, V(.034 + .026 * k, .162, Z[0] - .006), V(.054 + .026 * k, .176, Z[0] + .002), "Ivory" if k != 2 else "Red")
    # keyboard: 24 white keys from the low end at the bottom... the thumb side is up at his chin
    kb0, kb1 = .176, .304
    box(m, V(kb0 - .004, -ACC_H, -.040), V(kb1 - .010, ACC_H, .052), "Pearl", .16)
    box(m, V(kb0 - .002, -ACC_H - .004, -.046), V(kb1, -ACC_H + .006, .054), "Chrome")
    box(m, V(kb0 - .002, ACC_H - .006, -.046), V(kb1, ACC_H + .004, .054), "Chrome")
    pitch = (2 * ACC_H - .014) / 23
    for k in range(23):
        y = -ACC_H + .007 + pitch * k
        box(m, V(kb0 + .004, y + .0005, -.0525), V(kb1 + .002, y + pitch - .0005, -.040), "Ivory")
        if k % 7 not in (2, 6) and k < 22:
            box(m, V(kb0 + .003, y + pitch - .0052, -.0600), V(kb0 + .076, y + pitch + .0052, -.0500), "Black")
    # the bass side moves with the shape key
    first = len(m.p)
    x0 = -CLOSED
    shell(m, [x0 - .118, x0 - .112, x0 - .098, x0 - .020, x0 - .007, x0 - .004], ACC_H + .004, Z, .030, "Pearl", (True, True), [.012, .003, 0, 0, .001, .006])
    m.tube([(x0 - .011, a, b) for a, b in np.concatenate([rounded(ACC_H + .0055, (Z[0] - .0015, Z[1] + .0015), .031), rounded(ACC_H + .0055, (Z[0] - .0015, Z[1] + .0015), .031)[:1]])],
           [.0030] * 21, "Chrome", {}, 6)
    for c in range(6):                             # buttons, in slanting rows
        for k in range(14):
            q = V(x0 - .118, -.150 + .0215 * k + .0045 * c, -.078 + .0135 * c)
            lathe(m, q, V(-1, 0, 0), [(0, .0042), (.0040, .0042), (.0052, .0030)], "Ivory" if (k + c) % 7 else "Red", 8, (False, True))
    m.tube(curve([(x0 - .100, .196, .030), (x0 - .150, .150, .030), (x0 - .160, 0, .030), (x0 - .150, -.150, .030), (x0 - .100, -.196, .030)], 24),
           [.020] * 24, "Strap", {}, 8, .14, V(1, 0, 0), tile=(1, .2))
    for y in (.186, -.186):
        lathe(m, V(x0 - .060, y * .9, Z[0] - .001), V(0, 0, -1), [(0, .012), (.004, .012), (.006, .008)], "Chrome", 16)
    open_shape = [None] * first + [bass_place(q, 1) - q for q in m.p[first:]]
    # bellows: folds between the two boxes
    folds, per = 15, 20
    rows0, rows1, ring_uv = [], [], []
    steps = folds * 2
    for j in range(steps + 1):
        s = j / steps
        deep = .0 if j % 2 else .016
        ring = rounded(ACC_H - deep, (Z[0] + .004 + deep, Z[1] - .004 - deep), .024 - .4 * deep)
        p = np.array([(.004 - (CLOSED + .000) * s, a, b) for a, b in ring])
        rows0.append(p)
        base = p.copy()                            # at rest between the treble box and the bass box
        flat0 = np.array([(0.004, a, b) for a, b in ring])
        flat1 = bass_place(np.array([(-CLOSED + .004, a, b) for a, b in ring]), 1)
        rows1.append(flat0 * (1 - s) + flat1 * s)
    p0, p1 = np.array(rows0), np.array(rows1)
    ring = np.concatenate([p0[0], p0[0][:1]])
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))]) / .10
    uv = np.stack(np.broadcast_arrays(u[None, :], (np.arange(steps + 1) * .18)[:, None]), 2)
    for j in range(steps):                         # every fold with its own sharp edge
        m.grid(p0[j:j + 2], "Bellows", {}, uv[j:j + 2], True, flip=True)
        open_shape.append((p1[j:j + 2] - p0[j:j + 2]).reshape(-1, 3))
    for j in range(1, steps, 2):                   # metal corners on the ridges
        for c in range(4):
            q0, q1 = p0[j, c * 5:c * 5 + 5], p1[j, c * 5:c * 5 + 5]
            k = len(m.p)
            m.tube(q0, [.0016] * 5, "Chrome", {}, 5)
            t = m.p[k]
            open_shape.append(t + np.repeat(q1 - q0, 5, axis=0) - t)
    delta = np.concatenate([np.zeros_like(q) if d is None else d for q, d in zip(m.p, open_shape)])
    return m, delta


def straps():
    """In the frame of the torso bone; built on the cardigan in the frame of build_henas.py and turned over."""
    base = V(0, .004, 1.12)

    def over(points, width, mat):
        m = Mesh()
        for pts in points:
            p = curve(pts, 40)
            side = np.gradient(p, axis=0)
            m.tube(p, [width] * 40, mat, {}, 8, .13, None, tile=(1, .2)) if False else ribbon(m, p, width, mat)
        for k in range(len(m.p)):                  # build frame (facing -Y, left +x) to Godot (facing -Z, right +x)
            q = m.p[k] - base
            m.p[k] = np.stack([-q[:, 0], q[:, 2], q[:, 1]], 1)
        return m

    def ribbon(m, p, width, mat):
        axis = V(0, .010, 0)
        tan = np.gradient(p, axis=0)
        tan /= np.linalg.norm(tan, axis=1)[:, None]
        rows = []
        for c, d in zip(p, tan):
            n = V(c[0], c[1] - .012, 0)
            up = float(fade((c[2] - 1.56) / .07))
            n = n / max(1e-6, np.linalg.norm(n)) * (1 - up) + V(0, 0, 1) * up
            n -= d * n.dot(d)
            n /= np.linalg.norm(n)
            b = np.cross(d, n)
            rows.append([c + b * width * e + n * o for e, o in ((-1, -.001), (-1, .004), (0, .0055), (1, .004), (1, -.001), (0, -.002))])
        rows = np.array(rows)
        uv = np.stack(np.broadcast_arrays(np.linspace(0, 1, 7)[None, :], np.linspace(0, 5, len(p))[:, None]), 2)
        m.grid(rows, mat, {}, uv, True, (True, True))
    both = []
    for s in (-1, 1):
        a = [on_torso(s * x, z, o) for x, z, o in ((.118, 1.250, .030), (.122, 1.330, .024), (.126, 1.420, .020), (.128, 1.500, .022), (.126, 1.560, .024))]
        a += [V(s * .125, -.040, 1.625), V(s * .124, .020, 1.644), V(s * .118, .075, 1.612), V(s * .108, .118, 1.520), V(s * .100, .134, 1.400), V(s * .110, .134, 1.300),
              V(s * .150, .085, 1.235), V(s * .182, .010, 1.215), V(s * .160, -.070, 1.215)]
        both.append(a)
    acc = over(both, .021, "Strap")
    g = [on_torso(x, z, .024) for x, z in ((-.150, 1.140), (-.110, 1.215), (-.060, 1.300), (-.005, 1.385), (.050, 1.470), (.098, 1.550))]
    g += [V(.118, -.030, 1.628), V(.122, .022, 1.643), V(.110, .080, 1.608), V(.060, .125, 1.490), V(-.020, .136, 1.360), V(-.100, .124, 1.230), V(-.168, .060, 1.130), V(-.190, -.010, 1.100)]
    return acc, over([g], .024, "GuitarStrap")


# ---------------------------------------------------------------- strings
def guitar_side():
    pts = [(-.262, .004), (-.258, .060), (-.238, .118), (-.200, .160), (-.150, .182), (-.095, .180), (-.040, .155), (.005, .126), (.045, .116), (.085, .122), (.125, .136),
           (.165, .136), (.195, .112), (.212, .070), (.217, .030), (.218, .004)]
    return curve(pts, 72)


def guitar():
    m = Mesh()
    side = guitar_side()
    outline_body(m, side, .098, "GuitarTop", "Mahogany", "Mahogany", .0015, lambda x, y: np.stack([y / .38 + .5, (x + .27) / .50], 2), "Ivory", .0026)
    # neck, fingerboard, frets
    x = np.linspace(.200, .545, 12)
    a = np.linspace(0, pi, 9)
    rows = np.array([[(q, -(.0275 - .0055 * (q - .2) / .345) * cos(t), .002 - (.022 - .003 * (q - .2) / .345) * sin(t)) for t in a] for q in x])
    m.grid(rows, "Mahogany", {}, np.stack([rows[..., 1] / .2, rows[..., 0] / .2], 2))
    m.tube([(.175, 0, -.050), (.205, 0, -.040), (.235, 0, -.020), (.262, 0, -.012)], [.027, .026, .021, .012], "Mahogany", {}, 14, 1.0, V(0, 1, 0))
    box(m, V(.105, -.0285, .0005), V(.547, .0285, .0070), "Ebony", .3)
    bridge, nut = -.112, .548
    for k in range(1, 19):
        q = nut - (nut - bridge) * (1 - 2 ** (-k / 12))
        if q > .110:
            box(m, V(q - .0009, -.0282, .0068), V(q + .0009, .0282, .0080), "Steel")
    for k in (3, 5, 7, 9):
        q = nut - (nut - bridge) * (1 - 2 ** (-(k - .5) / 12))
        disc(m, V(q, 0, .0074), V(0, 1, 0), V(-1, 0, 0), .0035, "Ivory", n=12)
    box(m, V(nut - .002, -.0275, .002), V(nut + .004, .0275, .0100), "Ivory")
    # head, bent back, with six machines
    t = math.radians(-13)
    turn = np.array([[cos(t), 0, -sin(t)], [0, 1, 0], [sin(t), 0, cos(t)]])
    at = V(nut, 0, 0)
    box(m, V(nut + .002, -.034, -.016), V(nut + .180, .034, .002), "Mahogany", .3, turn, at)
    for s in (-1, 1):
        box(m, V(nut + .030, s * .0165 - .006, .0021), V(nut + .155, s * .0165 + .006, .0026), "Black", .3, turn, at)
        for k in range(3):
            q = V(nut + .048 + .045 * k, 0, -.007)
            p = lambda a: (np.asarray(a, dtype=float) - at) @ turn.T + at
            m.tube([p(q + V(0, s * .034, 0)), p(q + V(0, s * .052, 0))], [.0030, .0030], "Steel", {}, 8)
            m.ball(p(q + V(0, s * .060, 0)), (.0085, .0100, .0050), "Ivory", {}, 10, 6)
            m.tube([p(V(q[0], s * .006, 0)), p(V(q[0], s * .027, 0))], [.0048, .0048], "Ivory", {}, 10)
    # bridge and strings
    box(m, V(bridge - .016, -.088, .000), V(bridge + .014, .088, .0085), "Ebony", .3)
    box(m, V(bridge - .001, -.036, .008), V(bridge + .002, .036, .0120), "Ivory")
    for k in range(6):
        y = (k - 2.5)
        end = (np.array(V(nut + .048 + .045 * (2 - abs(k - 2.5) + .5), .012 * math.copysign(1, y), .004)) - at) @ turn.T + at
        m.tube([(bridge - .010, y * .0112, .0090), (bridge, y * .0112, .0122), (nut, y * .0088, .0102), tuple(end)], [.00045 + .00012 * k] * 4,
               "Steel" if k > 2 else "Nylon", {}, 5)
    lathe(m, V(-.262, 0, -.049), V(-1, 0, 0), [(0, .006), (.006, .004), (.012, .0065), (.015, .004)], "Ivory", 12)
    return m


def violin_side():
    pts = [(.000, .004), (.004, .040), (.020, .076), (.050, .099), (.085, .104), (.115, .094), (.134, .082), (.1345, .0815), (.150, .062), (.180, .0545), (.210, .058),
           (.2295, .0740), (.230, .0745), (.250, .081), (.285, .084), (.320, .072), (.342, .046), (.352, .018), (.355, .004)]
    a = np.array(pts)
    return np.concatenate([curve(a[:7], 26), curve(a[7:12], 18), curve(a[12:], 26)])


def violin():
    m = Mesh()
    outline_body(m, violin_side(), .034, "ViolinTop", "ViolinBack", "ViolinBack", .015, lambda x, y: np.stack([y / .22 + .5, x / .36], 2), "ViolinBack", .0022)
    x = np.linspace(.345, .492, 8)
    a = np.linspace(0, pi, 9)
    rows = np.array([[(q, -(.0165 - .0045 * (q - .345) / .147) * cos(t), .010 - (.020 - .006 * (q - .345) / .147) * sin(t)) for t in a] for q in x])
    m.grid(rows, "ViolinBack", {}, np.stack([rows[..., 1] / .2, rows[..., 0] / .2], 2))
    m.tube([(.340, 0, -.022), (.356, 0, -.012), (.372, 0, -.002)], [.018, .016, .010], "ViolinBack", {}, 12, 1.0, V(0, 1, 0))
    # fingerboard: a cambered black strip over the belly
    x = np.linspace(.218, .490, 6)
    f = np.linspace(-1, 1, 7)
    rows = np.array([[(q, h * (.0205 - .0085 * (q - .218) / .272), .0125 + .0170 * (1 - (q - .218) / .272) + .0042 * (1 - h * h)) for h in f] for q in x])
    low = rows - V(0, 0, .006)
    flat = np.zeros((7, 6, 2))
    m.grid(rows.transpose(1, 0, 2), "Ebony", {}, flat)
    m.grid(low.transpose(1, 0, 2)[::-1], "Ebony", {}, flat)
    for k in (0, 6):
        m.grid(np.array([low[:, k], rows[:, k]]), "Ebony", {}, np.zeros((2, 6, 2)), flip=k == 6)
    # pegbox and scroll
    box(m, V(.490, -.0115, -.008), V(.560, .0115, .014), "ViolinBack", .2)
    s = np.linspace(0, 1, 34)
    ang = 4.4 * pi * s + pi * .5
    r = .0200 * (1 - s) ** .8 + .0045
    m.tube(np.stack([.574 + r * np.cos(ang) * -1, np.zeros(34), .000 - r * np.sin(ang) + .004], 1), .0070 * (1 - .45 * s), "ViolinBack", {}, 9)
    lathe(m, V(.574, -.020, .004), V(0, 1, 0), [(0, .003), (.003, .0075), (.037, .0075), (.040, .003)], "ViolinBack", 14)
    for k in range(4):
        side = 1 if k % 2 else -1
        q = V(.502 + .0145 * k, 0, .004)
        m.tube([q, q + V(0, side * .034, 0)], [.0036, .0040], "Ebony", {}, 8)
        m.ball(q + V(0, side * .042, 0), (.0085, .0100, .0034), "Ebony", {}, 10, 6)
    # bridge, tailpiece, chin rest, strings
    box(m, V(.1905, -.0195, .0145), V(.1930, .0195, .0440), "Maple", .2)
    m.tube([(.012, 0, .012), (.030, 0, .024), (.075, 0, .030), (.118, 0, .034)], [.0080, .0110, .0150, .0190], "Ebony", {}, 12, .32, V(0, 0, 1))
    m.ball(V(.030, .044, .0230), (.032, .034, .0075), "Ebony", {}, 20, 9)
    for k in range(4):
        y = 1.5 - k
        m.tube([(.112, y * .0085, .0385), (.1918, y * .0112, .0455 - .0015 * y * y * .6), (.490, y * .0055, .0175), (.512 + .012 * k, 0, .010)], [.0005 + .00012 * (3 - k)] * 4, "Steel", {}, 5)
    return m


def bow():
    m = Mesh()
    x = np.linspace(-.045, .690, 26)
    m.tube(np.stack([x, np.zeros(26), .0085 * ((x - .32) / .36) ** 2 - .0085], 1), .0043 - .0014 * np.linspace(0, 1, 26), "Pernambuco", {}, 8)
    box(m, V(-.010, -.0055, -.0230), V(.035, .0055, -.0010), "Ebony", .2)
    lathe(m, V(-.047, 0, .001), V(-1, 0, 0), [(0, .0045), (.012, .0045), (.014, .003)], "Steel", 10)
    m.tube([(.036, 0, .0005), (.090, 0, -.003)], [.0050, .0048], "Steel", {}, 10)
    m.tube([(.690, 0, .000), (.700, 0, -.010), (.698, 0, -.021)], [.0034, .0045, .0050], "Pernambuco", {}, 8)
    p = np.array([[(q, y, -.0205 + 0 * q) for y in (-.0050, .0050)] for q in np.linspace(.034, .698, 6)])
    m.grid(p, "Horsehair", {}, np.zeros((6, 2, 2)))
    return m


# ---------------------------------------------------------------- the trumpet
def trumpet():
    m = Mesh()
    lathe(m, V(0, 0, 0), V(1, 0, 0), [(.006, .0078), (.000, .0105), (.000, .0135), (.004, .0138), (.012, .0120), (.022, .0082), (.040, .0052), (.086, .0058)], "Silver", 20, (False, False))
    Z = .021
    lead = [V(.080, 0, -Z), V(.360, 0, -Z)]
    m.tube([V(.072, 0, -.0), V(.090, 0, -.0) + V(0, 0, -.004), V(.115, 0, -Z), V(.150, 0, -Z)], [.0062] * 4, "Brass", {}, 12)

    def bend(c, r, a0, a1, z, n=14):
        return [V(c[0] + r * cos(a), c[1] + r * sin(a), z) for a in np.linspace(a0, a1, n)]
    slide = [V(.140, 0, -Z), V(.340, 0, -Z)] + bend((.352, -.034), .034, pi / 2, -pi / 2, -Z) + [V(.330, -.068, -Z), V(.236, -.068, -Z * .6)]
    m.tube(slide, [.0060] * len(slide), "Brass", {}, 12)
    for q in (V(.285, 0, -Z), V(.330, 0, -Z), V(.285, -.068, -Z), V(.330, -.068, -Z)):
        lathe(m, q - V(.006, 0, 0), V(1, 0, 0), [(0, .0060), (.001, .0078), (.012, .0078), (.013, .0060)], "Silver", 14, (False, False))
    # from the first valve back round to the bell
    back = [V(.180, -.068, Z * .6), V(.110, -.068, Z)] + bend((.095, -.034), .034, -pi / 2, -3 * pi / 2, Z) + [V(.120, 0, Z), V(.230, 0, Z)]
    m.tube(back, [.0060] * len(back), "Brass", {}, 12)
    x = np.linspace(.225, .480, 34)
    f = (x - .225) / .255
    r = .0062 + .0060 * f + .0060 * f ** 3 + .043 * f ** 11
    rows = [(a - .225, b) for a, b in zip(x, r)]
    lathe(m, V(.225, 0, Z), V(1, 0, 0), rows, "Brass", 40, (False, False))
    lathe(m, V(.225, 0, Z), V(1, 0, 0), [(a, max(.004, b - .0010)) for a, b in rows][::-1], "BrassIn", 40, (False, False))
    m.tube([V(.480, .0612 * cos(a), Z + .0612 * sin(a)) for a in np.linspace(0, 2 * pi, 41)], [.0014] * 41, "Brass", {}, 6)
    # three valves with pearl buttons
    for k in range(3):
        q = V(.180 + .0265 * k, -.092, 0)
        lathe(m, q, V(0, 1, 0), [(-.010, .004), (-.008, .0085), (0, .0125), (.004, .0125), (.005, .0112), (.110, .0112), (.111, .0125), (.120, .0125), (.124, .0080)], "Silver", 18)
        lathe(m, q, V(0, 1, 0), [(.122, .0030), (.146, .0030)], "Silver", 8, (False, False))
        lathe(m, q, V(0, 1, 0), [(.146, .0075), (.149, .0088), (.152, .0085)], "Silver", 16)
        lathe(m, q, V(0, 1, 0), [(.1521, .0072), (.1530, .0060)], "PearlWhite", 16, (False, True))
        z = -.036 if k != 1 else .036              # valve slides
        long = (.030, .018, .055)[k]
        if k == 1:
            s = [q + V(0, .030, .010), q + V(0, .030, z)] + [q + V(0, .030 + .010 - .010 * cos(a), z + .010 * sin(a)) for a in np.linspace(.3, pi - .3, 6)] + [q + V(0, .050, z), q + V(0, .050, .010)]
        else:
            d = -1 if k == 0 else 1
            s = [q + V(d * .008, .034, 0), q + V(d * (.012 + long), .034, 0)] + [q + V(d * (.012 + long + .011 * sin(a)), .045 - .011 * cos(a), 0) for a in np.linspace(.3, pi - .3, 6)] + [q + V(d * (.012 + long), .056, 0), q + V(d * .008, .056, 0)]
        m.tube(s, [.0050] * len(s), "Brass", {}, 10)
    for q in (.155, .262):
        m.tube([V(q, 0, -Z), V(q, 0, Z)], [.0026, .0026], "Silver", {}, 8)
    m.tube([V(.262, .0065 + .012 - .012 * cos(a), -Z + .012 * sin(a)) for a in np.linspace(0, 1.6 * pi, 16)], [.0022] * 16, "Silver", {}, 7)
    return m


# ---------------------------------------------------------------- the stage
DECK = 1.12                                       # height of the boards of the trailer
BED = (2.15, -1.12, 1.18)                         # half its length, its edge to the public, its far edge
AXLES = (-1.36, 1.30)                             # the front one turns with the drawbar, which points to his left
WHEEL = .40
STAIRS = (2.24, -.86, -.06, 1.08)                 # first x, z from and to, how far they reach out
BALES = (((-1.55, -2.55), 14), ((-2.75, -2.05), -38))     # straw for the public to sit on: x, z, turned by


def paint(name, colour, seed, worn):
    """Old oil paint on steel: faded, streaked with rain, rust coming through."""
    n = 512
    cloud = noise(n, 5, seed)
    streak = noise(n, 60, seed + 1, (1, .06))
    speck = noise(n, 46, seed + 2)
    c = np.array(colour, dtype=float) * (1 + .07 * cloud + .05 * streak + .02 * noise(n, 220, seed + 3))[..., None]
    rust = np.clip((speck + .75 * cloud + .35 * streak - worn) * 2.4, 0, 1)[..., None]
    c = c * (1 - rust) + np.array([96, 52, 30.]) * (1 + .16 * noise(n, 150, seed + 4))[..., None] * rust
    return picture(name, np.clip(c, 0, 255))


def straw():
    n = 512
    f = .5 + .22 * noise(n, 210, 91, (1, 12)) + .15 * noise(n, 170, 92, (9, 1)) + .05 * noise(n, 8, 93)
    f = np.clip(f, 0, 1)[..., None]
    return picture("Sloma", np.array([128, 92, 40.]) * (1 - f) + np.array([232, 200, 122.]) * f)


def rotated(deg, axis):
    a = math.radians(deg)
    c, q = cos(a), sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -q], [0, q, c]], "y": [[c, 0, q], [0, 1, 0], [-q, 0, c]], "z": [[c, -q, 0], [q, c, 0], [0, 0, 1]]}[axis])


def side_board(m, a, b, out, turn=None, at=None):
    """A steel side of the box between the corners a and b (lower and upper), pressed ribs and hinges on the `out` side."""
    a, b = np.minimum(a, b), np.maximum(a, b)
    lie = 0 if b[0] - a[0] > b[2] - a[2] else 2
    k = 2 - lie
    box(m, a, b, "Burta", 1.1, turn, at)
    face = b[k] if out > 0 else a[k]
    h = b[1] - a[1]
    n = 9 if b[lie] - a[lie] > 3 else 5
    for y0, y1 in ((0, .045), (h - .045, h)):       # the rolled edges
        p, q = a.copy(), b.copy()
        p[1], q[1] = a[1] + y0, a[1] + y1
        p[k], q[k] = sorted((face, face + out * .016))
        box(m, p, q, "Burta", 1.1, turn, at)
    for i in range(n):                             # upright ribs
        c = a[lie] + (b[lie] - a[lie]) * (i + .5) / n
        p, q = a.copy(), b.copy()
        p[lie], q[lie] = c - .040, c + .040
        p[1], q[1] = a[1] + .055, b[1] - .055
        p[k], q[k] = sorted((face, face + out * .013))
        box(m, p, q, "Burta", 1.1, turn, at)


def tyre(m, c, out):
    """A farm wheel at c; `out` = +1 or -1, the side its rim is seen from."""
    d = V(0, 0, out)
    R, w = WHEEL, .118
    lathe(m, c, d, [(-w + .012, .235), (-w, .262), (-w - .004, .310), (-w + .010, .356), (-w + .040, R - .020), (0, R - .014), (w - .040, R - .020),
                    (w - .010, .356), (w + .004, .310), (w, .262), (w - .012, .235)], "Tyre", 44, (False, False))
    for i in range(20):                            # the lugs, set aslant
        for s in (-1, 1):
            g = 2 * pi * (i + (.5 if s > 0 else 0)) / 20
            t = rotated(math.degrees(g), "z") @ rotated(24 * s, "y")
            at = c + V(0, 0, s * .052)
            q = V(0, 0, 0)
            chunk = Mesh()
            box(chunk, V(-.017, R - .024, -.056), V(.017, R - .001, .056), "Tyre", .3)
            v = np.concatenate(chunk.p)
            v = v @ rotated(26 * s, "y").T @ rotated(math.degrees(g), "z").T + at
            m.add(v, chunk.faces, chunk.uv, "Tyre", {})
    lathe(m, c, d, [(w - .010, .240), (w + .004, .246), (w + .002, .226), (w - .030, .214), (w - .052, .180), (w - .040, .120), (w - .030, .080), (w - .030, .058)], "Rim", 36, (False, False))
    lathe(m, c, d, [(w - .034, .064), (w + .020, .060), (w + .030, .046), (w + .034, .010)], "Frame", 24, (False, True))
    lathe(m, c, d, [(-w + .010, .240), (-w + .030, .200), (-w + .034, .040)], "Rim", 30, (False, True))
    for i in range(6):
        g = 2 * pi * i / 6
        lathe(m, c + V(.092 * cos(g), .092 * sin(g), 0), d, [(w - .040, .012), (w - .018, .012), (w - .016, .006)], "Iron", 6, (False, True))


def trailer(m):
    """An old two-axle farm trailer. The side to the public hangs open, the stairs stand at the open tail."""
    X, Z0, Z1 = BED
    # boards of the floor
    n = 15
    w = (Z1 - Z0) / n
    for k in range(n):
        z = Z0 + w * k
        joint = rng.choice((-.72, 0, .72))
        for a, b in ((-X, joint - .002), (joint + .002, X)):
            h, t = rng.uniform(-.0030, .0020), rng.uniform(-.0012, .0012)
            turn = np.array([[cos(t), 0, sin(t)], [0, 1, 0], [-sin(t), 0, cos(t)]])
            box(m, V(a, DECK - .036 + h, z + .003), V(b, DECK + h, z + w - .003), rng.choice(("Plank", "Plank", "PlankGrey")), .9, turn, V((a + b) / 2, 0, z))
    # frame: edge, cross bars, two long beams
    y1 = DECK - .038
    for z in (Z0 + .004, Z1 - .054):
        box(m, V(-X, y1 - .090, z), V(X, y1, z + .050), "Frame", 1.1)
    for x in (-X + .004, X - .054):
        box(m, V(x, y1 - .090, Z0 + .054), V(x + .050, y1, Z1 - .054), "Frame", 1.1)
    for k in range(7):
        x = -X + .32 + (2 * X - .64) * k / 6
        box(m, V(x - .025, y1 - .070, Z0 + .054), V(x + .025, y1 - .002, Z1 - .054), "Frame", 1.1)
    for z in (-.40, .46):
        box(m, V(-X + .06, y1 - .210, z - .035), V(X - .06, y1 - .072, z + .035), "Frame", 1.1)
    # sides: the far one and the one over the drawbar are up, the near one and the tail hang down
    side_board(m, V(-X + .03, DECK + .012, Z1 + .004), V(X - .03, DECK + .50, Z1 + .028), -1)
    side_board(m, V(-X - .028, DECK + .012, Z0 + .03), V(-X - .004, DECK + .50, Z1 - .03), -1)
    side_board(m, V(-X + .03, DECK - .55, Z0 - .034), V(X - .03, DECK - .062, Z0 - .010), -1)
    side_board(m, V(X + .010, DECK - .55, Z0 + .03), V(X + .034, DECK - .062, Z1 - .03), 1)
    for x in (-X, X):                              # corner posts
        for z in (Z0, Z1):
            if x > 0 and z < 0:
                continue                           # taken out, it stood in the way of the stairs
            box(m, V(x - .030, y1 - .09, z - .030), V(x + .030, DECK + .53, z + .030), "Frame", 1.1)
            box(m, V(x - .034, DECK + .53, z - .034), V(x + .034, DECK + .545, z + .034), "Iron", .5)
    for x in (-1.45, -.5, .5, 1.45):               # hinges of the open side, and its catches
        m.tube([V(x - .06, DECK - .048, Z0 - .022), V(x + .06, DECK - .048, Z0 - .022)], [.014, .014], "Iron", {}, 10)
        box(m, V(x - .030, DECK - .115, Z0 - .042), V(x + .030, DECK - .045, Z0 - .034), "Iron", .5)
    for z in (-.75, 0, .75):
        m.tube([V(X + .022, DECK - .048, z - .05), V(X + .022, DECK - .048, z + .05)], [.013, .013], "Iron", {}, 10)
    for x in (-1.98, 1.98):                        # hooks on the hanging side, chains
        m.tube(curve([V(x, DECK - .53, Z0 - .040), V(x, DECK - .56, Z0 - .075), V(x, DECK - .52, Z0 - .080)], 10), [.006] * 10, "Iron", {}, 6)
    # wheels, axles, leaf springs
    for x in AXLES:
        m.tube([V(x, WHEEL, -.80), V(x, WHEEL, .86)], [.036, .036], "Frame", {}, 12)
        for z, out in ((-.80, -1), (.86, 1)):
            tyre(m, V(x, WHEEL, z), out)
        for z in (-.40, .46):
            for k in range(4):
                L = .44 - .085 * k
                u = np.linspace(-1, 1, 13)
                pts = [V(x + L * a, WHEEL + .070 + .016 * k + .17 * (L / .44) ** 2 * a * a, z) for a in u]
                m.tube(pts, [.030] * 13, "Iron", {}, 8, .28, V(0, 1, 0))
            box(m, V(x - .045, WHEEL - .045, z - .045), V(x + .045, WHEEL + .135, z + .045), "Iron", .5)
            for e in (-.44, .44):
                box(m, V(x + e - .022, WHEEL + .20, z - .032), V(x + e + .022, y1 - .20, z + .032), "Frame", .8)
    # turntable and drawbar
    x = AXLES[0]
    lathe(m, V(x, y1 - .262, .03), V(0, 1, 0), [(0, .30), (0, .37), (.024, .37), (.024, .30)], "Iron", 40, (False, False))
    lathe(m, V(x, y1 - .234, .03), V(0, 1, 0), [(0, .30), (0, .36), (.022, .36), (.022, .30)], "Frame", 40, (False, False))
    eye = V(-3.42, .47, .03)
    for z in (-.36, .42):
        m.tube([V(x - .05, WHEEL + .10, z), V(x - .62, WHEEL + .11, z), eye + V(.18, .012, math.copysign(.035, z - .03))], [.034, .034, .030], "Frame", {}, 12)
    m.tube([V(x - .62, WHEEL + .11, -.36), V(x - .62, WHEEL + .11, .42)], [.026, .026], "Frame", {}, 10)
    g = np.linspace(0, 2 * pi, 25)
    m.tube([eye + V(.055 * cos(a), 0, .055 * sin(a)) for a in g], [.018] * 25, "Iron", {}, 10)
    m.tube([eye + V(.055, 0, 0), eye + V(.24, .012, 0)], [.024, .034], "Iron", {}, 12)
    for k, (a, b) in enumerate(((.0, .15), (.15, .30), (.30, .445))):        # blocks of wood under the drawbar
        t = (6, -9, 4)[k]
        box(m, eye + V(.22, a - .47, -.17), eye + V(.40, b - .47 - .004, .17), "PlankDark", .7, rotated(t, "y"), eye + V(.31, 0, 0))
    for e, f in ((-1, 0), (1, 180)):               # wedges at the rear wheel
        c = V(AXLES[1] + e * (WHEEL + .02), 0, -.80)
        v = np.array([[0, 0, -.08], [.24, 0, -.08], [0, .16, -.08], [0, 0, .08], [.24, 0, .08], [0, .16, .08]], dtype=float)
        v[:, 0] = c[0] + e * (.10 - v[:, 0]) if e > 0 else c[0] - .10 + v[:, 0]
        v[:, 1:] += c[1:]
        fs = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
        if e < 0:
            v[:, 0] = c[0] - .10 + (.24 - (v[:, 0] - (c[0] - .10)))
            fs = [tuple(reversed(q)) for q in fs]
        fs = [tuple(reversed(q)) for q in fs]
        for q in fs:
            m.add(v[list(q)], [tuple(range(len(q)))], [[(v[i][0] * 2, v[i][1] * 2 + v[i][2]) for i in q]], "PlankDark", {})
    # lamps and reflectors at the tail, amber ones along the open side
    for z in (Z0 + .16, Z1 - .16):
        c = V(X + .050, DECK - .20, z)
        a = [c + V(0, .085, 0), c + V(0, -.055, .080), c + V(0, -.055, -.080)]
        m.add(np.array(a), [(0, 1, 2)], [[(0, 0), (1, 0), (.5, 1)]], "LampRed", {})
        lathe(m, V(X + .034, DECK - .36, z), V(1, 0, 0), [(0, .046), (.030, .046), (.044, .030)], "LampRed", 20, (False, True))
    for x in (-1.75, 0, 1.75):
        lathe(m, V(x, DECK - .30, Z0 - .047), V(0, 0, -1), [(0, .034), (.010, .032)], "LampAmber", 18, (False, True))
    # stairs of planks, with a rail
    x0, z0, z1, long = STAIRS
    n = 4
    for k in range(n):
        y = DECK * (k + 1) / (n + 1)
        x = x0 + long * (n - 1 - k) / n
        box(m, V(x - .015, y - .040, z0 + .035), V(x + long / n + .015, y, z1 - .035), ("Plank", "PlankGrey")[k % 2], .9)
    slope = math.degrees(math.atan2(DECK * n / (n + 1), long))
    for z in (z0, z1 - .035):
        a, b = V(x0 + long + .06, 0, z), V(x0 - .02, DECK * n / (n + 1) + .06, z)
        v = np.array([a + V(0, 0, 0), a + V(-.20, 0, 0), b + V(0, -.17, 0), b + V(0, .03, 0), a + V(0, .10, 0)])
        v2 = v + V(0, 0, .035)
        fan = tuple(range(5))
        for q, f in ((v, fan), (v2, tuple(reversed(fan)))):
            m.add(q, [f], [[(q[i][1] / .9, q[i][0] / .9) for i in f]], "PlankDark", {})
        for i in fan:
            j = (i + 1) % 5
            e = np.array([v[j], v[i], v2[i], v2[j]])
            m.add(e, [(0, 1, 2, 3)], [[(0, 0), (0, .5), (.05, .5), (.05, 0)]], "PlankDark", {})
    z = z1 + .012
    for x, y in ((x0 + .05, DECK * .8), (x0 + long - .08, .16)):
        box(m, V(x - .025, y - .14, z - .020), V(x + .025, y + .92, z + .020), "PlankDark", .9)
    m.tube([V(x0 - .02, DECK * .8 + .95, z), V(x0 + long, .16 + .87, z)], [.024, .024], "Plank", {}, 10)
    # bales of straw for the public
    for (x, z), deg in BALES:
        t = rotated(deg, "y")
        at = V(x, 0, z)
        box(m, at + V(-.44, 0, -.23), at + V(.44, .37, .23), "Straw", .5, t, at)
        for e in (-.20, .20):
            ring = [at + (t @ V(e, y, q)) for y, q in ((.0, -.233), (.373, -.233), (.373, .233), (.0, .233))]
            m.tube(ring, [.004] * 4, "Rope", {}, 5)
        for k in range(70):                        # stalks sticking out
            u, f = rng.random(), rng.choice((0, 1, 2, 3))
            c = {0: V(-.44 + .88 * u, .37, rng.uniform(-.23, .23)), 1: V(-.44 + .88 * u, rng.uniform(.02, .36), -.23), 2: V(-.44 + .88 * u, rng.uniform(.02, .36), .23),
                 3: V(rng.choice((-.44, .44)), rng.uniform(.02, .36), rng.uniform(-.22, .22))}[f]
            e = V(rng.gauss(0, .035), rng.uniform(-.02, .05), rng.gauss(0, .035))
            m.tube([at + t @ c, at + t @ (c + e)], [.0022, .0014], "StrawStalk", {}, 4)


def stage():
    m = Mesh()
    trailer(m)
    X, Z0, Z1 = BED
    # poles bolted to the far side, banner, bunting
    H = DECK - .15
    PX, PZ, top = 1.92, Z1 + .075, 3.28 + H
    for s in (-1, 1):
        lean = V(s * .022, 0, .02)
        m.tube([V(s * PX, DECK - .16, PZ), V(s * PX, 1.6 + H, PZ) + lean * .4, V(s * PX, top, PZ) + lean], [.043, .039, .034], "Pole", {}, 14, tile=(1, .6))
        lathe(m, V(s * PX, top, PZ) + lean, V(0, 1, 0), [(0, .034), (.01, .046), (.045, .046), (.07, .020)], "Red", 14)
        for y in (DECK + .10, DECK + .40):         # clamps
            lathe(m, V(s * PX, y, PZ), V(0, 1, 0), [(-.022, .044), (-.022, .050), (.022, .050), (.022, .044)], "Iron", 16, (False, False))
            box(m, V(s * PX - .075, y - .022, Z1 + .026), V(s * PX + .075, y + .022, Z1 + .036), "Iron", .5)
    cols, rows = 61, 17
    u, v = np.meshgrid(np.linspace(0, 1, cols), np.linspace(0, 1, rows))
    x = (u - .5) * 3.52
    sag = .055 * (1 - (2 * u - 1) ** 2)
    y = 2.27 + H + .93 * v - sag * (.55 + .45 * v) + .010 * np.sin(u * 40) * (1 - v)
    z = PZ - .050 - .040 * np.sin(u * 13 + v * 2.4) * (1 - .5 * v) * np.clip(np.minimum(u, 1 - u) * 9, 0, 1) - .020 * np.sin(u * 31 - v * 5) * np.clip(np.minimum(u, 1 - u) * 9, 0, 1)
    p = np.stack([-x, y, z], 2)                    # read from the front, that is from -z
    r = BANNER
    m.grid(p, "Print", {}, np.stack([r[0] + (r[2] - r[0]) * u, r[1] + (r[3] - r[1]) * v], 2))
    m.grid(p + V(0, 0, .004), "BannerBack", {}, np.stack([u, v], 2), flip=True)
    for cx, side in ((0, 1), (cols - 1, -1)):      # laced to the poles
        for j in (0, rows // 2, rows - 1):
            q = p[j, cx]
            m.tube([q, V(math.copysign(PX, q[0]), q[1] + .02, PZ - .03), V(math.copysign(PX + .045, q[0]), q[1] + .02, PZ + .01)], [.004] * 3, "Rope", {}, 6)
    line = np.array([V(a * PX, 3.25 + H - .13 * (1 - a * a), PZ - .06 * 0 - .02) for a in np.linspace(-1, 1, 30)])
    m.tube(line, [.0035] * 30, "Rope", {}, 5)
    for k in range(22):
        a = -1 + 2 * (k + .5) / 22
        c = V(a * PX, 3.25 + H - .13 * (1 - a * a), PZ - .02)
        sway = rng.uniform(-.05, .02)
        m.add(np.array([c + V(.055, 0, 0), c + V(-.055, 0, 0), c + V(rng.uniform(-.01, .01), -.135, sway)]), [(0, 1, 2)], [[(0, 1), (1, 1), (.5, 0)]], ("Red", "Cream", "Gold", "Blue")[k % 4], {})
    # the horn loudspeaker on the pole ("szczekaczka")
    o = V(-PX, 2.02 + H, PZ - .06)
    d = V(.20, -.10, -1)
    lathe(m, o, d, [(-.05, .050), (.03, .055), (.06, .040), (.12, .046), (.20, .075), (.28, .125), (.33, .180), (.345, .196), (.350, .196)], "Horn", 30, (True, False))
    lathe(m, o, d, [(.349, .190), (.33, .172), (.28, .118), (.20, .068), (.10, .036)], "HornIn", 30, (False, True))
    lathe(m, o, d, [(.10, .034), (.21, .034), (.235, .020)], "Horn", 18)
    m.tube([o + V(0, -.06, .02), V(-PX, 1.93 + H, PZ)], [.012, .012], "Iron", {}, 8)
    # bass drum with the band's name, pedal, snare, cymbal
    D = V(1.02, DECK + .30, .62)
    f = V(.16, 0, -1)
    f /= np.linalg.norm(f)
    side = np.cross(-f, V(0, 1, 0))                # to the right for somebody looking at the skin
    lathe(m, D, f, [(-.18, .278), (-.165, .288), (.165, .288), (.18, .278)], "DrumRed", 44, (False, False))
    for e, sgn in ((-.182, -1), (.182, 1)):
        lathe(m, D, f, [(e - .016, .294), (e - .014, .303), (e + .014, .303), (e + .016, .294)], "Chrome", 44, (False, False))
        lathe(m, D, f, [(e + .010 * sgn, .300), (e + .010 * sgn, .279)] if sgn > 0 else [(e - .010, .279), (e - .010, .300)], "Chrome", 44, (False, False))
    disc(m, D + f * .183, side, V(0, 1, 0), .283, "Print", DRUM)
    disc(m, D - f * .183, -side, V(0, 1, 0), .283, "Cream")
    for k in range(8):
        a = 2 * pi * (k + .5) / 8
        q = D + .306 * (cos(a) * side + sin(a) * V(0, 1, 0))
        m.tube([q - f * .17, q + f * .17], [.004, .004], "Chrome", {}, 6)
        box(m, q - V(.010, .010, .022), q + V(.010, .010, .022), "Chrome")
    for s in (-1, 1):
        m.tube([D + side * s * .24 - V(0, .16, 0), D + side * s * .36 - V(0, .298, 0) + f * .10], [.007, .006], "Chrome", {}, 8)
    S = V(.60, DECK + .66, .86)
    lathe(m, S, V(.06, 1, -.05), [(-.07, .176), (-.065, .180), (.065, .180), (.072, .176)], "DrumRed", 36, (True, False))
    for e in (-.062, .064):
        lathe(m, S, V(.06, 1, -.05), [(e - .010, .180), (e - .008, .187), (e + .008, .187), (e + .010, .180)], "Chrome", 36, (False, False))
    t = V(.06, 1, -.05) / np.linalg.norm(V(.06, 1, -.05))
    a, b = np.cross(t, V(0, 0, 1)), None
    a /= np.linalg.norm(a)
    disc(m, S + t * .070, np.cross(t, a) * -1, np.cross(t, np.cross(t, a) * -1), .178, "Cream")
    for k in range(3):
        g = 2 * pi * k / 3 + .4
        m.tube([S - V(0, .10, 0), S - V(0, .36, 0), V(S[0] + .24 * cos(g), DECK + .01, S[2] + .24 * sin(g))], [.008, .008, .007], "Chrome", {}, 8)
        m.tube([S - V(0, .16, 0), S - V(0, .075, 0) + V(.15 * cos(g), 0, .15 * sin(g))], [.006, .006], "Chrome", {}, 8)
    C = V(1.42, DECK + 1.02, .92)
    m.tube([C, V(C[0], DECK + .20, C[2])], [.008, .010], "Chrome", {}, 8)
    for k in range(3):
        g = 2 * pi * k / 3
        m.tube([V(C[0], DECK + .32, C[2]), V(C[0] + .22 * cos(g), DECK + .01, C[2] + .22 * sin(g))], [.008, .006], "Chrome", {}, 8)
    lathe(m, C, V(-.12, 1, -.16), [(-.004, .228), (.000, .230), (.006, .205), (.016, .090), (.020, .055), (.036, .030), (.040, .004)], "Bronze", 40, (True, True))
    # amplifier, with the violin case on it
    A = V(-1.18, DECK, .74)
    box(m, A - V(.33, 0, .15), A + V(.33, .50, .15), "Tolex", .3)
    quad(m, [A + V(.300, .035, -.152), A + V(-.300, .035, -.152), A + V(-.300, .465, -.152), A + V(.300, .465, -.152)], "Print", AMP)
    for s in (-1, 1):
        for h in (.012, .488):
            m.ball(A + V(s * .322, h, -.142), (.020, .020, .020), "Chrome", {}, 10, 6)
    m.tube([A + V(-.09, .500, 0), A + V(-.07, .530, 0), A + V(.07, .530, 0), A + V(.09, .500, 0)], [.010] * 4, "Black", {}, 8, .5, V(0, 1, 0))
    # stool for the accordion
    T = V(-.98, DECK, -.22)
    lathe(m, T + V(0, .44, 0), V(0, 1, 0), [(-.030, .165), (-.026, .178), (-.004, .180), (0, .172)], "PlankDark", 32)
    for k in range(4):
        g = pi / 4 + k * pi / 2
        m.tube([T + V(.12 * cos(g), .415, .12 * sin(g)), T + V(.19 * cos(g), 0, .19 * sin(g))], [.018, .014], "PlankDark", {}, 10)
        h = g + pi / 2
        m.tube([T + V(.158 * cos(g), .20, .158 * sin(g)), T + V(.158 * cos(h), .20, .158 * sin(h))], [.009, .009], "PlankDark", {}, 8)
    # stand for the guitar
    G = V(.98, DECK, -.14)
    m.tube([G + V(0, .62, .20), G + V(0, .30, .10), G + V(0, .02, .02)], [.009, .010, .010], "Black", {}, 8)
    for s in (-1, 1):
        m.tube([G + V(0, .22, .075), G + V(s * .20, .012, -.10)], [.009, .008], "Black", {}, 8)
        m.tube([G + V(s * .02, .215, .07), G + V(s * .11, .195, .03), G + V(s * .11, .190, -.095), G + V(s * .11, .225, -.105)], [.008] * 4, "Black", {}, 8)
    m.tube([G + V(0, .22, .075), G + V(0, .012, .30)], [.009, .008], "Black", {}, 8)
    m.tube([G + V(-.045, .64, .17), G + V(-.04, .63, .205), G + V(.04, .63, .205), G + V(.045, .64, .17)], [.007] * 4, "Black", {}, 8)
    # a crate at the front: suitcase with cassettes, price card
    K = V(-.98, DECK, -.86)
    for h in (0, .10, .20):
        box(m, K + V(-.30, h + .01, -.18), K + V(.30, h + .085, -.165), "Plank", .9)
        box(m, K + V(-.30, h + .01, .165), K + V(.30, h + .085, .18), "PlankGrey", .9)
        for s in (-1, 1):
            box(m, K + V(s * .30 - .008, h + .01, -.165), K + V(s * .30 + .008, h + .085, .165), "Plank", .9)
    box(m, K + V(-.30, .285, -.18), K + V(.30, .30, .18), "PlankGrey", .9)
    q = K + V(0, .30, .01)
    box(m, q + V(-.24, 0, -.15), q + V(.24, .012, .15), "Suitcase", .3)
    for s in (-1, 1):
        box(m, q + V(s * .24 - .006, 0, -.15), q + V(s * .24 + .006, .075, .15), "Suitcase", .3)
        box(m, q + V(-.24, 0, s * .15 - .006), q + V(.24, .075, s * .15 + .006), "Suitcase", .3)
    t = math.radians(14)
    turn = np.array([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]])
    at = q + V(0, .07, .156)
    box(m, at + V(-.246, 0, 0), at + V(.246, .31, .014), "Suitcase", .3, turn, at)
    box(m, at + V(-.232, .012, -.003), at + V(.232, .298, .001), "Lining", .3, turn, at)
    pt = lambda x, y, z: (V(x, y, z)) @ turn.T + at
    for x in (-.115, .115):
        quad(m, [pt(x + .100, .065, -.006), pt(x - .100, .065, -.006), pt(x - .100, .190, -.006), pt(x + .100, .190, -.006)] if x < 0 else
             [pt(x + .100, .055, -.006), pt(x - .100, .055, -.006), pt(x - .100, .182, -.006), pt(x + .100, .182, -.006)], "Print", TAPE if x < 0 else CARD)
    for k in range(7):                             # cassettes standing in a row and a few lying about
        x = -.205 + .058 * k
        lean = rng.uniform(-.10, .25)
        t2 = np.array([[1, 0, 0], [0, cos(-.35 - lean * .3), -sin(-.35 - lean * .3)], [0, sin(-.35 - lean * .3), cos(-.35 - lean * .3)]])
        c0 = q + V(x + .028, .014, .020 - .010 * (k % 2))
        box(m, c0 + V(-.0545, 0, 0) * .5, c0 + V(.0545 * .5, .070, .016), "TapeBox", .3, t2, c0)
        a = [(V(sx * .027, hy, -.0006)) @ t2.T + c0 for sx, hy in ((1, .002), (-1, .002), (-1, .068), (1, .068))]
        quad(m, a, "Print", TAPE)
    for x, z, g in ((-.13, -.085, .3), (.03, -.095, -.2), (.15, -.08, .5)):
        c0 = q + V(x, .012, z)
        ry = np.array([[cos(g), 0, sin(g)], [0, 1, 0], [-sin(g), 0, cos(g)]])
        box(m, c0 + V(-.054, 0, -.034), c0 + V(.054, .016, .034), "TapeBox", .3, ry, c0)
        quad(m, [(V(a, .0166, b)) @ ry.T + c0 for a, b in ((.052, -.032), (-.052, -.032), (-.052, .032), (.052, .032))], "Print", TAPE)
    # poster board leaning against the open side
    P = V(.42, 0, Z0 - .335)
    t = math.radians(17)
    turn = np.array([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]])
    box(m, P + V(-.29, .02, 0), P + V(.29, .86, .014), "PlankGrey", .9, turn, P)
    quad(m, [(V(a, b, -.002)) @ turn.T + P for a, b in ((.268, .045), (-.268, .045), (-.268, .835), (.268, .835))], "Print", POSTER)
    # microphone on a stand, to his left so that the instruments have room, and its cable
    M = V(-.56, DECK, -.62)
    lathe(m, M, V(0, 1, 0), [(0, .135), (.010, .135), (.022, .100), (.030, .020)], "Iron", 28)
    m.tube([M + V(0, .02, 0), M + V(0, 1.42, 0)], [.0095, .0080], "Chrome", {}, 10)
    head = M + V(0, 1.50, .02)
    lathe(m, head - V(0, .085, -.012), V(0, 1, -.15), [(0, .014), (.05, .020), (.060, .034), (.072, .038)], "Chrome", 20)
    m.ball(head + V(0, .035, 0), (.040, .040, .046), "MicGrille", {}, 20, 12)
    for k in range(5):
        a = -1.0 + .5 * k
        m.tube([head + V(.0405 * cos(a) * cos(g), .035 + .047 * sin(a), .0405 * cos(a) * sin(g)) for g in np.linspace(0, 2 * pi, 25)], [.0022] * 25, "Chrome", {}, 5)
    m.tube(curve([M + V(0, 1.40, .02), M + V(.02, 1.0, .03), M + V(-.015, .5, .025), M + V(.02, .03, .05), V(-.62, DECK + .008, -.10), V(-.40, DECK + .008, .30), V(-.75, DECK + .008, .55), A + V(.10, .43, -.17)], 60),
           [.0040] * 60, "Black", {}, 6)
    m.tube(curve([A + V(-.10, .30, .16), V(-1.50, DECK + .02, 1.08), V(-PX + .10, DECK + .54, Z1 - .03), V(-PX + .045, 1.6 + H, PZ - .04), o + V(0, -.02, .05)], 40), [.0045] * 40, "Black", {}, 6)
    return m, G, T, A, M


# ---------------------------------------------------------------- writing
def place(name, m, key=None):
    p = np.concatenate(m.p)
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1).tolist(), [], m.faces)
    names = list(dict.fromkeys(m.mat))
    for k in names:
        me.materials.append(mats[k])
    index = {k: i for i, k in enumerate(names)}
    me.polygons.foreach_set("material_index", [index[k] for k in m.mat])
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    uv = me.uv_layers.new(name="UV")
    uv.data.foreach_set("uv", np.array([c for f in m.uv for c in f], dtype=np.float32).ravel())
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    if key:
        q = p + key[1]
        ob.shape_key_add(name="Basis")
        k = ob.shape_key_add(name=key[0])
        k.value = 0
        k.data.foreach_set("co", np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1).astype(np.float32).ravel())
    print("%-12s %6d verts %6d faces" % (name, len(p), len(m.faces)))
    return ob


def marker(name, at, x=(1, 0, 0), y=(0, 1, 0)):
    """An empty with the given x and y axes, all in Godot terms."""
    from mathutils import Matrix
    x = np.array(x, dtype=float)
    x /= np.linalg.norm(x)
    y = np.array(y, dtype=float)
    y -= x * y.dot(x)
    y /= np.linalg.norm(y)
    z = np.cross(x, y)
    c = lambda v: np.array([v[0], -v[2], v[1]])
    # Godot axes (x, y, z) are Blender (x, z, -y)
    m = np.stack([c(x), -c(z), c(y)], 1)
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    w = np.eye(4)
    w[:3, :3], w[:3, 3] = m, c(np.array(at, dtype=float))
    ob.matrix_world = Matrix(w.tolist())


def scena_materials():
    sheet = bpy.data.images.load(os.path.join(ROOT, "textures", "henas_druk.png"))
    material("Print", rough=.75, image=sheet)
    material("Pearl", rough=.20, image=pearl())
    material("Bellows", rough=.7, image=bellows_cloth())
    material("GuitarTop", rough=.22, image=guitar_top())
    material("ViolinTop", rough=.28, image=violin_top())
    material("ViolinBack", rough=.28, image=wood("SkrzypceWood", (150, 66, 28), (104, 38, 14), 40, 256, 81))
    material("Mahogany", rough=.30, image=wood("GitaraWood", (120, 52, 28), (74, 26, 14), 30, 256, 83))
    material("Burta", rough=.62, image=paint("ScenaBurta", (74, 106, 110), 101, 2.1))
    material("Frame", rough=.60, image=paint("ScenaRama", (118, 34, 28), 111, 1.9))
    material("Straw", rough=.95, image=straw())
    material("Plank", rough=.9, image=wood("ScenaPlank", (152, 130, 100), (104, 84, 62), 18, 512, 85))
    for n, c, r, k in [("Chrome", (.66, .66, .66), .18, 1.), ("Steel", (.60, .60, .58), .3, 1.), ("Silver", (.74, .71, .64), .16, 1.), ("Brass", (.76, .50, .17), .20, 1.),
                       ("BrassIn", (.52, .32, .10), .34, 1.), ("Bronze", (.62, .40, .16), .30, 1.), ("Iron", (.05, .05, .05), .6, .5), ("Black", (.012, .012, .013), .4, 0.),
                       ("Ivory", (.72, .67, .54), .28, 0.), ("Red", (.38, .020, .022), .5, 0.), ("Cream", (.66, .58, .42), .7, 0.), ("Gold", (.58, .31, .05), .7, 0.),
                       ("Blue", (.045, .10, .24), .7, 0.), ("Strap", (.030, .016, .010), .55, 0.), ("GuitarStrap", (.16, .032, .022), .8, 0.), ("Ebony", (.014, .011, .010), .35, 0.),
                       ("Nylon", (.70, .66, .56), .3, 0.), ("Maple", (.52, .34, .16), .5, 0.), ("Pernambuco", (.15, .040, .014), .3, 0.), ("Horsehair", (.72, .68, .56), .7, 0.),
                       ("PearlWhite", (.80, .79, .74), .12, 0.), ("DrumRed", (.30, .012, .016), .18, 0.), ("Tolex", (.030, .028, .026), .85, 0.), ("Horn", (.34, .36, .33), .55, .1),
                       ("HornIn", (.16, .17, .16), .7, .1), ("Rope", (.36, .28, .17), .95, 0.), ("BannerBack", (.24, .030, .030), .95, 0.), ("Suitcase", (.12, .052, .022), .5, 0.),
                       ("Lining", (.32, .20, .10), .9, 0.), ("TapeBox", (.06, .055, .055), .3, 0.), ("MicGrille", (.38, .38, .37), .35, 1.),
                       ("Tyre", (.026, .025, .024), .92, 0.), ("Rim", (.50, .42, .26), .55, 0.), ("LampRed", (.42, .008, .010), .22, 0.), ("LampAmber", (.60, .20, .010), .25, 0.),
                       ("StrawStalk", (.60, .46, .20), .9, 0.)]:
        material(n, c, r, k, two_sided=n in ("Red", "Cream", "Gold", "Blue", "Horsehair"))
    for n, c in (("PlankDark", (.42, .34, .28)), ("PlankGrey", (.80, .76, .70)), ("Pole", (.80, .78, .74))):
        material(n, rough=.92, image=wood("Scena" + n, tuple(168 * k for k in c), tuple(104 * k for k in c), 14, 256, hash(n) % 97 if False else 80 + len(n)))


def wipe():
    for ob in list(scene.objects):
        bpy.data.objects.remove(ob, do_unlink=True)


def write_file(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), export_format="GLB", export_yup=True, export_animations=False)


def look(folder, name, cams):
    os.makedirs(folder, exist_ok=True)
    scene.render.engine = "BLENDER_EEVEE"
    if not scene.world:
        world = bpy.data.worlds.new("W")
        scene.world = world
        world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.46, .50, .55, 1)
    scene.view_settings.view_transform = "Khronos PBR Neutral"
    tools = []
    for azimuth, elevation, energy in [(-35, 38, 2.6), (55, 12, .7), (165, 45, 1.3)]:
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.energy = energy
        sun.rotation_euler = (math.radians(elevation - 90), 0, math.radians(azimuth))
        scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    from mathutils import Vector
    for k, (eye, aim, lens, size, up) in enumerate(cams):
        e, a = Vector((eye[0], -eye[2], eye[1])), Vector((aim[0], -aim[2], aim[1]))
        cam.location = e
        cam.rotation_euler = (a - e).to_track_quat("-Z", up).to_euler()
        cam.data.lens = lens
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = os.path.join(folder, "%s_%d.png" % (name, k))
        bpy.ops.render.render(write_still=True)


def build_all():
    folder = ARGS[ARGS.index("--render") + 1] if "--render" in ARGS else None
    scena_materials()
    acc, delta = accordion()
    parts = {"Akordeon": acc, "Gitara": guitar(), "Skrzypce": violin(), "Smyczek": bow(), "Trabka": trumpet()}
    parts["AkordeonPas"], parts["GitaraPas"] = straps()
    for name, m in parts.items():
        place(name, m, ("Open", delta) if name == "Akordeon" else None)
    write_file("instrumenty.glb")
    if folder:
        ob = bpy.data.objects
        lay = {"Akordeon": (-.35, 0, .3), "Gitara": (.1, 0, .12), "Skrzypce": (.1, 0, -.22), "Smyczek": (.1, 0, -.42), "Trabka": (-.55, 0, -.25)}
        for name in parts:
            ob[name].hide_render = name not in lay
            if name in lay:
                x, y, z = lay[name]
                ob[name].location = (x, 0, z)
        ob["Akordeon"].data.shape_keys.key_blocks["Open"].value = 0
        cams = [((0, 0, -3.2), (0, 0, 0), 60, (1200, 800), "Y")]
        for name in ("Gitara", "Skrzypce", "Smyczek"):   # their tops look at +z: turn them to the camera at -z
            ob[name].rotation_euler = (0, 0, pi)
            ob[name].location.x += .45
        look(folder, "instr", cams)
        ob["Akordeon"].data.shape_keys.key_blocks["Open"].value = 1
        for name in ("Gitara", "Skrzypce", "Smyczek", "Trabka"):
            ob[name].hide_render = True
        look(folder, "akordeon", [((.5, .45, -1.3), (-.38, .28, 0), 45, (900, 700), "Y"), ((-1.6, .4, -.5), (-.5, .28, 0), 50, (700, 700), "Y")])
    wipe()
    m, G, T, A, M = stage()
    place("Scena", m)
    lean = math.radians(16)                        # guitar upright on its stand, top to the public (-z)
    n = V(0, cos(lean), sin(lean))
    marker("Rest_Gitara", G + V(0, .205, -.065) + n * .262 + V(0, 0, -.010), n, V(1, 0, 0))
    marker("Rest_Akordeon", T + V(.02, .44 + ACC_H + .006, 0), V(1, 0, 0), V(0, 1, 0))
    marker("Rest_Skrzypce", A + V(.24, .536, .02), V(-1, 0, .12), V(.12, 0, 1))
    marker("Rest_Smyczek", A + V(.32, .522, -.100), V(-1, 0, .03), V(0, 0, 1))
    marker("Rest_Trabka", V(.60, DECK + .480, .86 - .36) + V(-.10, 0, -.02), V(0, -1, 0), V(0, 0, -1))
    marker("Mikrofon", M + V(0, 1.535, .02))
    write_file("scena.glb")
    if folder:
        look(folder, "scena", [((.6, 1.7, -8.6), (0, 2.0, .2), 32, (1200, 800), "Y"), ((-5.4, 1.7, -4.6), (-1.0, 1.0, 0), 34, (1000, 800), "Y"),
                               ((5.6, 1.7, -3.4), (1.0, 1.0, .1), 34, (1000, 800), "Y"), ((3.2, 1.6, 6.4), (0, 1.4, .3), 34, (1000, 800), "Y")])


build_all()
