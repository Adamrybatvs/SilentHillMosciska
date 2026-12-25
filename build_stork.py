"""Build the night stork that sits on the roofs: a plucked, starved body on red legs that end in hands, wings that are somebody's
arms with rotten flight feathers, a neck of nearly two metres and a human head that a bill has grown out of. The bundle it brings is
inside its belly. The tools (distance fields, hair, export) are build_spider.py's and build_centipede.py's. Run each part on its own:
    blender -b --factory-startup -P build_stork.py -- --part=body|legs|wings|neck|head|textures      (they can run side by side)

Writes godot/characters/stork/body.glb   Trunk (origin between the hips)
       godot/characters/stork/legs.glb   LegR (it stands on this one), LegL (its hand hangs down); origin on the roof
       godot/characters/stork/wings.glb  ArmL, ArmR (shoulder to elbow), ForeL, ForeR (elbow to finger tips)
       godot/characters/stork/neck.glb   Neck, straight along -Z; neck.gdshaderinc bends it
       godot/characters/stork/head.glb   Head
       godot/characters/stork/feathers.png  0-1 down, 2-3 small feathers, 4-6 flight feathers, 7 one that has lost its barbs
stork_model.gd puts the parts together, characters/stork.gd moves them.

Metres, Godot's axes, -Z ahead, +Y up. The right limbs run along +X with the feathers towards -Y; the left ones are their mirror image.
Vertex data as in build_spider.py. Every part has <name>Hair (near) and <name>HairFar (thin): hairs and feathers.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_spider as B
import build_centipede as C
from build_centipede import *

OUT = B.OUT = os.path.join(ROOT, "godot", "characters", "stork")
os.makedirs(OUT, exist_ok=True)
B.rng = C.rng = rng = np.random.default_rng({"body": 61, "legs": 62, "wings": 63, "neck": 64, "head": 65}.get(PART, 66))

NECK = 1.70                                                   # length of the neck, the same in neck.gdshaderinc
BILL = v3(.058, -.018, .012), math.radians(24), v3(0, -.008, -.002)      # the jaw: the same in stork_model.gd
DIRTY = np.array([.255, .215, .150])                            # feathers that were white
INK = np.array([.013, .012, .014])
RED = np.array([.118, .024, .013])                            # legs and bill
near = lambda v, P: np.min(np.linalg.norm(v[:, None] - np.asarray(P)[None], axis=2), 1)


# ==================================================================== feathers
def plumes(name, root, d, face, L, W, colour, column, pale=.25, bend=.12, steps=5):
    """Feathers: root, direction, the way the upper side looks, length, width. The vane is bent like a shallow roof."""
    N = len(root); d = unit(d); side = unit(np.cross(d, face)); face = np.cross(side, d)
    L, W = np.broadcast_to(L, N), np.broadcast_to(W, N)
    t = np.linspace(0, 1, steps)
    spine = root[:, None] + d[:, None] * (L[:, None] * t)[..., None] - face[:, None] * (np.broadcast_to(bend, N)[:, None] * L[:, None] * t ** 2)[..., None]
    u = np.array([-1.0, 0.0, 1.0])
    v = spine[:, :, None] + side[:, None, None] * (u[None, None, :] * W[:, None, None] / 2)[..., None] - face[:, None, None] * (np.abs(u)[None, None, :] * W[:, None, None] * .10)[..., None]
    n = unit(face[:, None, None] + side[:, None, None] * (u * .45)[None, None, :, None])
    flip = np.where(rng.random(N) < .5, -1, 1)
    uu = (u[None] * flip[:, None] * .47 + .5 + np.broadcast_to(column, N)[:, None]) / COLUMNS
    uv = np.stack(np.broadcast_arrays(uu[:, None], t[None, :, None] * .985 + .006), -1).reshape(-1, 2)
    base = (np.arange(N)[:, None, None] * steps * 3 + np.arange(steps - 1)[None, :, None] * 3 + np.arange(2)[None, None]).ravel()
    f = np.concatenate([np.stack([base, base + 1, base + 4], -1), np.stack([base, base + 4, base + 3], -1)])
    k = steps * 3
    add(name, "Feather", v.reshape(-1, 3), f, np.broadcast_to(n, v.shape).reshape(-1, 3), np.repeat(np.broadcast_to(np.asarray(colour, float), (N, 3)), k, 0), uv.T, None,
        np.repeat(np.broadcast_to(pale, N), k))


def cover(name, v, t, count, density, flow, length, lift, colour, columns, far=.35, wide=.42, pale=.25):
    """Feathers that lie on the skin like shingles, rumpled."""
    for obj, k, w in ((name + "Hair", 1.0, 1.0), (name + "HairFar", far, 1.6)):
        m = int(count * k)
        p, n = scatter(v, t, m, density)
        lie = flow(p, n); lie = unit(lie - n * (lie * n).sum(1, keepdims=True) + rng.normal(0, .22, (m, 3)))
        up = np.clip(lift + rng.normal(0, .10, m), .02, .9)[:, None]
        L = np.broadcast_to(length(p) if callable(length) else length, m) * rng.uniform(.65, 1.25, m)
        plumes(obj, p - n * .002, lie * (1 - up) + n * up, n, L, L * wide * w * rng.uniform(.8, 1.2, m), colour(p), pick(columns, m), pale, rng.uniform(.05, .25, m), 4 if k == 1 else 3)


def soiled(p, lo=.35, hi=1.05):
    """White feathers after years of mud, smoke and what the bird eats."""
    c = np.broadcast_to(DIRTY, p.shape) * rng.uniform(lo, hi, (len(p), 1))
    c = mix(c, v3(.075, .050, .026), np.clip(.35 + .5 * noise(p, 9, 55, 2) + rng.normal(0, .25, len(p)), 0, .9))
    return mix(c, BLOOD * .9, .85 * step(.45, 1.0, noise(p, 8, 91, 2) + rng.normal(0, .25, len(p))))


def both(name, *a, **k):
    """The big feathers are there at any distance."""
    state = rng.bit_generator.state
    plumes(name + "Hair", *a, **k); rng.bit_generator.state = state; plumes(name + "HairFar", *a, **k)


def mirror(src, dst):
    for coat_ in ("", "Hair", "HairFar"):
        for m, v, t, n, c, uv, uv2 in objects[src + coat_]:
            objects.setdefault(dst + coat_, []).append((m, v * (-1, 1, 1), t[:, ::-1], n * (-1, 1, 1), c, uv, uv2))


def nail(name, p, d, up, L=.026, r=.0036, tint=HORN):
    """A long black nail that hooks down."""
    ts = np.linspace(0, 1, 7)[:, None]
    q = p - d * .007 + d * (L + .007) * ts + up * (.0022 - L * .55 * ts ** 2.2)
    v, t, n, (u, a) = tube(q, r * np.interp(ts[:, 0], [0, .3, .7, 1], [.9, 1, .62, .06]), 10, .62, unit(np.cross(d, up)), lambda u, a: 1 + .05 * np.sin(a * 6 + u * 9))
    add(name, "Skin", v, t, n, np.clip(mix(np.broadcast_to(RUST * .7, v.shape), tint, step(0, .35, u)) * (1 + .3 * noise(v, 150, 3))[:, None], .001, 1), (.8, .8))


def finger(F, pts, r, k=.004):
    F.chain(pts, [r, r * .86, r * .78, r * .58][:len(pts)], k)
    for p in pts[1:-1]:
        F.ball(p, r * 1.06, .003)


def plucked(v):
    """Goose flesh: the holes the feathers were torn out of."""
    return np.clip(noise(v, 62, 77) - .55, 0, 1)


def skin_tone(v, n, cav, red=.35):
    c = mix(np.broadcast_to(SKIN * 1.02, v.shape), PALE, .5 * step(-.1, 1, noise(v, 8, 7, 2)))
    c = mix(c, RAW * 1.3 + .03, red * step(-.5, 1.0, noise(v, 7, 13, 2)))
    c = mix(c, LIVID * 1.1, .20 + .32 * noise(v, 12, 5, 2)); c = mix(c, LIVID * .55, .7 * lines(v, 13, 21))
    c = mix(c, RAW, np.clip(plucked(v) * 1.9, 0, .8)); c = mix(c, BLACK * 4, .8 * step(.62, .9, plucked(v)))
    c = mix(c, v3(.055, .048, .028), .45 * step(.3, 1.1, noise(v, 10, 44, 2)))
    return c * (.20 + .80 * cav ** 1.4)[:, None] * (1 + .14 * noise(v, 70, 4, 2))[:, None]


# ==================================================================== trunk
def trunk_():
    F = Field((-.20, -.17, -.40), (.20, .42, .27), .0034)
    G0, AX = v3(0, .165, -.105), unit(v3(0, .42, -1)); UP = unit(np.cross([1.0, 0, 0], AX)); UP = UP if UP[1] > 0 else -UP
    R = np.stack([v3(1, 0, 0), UP, AX], 1)
    F.ball(G0, (.112, .132, .175), .02, R=R)                                                   # chest
    F.chain([(0, .06, .02), (0, .03, .09), (0, .03, .16), (0, .05, .23)], [.080, .066, .040, .016], .04)     # loins and the stump of the tail
    spine = np.array([(0, .075, .165), (0, .125, .110), (0, .190, .050), (0, .255, -.02), (0, .300, -.10), (0, .325, -.18), (0, .318, -.26)])
    F.chain([(0, .20, -.20), (0, .285, -.26), (0, .30, -.33)], [.085, .070, .064], .03)           # root of the neck
    for i in range(8):                                                                       # ribs, with nothing over them but skin
        z = -.115 + .034 * i; f = math.sqrt(1 - (z / .178) ** 2)
        for s in (1, -1):
            pts = [G0 + AX * (z - .055 * (1 - math.cos(a)) / 2) + v3(s, 0, 0) * math.sin(a) * .115 * f + UP * math.cos(a) * .135 * f for a in np.linspace(.12, 2.55, 10)]
            F.chain(pts, [.0085, .0085, .0080, .0076, .0074, .0072, .0072, .0072, .0066, .0050], .008)
    for s in (1, -1):
        for i in range(7):                                                                   # and the skin sunk between them
            z = -.098 + .034 * i; f = math.sqrt(1 - (z / .178) ** 2)
            pts = [G0 + AX * (z - .055 * (1 - math.cos(a)) / 2) + v3(s, 0, 0) * math.sin(a) * .124 * f + UP * math.cos(a) * .144 * f for a in np.linspace(.5, 2.2, 8)]
            F.chain(pts, [.003, .006, .008, .009, .009, .008, .006, .003], .012, True)
        F.chain([(s * .035, .325, -.03), (s * .080, .315, -.10), (s * .128, .285, -.19)], [.010, .013, .018], .012)      # shoulder blade
        F.cone((s * .080, .315, -.10), (s * .075, .235, -.02), .012, .006, .014)
        F.ball((s * .128, .272, -.200), .036, .02)                                              # shoulder
        F.chain([(s * .128, .270, -.215), (s * .070, .245, -.290), (s * .012, .225, -.300)], [.011, .009, .011], .010)    # collar bone
        F.chain([(s * .022, .105, .135), (s * .085, .100, .085), (s * .108, .060, .030), (s * .095, .015, -.005)], [.012, .013, .013, .010], .012)       # hip bone
        F.ball((s * .076, .005, .035), .046, .02)
        F.ball((s * .100, .075, .060), (.03, .035, .035), .02, True)
    for i, u in enumerate(np.linspace(0, len(spine) - 1.001, 15)):
        j = int(u); p = spine[j] + (spine[j + 1] - spine[j]) * (u - j)
        out = unit(np.cross([1.0, 0, 0], spine[j + 1] - spine[j])); out = out if out[1] > 0 else -out
        F.ball(p, .0125, .010); F.cone(p, p + out * .020 + v3(0, 0, .008), .0065, .0030, .007)
        for s in (1, -1):
            F.cone(p, p + v3(s * .024, -.004, 0), .0055, .0030, .008)
    BC, BR = v3(0, .020, -.085), v3(.108, .112, .118)                                            # the bundle
    F.ball(BC, BR, .03)
    AT = unit(v3(0, -.18, -1)); FU = unit(v3(0, 1, -.18)); K = .056

    def spot(p):
        q = p - BC
        return q[:, 0] / K, q @ FU / K + .1, step(.02, .07, q @ AT)
    face = lambda p: relief(spot(p)[0], spot(p)[1]) * spot(p)[2]

    def around(p):
        a, b, on = spot(p)
        return on * step(2.1, 1.3, np.hypot(a / 1.08, (b + .1) / .95))

    def shape(v, n):
        a, b, on = spot(v); r = np.hypot(a, b + .1)
        strain = np.sin(np.arctan2(b + .1, a) * 21 + 2.2 * noise(v, 9, 12)) * bell((r - 1.85) / .4) * on
        fold = np.sin(v[:, 1] * 190 + 3 * noise(v, 8, 9)) * step(.10, .0, v[:, 1]) * step(-.06, .03, v[:, 2]) * (1 - around(v))
        return .021 * face(v) + .0022 * strain + .0016 * fold + .0024 * plucked(v) * (1 - around(v)) + .0011 * lines(v, 13, 21) + .0007 * noise(v, 40, 9, 3)

    def colour(v, n, cav):
        c = skin_tone(v, n, cav); ar, fa = around(v), face(v)
        thin = mix(np.broadcast_to(LIVID * 1.3, v.shape), SKIN * 1.1, step(.06, .55, fa)); thin = mix(thin, PALE * 1.1, step(.5, .95, fa))
        thin = mix(thin, BLOOD * .6, step(.12, -.15, fa)); thin = mix(thin, LIVID * .5, .75 * bell(noise(v, 15, 21, 2) / .09))
        c = mix(c, thin * (.35 + .65 * cav)[:, None], ar)
        return mix(c, BLOOD * .8, .7 * step(.5, 1.1, noise(v, 9, 91, 2)) * (1 - ar))
    v, t, n = skin_object("Trunk", F, colour, lambda v, n, c: .22 + .55 * around(v) + .5 * plucked(v), .05, 0, shape, push=lambda v, n, c: step(.05, .5, face(v)) * around(v), fine=.005)
    back = lambda p: step(.10, .26, p[:, 1] + .55 * p[:, 2]) * (1 - around(p))
    patch = lambda p: step(-.05, .45, noise(p, 7, 31, 2))                                         # torn out in handfuls
    rear = lambda p: step(.03, .12, p[:, 2])
    col = lambda p: mix(soiled(p), INK * 1.6, step(.25, .75, rear(p) + .35 * noise(p, 12, 5)))
    down = lambda p, n: np.stack([p[:, 0] * 1.2, -.25 + 0 * p[:, 0], 1 + 0 * p[:, 0]], -1)
    cover("Trunk", v, t, 300, lambda p: back(p) * patch(p) + .7 * rear(p) * patch(p), down, lambda p: .070 + .035 * rear(p), .16, col, [2, 3, 2, 3, 7])
    cover("Trunk", v, t, 200, lambda p: (.12 + back(p)) * (1 - around(p)), down, .036, .35, lambda p: soiled(p, .35, 1.0), [0, 1], .25, .7)
    ruff = lambda p: step(-.20, -.27, p[:, 2]) * step(.16, .24, p[:, 1])
    cover("Trunk", v, t, 105, ruff, lambda p, n: np.stack([p[:, 0] * 3, -.8 + 0 * p[:, 0], -.1 + 0 * p[:, 0]], -1), .115, .22, lambda p: soiled(p, .35, .95), [2, 3, 7, 0], .5, .30)
    stubble("Trunk", v, t, 500, lambda p: (1 - around(p)) * (1.2 - back(p)), down, .012, .75, lambda p: BONE * .30 * rng.uniform(.3, 1.2, (len(p), 1)))                      # broken quills
    k = 10; a = np.linspace(-.85, .85, k)                                                      # tail
    root = np.stack([np.sin(a) * .022, .045 + 0 * a, .215 + 0 * a], -1)
    both("Trunk", root, np.stack([np.sin(a) * .7, -.55 + rng.normal(0, .08, k), .8 + 0 * a], -1), np.broadcast_to(v3(0, .8, .5), (k, 3)), rng.uniform(.17, .29, k), .046, mix(np.broadcast_to(INK * 1.5, (k, 3)), DIRTY * .5, rng.random(k) * .5), pick([4, 5, 6, 7], k))


# ==================================================================== legs
def legs():
    """It stands on one leg, as storks do; the other hand hangs under it."""
    for name, s, hip, knee, ankle, foot, ahead, down, limp in (
            ("LegR", 1, v3(.076, .845, .085), v3(.150, .650, -.125), v3(.085, .330, .125), v3(.062, .036, -.020), v3(0, 0, -1), v3(0, -1, 0), 0),
            ("LegL", -1, v3(-.076, .845, .085), v3(-.205, .725, -.175), v3(-.175, .560, .105), v3(-.150, .440, -.150), unit(v3(.10, -.88, -.42)), unit(v3(.05, -.40, .90)), 1)):
        leg_(name, s, hip, knee, ankle, foot, ahead, down, limp)


def leg_(name, s, hip, knee, ankle, foot, ahead, down, limp):
    """ahead, down: the hand's own directions."""
    P = np.array([hip, knee, ankle, foot]); lo, hi = P.min(0) - .10, P.max(0) + .075
    lo = np.minimum(lo, foot + ahead * .16 - .06); hi = np.maximum(hi, foot + ahead * .16 + .06); lo = np.minimum(lo, foot - .13); hi = np.maximum(hi, foot + .10)
    F = Field(lo, hi, .0029)
    nails, toes = [], []
    up, wide = -down, unit(np.cross(ahead, -down))
    at = lambda x, y, z: foot + wide * x + up * y - ahead * z
    F.chain([hip, hip * .55 + knee * .45 + v3(s * .008, .006, 0), knee], [.052, .036, .021], .02)
    F.ball(knee, (.024, .026, .026), .010); F.ball(knee + v3(0, .010, -.012), (.015, .017, .012), .008)           # kneecap
    m = knee * .68 + ankle * .32 + v3(0, .006, .010)
    F.chain([knee, m, ankle], [.019, .0215, .0110], .012)
    F.cone(knee * .9 + ankle * .1 + v3(0, 0, -.012), ankle + v3(0, .02, -.008), .0070, .0055, .006)            # the shin's edge
    F.ball(ankle, (.0185, .0205, .0190), .008); F.ball(ankle + v3(0, .006, .016), (.011, .014, .010), .006)              # the joint that bends the wrong way
    F.chain([ankle, ankle * .5 + foot * .5 + v3(s * .004, 0, .006), foot], [.0125, .0096, .0120], .006)
    F.cone(ankle + v3(0, -.01, .012), at(0, .010, .010), .0042, .0038, .004)                         # sinew behind
    F.ball(at(0, -.002, -.018), .0165, .012); F.ball(at(.012, -.002, -.026), .0150, .010); F.ball(at(-.012, -.002, -.026), .0150, .010)
    for k, (a, L) in enumerate(((-.62, .125), (-.20, .150), (.20, .146), (.62, .118))):                     # the toes are fingers
        a *= .62 if limp else 1
        d = wide * math.sin(a) + ahead * math.cos(a); b = at(0, .004, 0) + d * .036
        bend = (.012, .002, -.018 - .010 * k) if limp else (.020, .006, -.030)
        pts = [b] + [b + d * L * f + up * h for f, h in zip((.34, .66, .90), bend)]
        finger(F, pts, .0098); F.cone(at(0, .012, -.01), pts[1] + up * .006, .0030, .0028, .004)
        toes += pts[1:3]; nails.append((pts[-1], unit(pts[-1] - pts[-2])))
    d = unit(-ahead - wide * s * .35); b = foot + d * .020
    pts = [b, b + d * .045 + up * .012, b + d * .080 - up * .022]
    finger(F, pts, .0100); toes.append(pts[1]); nails.append((pts[-1], unit(pts[-1] - pts[-2])))
    tips = np.array([q[0] for q in nails]); toes = np.array(toes)
    shank, tarsus = unit(ankle - knee), unit(foot - ankle)
    past = lambda v: np.where((v - ankle) @ tarsus + (v - ankle) @ shank > 0, 9.0, (v - knee) @ shank)         # metres below the knee
    red = lambda v: step(-.02, .12, past(v) + .03 * noise(v, 14, 3))
    hand = lambda v: step(.060, .030, np.linalg.norm(v - at(0, 0, -.03), axis=1) - .10 * step(.02, .05, (v - foot) @ ahead))
    along = lambda v: np.where(past(v) > 8, (v - ankle) @ tarsus, (v - knee) @ shank)
    scale = lambda v: red(v) * (1 - hand(v))

    def shape(v, n):
        ring = bell(np.sin(along(v) * 300 + 1.2 * noise(v, 22, 6)) * 2.0)                          # plates across the front, grains behind
        grain = np.clip(noise(v, 85, 8), 0, 1.5)
        front = step(.25, -.35, n[:, 2])
        d = -.0016 * ring * scale(v) * front + .0010 * grain * scale(v) * (1 - front) + .0024 * plucked(v) * (1 - red(v))
        return d - .0011 * bell(np.sin(near(v, toes) * 1300) * 1.4) * step(.016, .008, near(v, toes)) + .0004 * noise(v, 120, 3, 2) + .0009 * lines(v, 16, 21) * (1 - scale(v))

    def colour(v, n, cav):
        c = skin_tone(v, n, cav, .55)
        r = mix(np.broadcast_to(RED, v.shape), BLOOD * 1.2, .5 + .4 * noise(v, 16, 4, 2)); r = mix(r, RED * 2.0, .35 * step(.3, 1.1, noise(v, 30, 9)))
        r = r * (1 - .6 * bell(np.sin(along(v) * 300 + 1.2 * noise(v, 22, 6)) * 2.0) * scale(v))[:, None] * (.3 + .7 * cav)[:, None]
        c = mix(c, r, red(v))
        lime = step(.15, .75, noise(v * (1, .10, 1), 42, 17, 2)) * (past(v) > 8) * (1 - hand(v))       # storks foul their own legs
        c = mix(c, DIRTY * 1.15, lime * .75)
        c = mix(c, WAX * .85, hand(v) * .55); c = mix(c, RAW * .8, .5 * step(.012, .005, near(v, toes)))
        return mix(c, BLACK * 3, .92 * step(.036, .006, near(v, tips)))
    v, t, n = skin_object(name, F, colour, lambda v, n, c: .25 + .25 * red(v), lambda v, n, c: .45 * scale(v), 0, shape, fine=.004)
    for p, d in nails:
        top_ = unit(np.cross(np.cross(d, up), d)); nail(name, p, d, top_, .034, .0046)
    fall = lambda p, n: np.stack([p[:, 0] * .5, -1 + 0 * p[:, 0], .35 + 0 * p[:, 0]], -1)
    cover(name, v, t, 150, lambda p: step(.05, -.08, past(p)) * step(-.3, .4, noise(p, 8, 31, 2)), fall, .075, .18, lambda p: soiled(p, .4, 1.0), [2, 3, 7])
    cover(name, v, t, 130, lambda p: step(.12, .0, past(p)), fall, .036, .35, lambda p: soiled(p, .3, .9), [0, 1], .25, .7)
    stubble(name, v, t, 260, lambda p: .15 + hand(p) + step(.12, .0, past(p)), fall, .017, .5, lambda p: SHELL * rng.uniform(.4, 1.3, (len(p), 1)))


# ==================================================================== wings
def wings():
    F = Field((-.05, -.05, -.05), (.36, .05, .05), .0029)
    F.chain([(0, 0, 0), (.10, .004, 0), (.20, .003, 0), (.30, 0, 0)], [.029, .0215, .0155, .0170], .012)
    F.ball((.302, .002, 0), (.0195, .0205, .0190), .008); F.ball((.312, .016, 0), (.012, .011, .010), .006)
    F.chain([(.02, .016, .006), (.14, .018, .004), (.28, .012, .002)], [.0060, .0040, .0034], .006)
    F.ball((.10, -.010, -.004), (.055, .016, .017), .012)
    tint = lambda v, n, c: skin_tone(v, n, c, .45)
    bumps = lambda v, n: .0022 * plucked(v) + .0011 * lines(v, 16, 21) + .0004 * noise(v, 90, 3, 2) - .0008 * bell(np.sin(v[:, 0] * 420 + 2 * noise(v, 20, 4)) * 1.4) * step(.26, .29, v[:, 0])
    v, t, n = skin_object("ArmR", F, tint, .25, .05, 0, bumps, fine=.004)
    trail = lambda p, n: np.broadcast_to(v3(.35, -1, 0), p.shape)
    cover("ArmR", v, t, 120, lambda p: step(-.2, .5, noise(p, 9, 31, 2)), trail, .085, .16, lambda p: soiled(p, .4, 1.05), [2, 3, 2, 3, 7])
    cover("ArmR", v, t, 90, lambda p: 1 + 0 * p[:, 0], trail, .036, .4, lambda p: soiled(p, .3, .9), [0, 1], .25, .7)
    k = 9; x = np.linspace(.04, .29, k)
    both("ArmR", np.stack([x, -.012 + 0 * x, rng.normal(0, .004, k)], -1), np.stack([.10 + rng.normal(0, .10, k), -1 + 0 * x, rng.normal(0, .07, k)], -1), np.broadcast_to(v3(0, 0, 1), (k, 3)), rng.uniform(.17, .29, k), .050, INK * rng.uniform(.8, 2.4, (k, 1)), pick([4, 5, 6], k))

    F = Field((-.04, -.20, -.07), (.70, .13, .07), .0030)
    F.chain([(0, .006, 0), (.15, .012, .002), (.34, .003, 0)], [.0135, .0092, .0100], .006)               # two bones with the flesh dried away between them
    F.chain([(0, -.009, 0), (.15, -.011, -.002), (.34, -.004, 0)], [.0125, .0082, .0090], .006)
    F.ball((0, 0, 0), .019, .008); F.ball((.09, -.002, 0), (.07, .015, .0125), .010)
    F.ball((.345, 0, 0), (.017, .0155, .013), .008); F.ball((.350, .010, .007), .0075, .005)
    F.chain([(.03, .004, .012), (.20, .004, .010), (.35, .004, .010)], [.0038, .0028, .0030], .004)
    nails, joints = [], []
    for a, L, r in ((.10, .255, .0088), (-.22, .275, .0090), (-.50, .235, .0084), (-.80, .170, .0074)):               # the hand of the wing
        d = v3(math.cos(a), math.sin(a), 0); b = v3(.355, -.004 - .012 * (.1 - a), 0)
        F.cone(b, b + d * .075, .0095, .0082, .010); F.cone(b + v3(0, 0, .006), b + d * .072 + v3(0, 0, .007), .0024, .0026, .003)
        g = lambda f: v3(math.cos(a - f), math.sin(a - f), 0)
        p1 = b + d * .075; p2 = p1 + g(.10) * (L - .075) * .48 + v3(0, 0, .010); p3 = p2 + g(.30) * (L - .075) * .32; p4 = p3 + g(.55) * (L - .075) * .24 - v3(0, 0, .010)
        finger(F, [p1, p2, p3, p4], r); joints += [p1, p2, p3]; nails.append((p4, unit(p4 - p3), .032))
    pts = [v3(.345, .008, .004), v3(.372, .048, .010), v3(.405, .076, .006), v3(.432, .080, -.006)]                         # thumb, on the leading edge
    finger(F, pts, .0088); joints += pts[1:3]; nails.append((pts[-1], unit(pts[-1] - pts[-2]), .030))
    joints, tips = np.array(joints), np.array([q[0] for q in nails])

    def fore(v, n, c):
        k_ = skin_tone(v, n, c, .5); k_ = mix(k_, LIVID * .8, .45 * step(.30, .42, v[:, 0])); k_ = mix(k_, RAW * .8, .55 * step(.013, .005, near(v, joints)))
        k_ = mix(k_, BLOOD * .5, .7 * bell((v[:, 1] + .002) / .004) * step(.03, .07, v[:, 0]) * step(.33, .28, v[:, 0]))                      # the slit between the bones
        return mix(k_, BLACK * 2.5, .93 * step(.070, .012, near(v, tips)))
    v, t, n = skin_object("ForeR", F, fore, .28, .08, 0, lambda v, n: bumps(v * (1, 1, 1), n) * step(.42, .30, v[:, 0]) + .0008 * lines(v, 18, 23) - .0010 * bell(np.sin(near(v, joints) * 1400) * 1.4) * step(.013, .007, near(v, joints)), fine=.003)
    for p, d, L in nails:
        up = unit(np.cross(v3(0, 0, 1), d)); nail("ForeR", p, d, up, L, .0042)
    cover("ForeR", v, t, 170, lambda p: step(.37, .30, p[:, 0]) * step(-.6, .3, noise(p, 9, 32, 2)), trail, .090, .14, lambda p: mix(np.broadcast_to(DIRTY, p.shape), INK * 1.6, step(.02, .12, p[:, 0] + .05 * noise(p, 14, 2))) * rng.uniform(.5, 1.2, (len(p), 1)), [2, 3, 3, 7])
    stubble("ForeR", v, t, 200, lambda p: step(.30, .40, p[:, 0]) * step(.60, .45, p[:, 0]), lambda p, n: np.broadcast_to(v3(1, -.3, 0), p.shape), .018, .45, lambda p: SHELL * rng.uniform(.4, 1.3, (len(p), 1)))
    k = 12; x = np.linspace(.015, .335, k)
    both("ForeR", np.stack([x, -.014 + 0 * x, rng.normal(0, .004, k)], -1), np.stack([.12 + .25 * x + rng.normal(0, .07, k), -1 + 0 * x, rng.normal(0, .05, k)], -1), np.broadcast_to(v3(0, 0, 1), (k, 3)), rng.uniform(.24, .37, k), .056, INK * rng.uniform(.7, 2.2, (k, 1)), pick([4, 5, 6, 4, 5, 6, 7], k), steps=7)
    k = 9; u = np.linspace(0, 1, k)                                                              # the long ones grow out of the back of the hand
    both("ForeR", np.stack([.345 + .10 * u, -.012 - .030 * u, -.006 + 0 * u], -1), np.stack([.35 + 1.0 * u, -1 + .35 * u, rng.normal(-.03, .05, k)], -1), np.broadcast_to(v3(0, 0, 1), (k, 3)), rng.uniform(.33, .47, k), .054, INK * rng.uniform(.7, 1.8, (k, 1)), pick([4, 5, 6, 4, 5, 7], k), steps=7)
    mirror("ArmR", "ArmL"); mirror("ForeR", "ForeL")


# ==================================================================== neck
def neck_():
    F = Field((-.115, -.135, -NECK - .03), (.115, .115, .05), .0034)
    zs = np.array([.02, -.08, -.20, -.40, -.80, -1.20, -1.50, -NECK]); rs = np.array([.070, .064, .050, .040, .034, .032, .035, .043])
    F.chain([(0, 0, z) for z in zs], rs, .03)
    rad = lambda z: np.interp(-z, -zs, rs)
    wob = lambda z: v3(.004 * math.sin(z * 11), 0, 0)
    for i, z in enumerate(np.arange(-.03, -NECK + .02, -.074)):                                    # vertebrae, each a fist under the skin
        r = rad(z); b = v3(0, r * .72, z) + wob(z)
        F.ball(b, (.0165, .0165, .0215), .010); F.cone(b, b + v3(0, .0185, .012), .0072, .0034, .008)
        for s in (1, -1):
            F.cone(b + v3(0, -.004, 0), v3(s * (r + .0050), r * .15, z + .012), .0080, .0050, .010)
        F.ball(v3(0, r * .92, z - .037), (r * 1.25, .012, .0105), .012, True)
    zz = np.linspace(-.04, -NECK, 34)
    F.chain([v3(.008 * math.sin(z * 7), -rad(z) * .92, z) for z in zz], [.0135] * 34, .008)                   # windpipe
    for i, z in enumerate(np.arange(-.05, -NECK, -.0125)):
        F.ball((.008 * math.sin(z * 7), -rad(z) * .92 - .002, z), (.0140, .0140, .0036), .003)
    for s in (1, -1):
        for a, r in ((1.15, .0050), (1.95, .0062), (2.55, .0042)):                                      # cords
            F.chain([v3(s * math.sin(a + .25 * math.sin(z * 4)) * rad(z), math.cos(a + .25 * math.sin(z * 4)) * rad(z), z) for z in zz], [r] * 34, .006)
    for z, L in ((-.10, .045), (-.15, .060), (-.21, .050), (-.28, .036), (-1.45, .024), (-1.52, .032)):         # skin that hangs from the throat
        F.cone((.004, -rad(z) * .8, z), (.002, -rad(z) - L, z + .012), .013, .0045, .014)

    raw = lambda v: step(-.2, .7, noise(v * (1, 1, .5), 6, 13, 2))

    def shape(v, n):
        d = -.0017 * bell(np.sin(v[:, 2] * 260 + 2.6 * noise(v, 11, 6)) * 1.5) * step(-.6, .5, noise(v, 7, 19))                    # folds across
        return d + .0021 * plucked(v) + .0012 * lines(v * (1, 1, .6), 15, 21) + .0005 * noise(v, 80, 3, 2) + .0045 * np.clip(noise(v, 24, 15) - 1.0, 0, 1)

    def colour(v, n, cav):
        c = skin_tone(v, n, cav, .35); c = mix(c, (RAW * 1.5 + .012) * (.35 + .65 * cav)[:, None], .62 * raw(v))
        c = mix(c, PALE * .9, .55 * step(.6, 1.0, n[:, 1]) * step(.0, .02, v[:, 1] - rad(v[:, 2]) * .9))                          # bone shines through
        c = mix(c, LIVID * .45, .6 * bell(np.sin(v[:, 2] * 260 + 2.6 * noise(v, 11, 6)) * 1.8)); c = mix(c, PUS * .9, step(1.05, 1.35, noise(v, 24, 15)))
        return mix(c, BLOOD * .8, .75 * step(.55, 1.1, noise(v, 8, 93, 2)))
    v, t, n = skin_object("Neck", F, colour, lambda v, n, c: .30 + .4 * raw(v), .05, 0, shape, fine=.004)
    back = lambda p, n: np.broadcast_to(v3(0, -.15, 1), p.shape)
    low = lambda p: step(-.30, -.05, p[:, 2]) * step(-.7, .3, noise(p, 9, 41))
    cover("Neck", v, t, 190, low, back, lambda p: .070 + .055 * low(p), .24, lambda p: soiled(p, .35, 1.0), [2, 3, 7, 0], .5, .32)
    cover("Neck", v, t, 420, lambda p: .10 + .9 * step(.15, .8, noise(p, 5, 31, 2)) + low(p), back, .032, .42, lambda p: soiled(p, .3, .9), [0, 1], .3, .7)
    cover("Neck", v, t, 36, lambda p: 1 + 0 * p[:, 0], back, .080, .35, lambda p: soiled(p, .3, .8), [7, 7, 3], .8, .30)
    stubble("Neck", v, t, 900, lambda p: 1 + 0 * p[:, 0], back, .015, .7, lambda p: mix(np.broadcast_to(BONE * .3, p.shape), SHELL, rng.random(len(p))) * rng.uniform(.4, 1.2, (len(p), 1)))


# ==================================================================== head
def skull():
    hinge, pitch, shift = BILL

    def J(p):
        q = np.array(p, float); q[1:] -= hinge[1:]; q = turn("x", -pitch) @ q; q[1:] += hinge[1:]
        return q + shift

    def share(p):
        q = p - hinge; r = np.hypot(q[..., 1], q[..., 2])
        a = np.degrees(np.arctan2(-q[..., 1], -q[..., 2])); a = np.where(a < -90, a + 360, a)
        lo = 8 + 18 * np.exp(-np.clip(r - .06, 0, 1) / .09)
        return step(lo, lo + 15 + 6 * np.exp(-r / .1), a) * step(165, 118, a)

    F = Field((-.115, -.265, -.50), (.115, .160, .135), .0020)
    F.ball((0, .056, .018), (.070, .074, .096), .02); F.ball((0, .064, -.036), (.056, .046, .046), .025)
    F.ball((0, .002, -.030), (.052, .054, .050), .025); F.ball((0, -.020, .040), (.052, .050, .056), .03)
    for s in (1, -1):
        F.ball((s * .090, .036, -.040), (.022, .038, .036), .014, True)                             # temples
        F.cone((s * .012, .052, -.084), (s * .054, .056, -.062), .0085, .0080, .012)                   # brow, drawn up
        F.chain([(s * .040, -.012, -.078), (s * .062, -.006, -.054), (s * .073, .004, -.010)], [.0115, .0105, .0060], .010)
        F.ball((s * .066, -.040, -.034), (.014, .026, .028), .012, True)
    # ---- eyes: too big, no lids left to shut
    E = [v3(.0365, .0265, -.0690), v3(-.0365, .0250, -.0685)]; ER = (.0215, .0190)
    for c, r in zip(E, ER):
        s = np.sign(c[0])
        F.ball(c + v3(0, .002, -.020), (.0265, .0215, .021), .010, True); F.ball(c, r + .0032, .005)
        sl, (x, y, z) = F.region(c - .028, c + .028, 0)
        u, w = (x - c[0]) * s, y - c[1]
        d = np.sqrt((u / (r * .93)) ** 2 + (w / (r * .80)) ** 2) - 1
        F.put(sl, np.maximum(d * r * .8, z - c[2] + .002), .0016, True)
        for q, k in ((1.28, .0022), (1.55, .0020)):                                           # bags
            F.chain([c + v3(math.sin(a) * r * q, -math.cos(a) * r * q * .92, -.006 + .012 * abs(math.sin(a))) for a in np.linspace(-1.1, 1.1, 8)], [k * .5, k, k, k, k, k, k, k * .5], .004)
    # ---- the bill: horn that has come out through the mouth and split the face up to the nose
    top = [(0, -.010, -.080), (0, -.011, -.155), (0, -.021, -.265), (0, -.040, -.375), (0, -.060, -.455)]
    F.chain(top, [.0175, .0150, .0105, .0066, .0022], .012)
    edge = lambda u: v3(np.interp(u, [0, .3, .65, 1], [.0400, .0245, .0125, .0015]), np.interp(u, [0, .3, .65, 1], [-.0360, -.0375, -.0470, -.0640]), np.interp(u, [0, .3, .65, 1], [-.040, -.165, -.300, -.448]))
    rim = lambda u: v3(np.interp(u, [0, .3, .65, 1], [.0385, .0235, .0118, .0012]), np.interp(u, [0, .3, .65, 1], [-.0600, -.0610, -.0680, -.0770]), np.interp(u, [0, .3, .65, 1], [-.040, -.160, -.292, -.432]))
    side = v3(-1, 1, 1); us = np.linspace(0, 1, 9)
    for s in (v3(1, 1, 1), side):
        F.chain([edge(u) * s for u in us], np.interp(us, [0, .3, .7, 1], [.0105, .0088, .0056, .0020]), .010)
        F.chain([J(rim(u) * s) for u in us], np.interp(us, [0, .3, .7, 1], [.0098, .0085, .0056, .0021]), .006)
        F.chain([J(v3(.060, -.014, .010) * s), J(v3(.056, -.050, .000) * s), J(rim(0) * s)], [.0105, .0110, .0098], .012)
        F.cone(v3(.0130, -.0110, -.140) * s, v3(.0110, -.0180, -.190) * s, .0036, .0026, .003, True)              # nostril
        # the cheek torn into strings
        for x, z, x2, z2, r in ((.066, -.010, .058, -.002, .0085), (.064, -.026, .056, -.014, .0065), (.060, -.040, .050, -.030, .0045)):
            F.cone(v3(x, -.012, z) * s, J(v3(x2, -.056, z2) * s), r, r, .010)
        for k in range(8):
            a = v3(.056 - .0026 * k, -.018, -.046 - .0085 * k) * s; b = J(v3(.045 - .0024 * k, -.056, -.040 - .0085 * k) * s)
            m = (a + b) / 2 + v3(s[0] * rng.uniform(-.004, .003), 0, rng.uniform(0, .006)); r = rng.uniform(.0009, .0022)
            F.chain([a, a * .7 + m * .3, m, b * .7 + m * .3, b], [r * 2.6, r * 1.2, r * .75, r * 1.2, r * 2.6], .005)
    for s in (v3(1, 1, 1), side):                                                              # the flat sides between ridge and edges
        F.chain([v3(.0225, -.024, -.085) * s, v3(.0150, -.024, -.165) * s, v3(.0078, -.034, -.285) * s, v3(.0035, -.050, -.390) * s], [.0150, .0125, .0082, .0044], .008)
        F.chain([J(v3(.028, -.0690, -.05) * s), J(v3(.0150, -.0705, -.165) * s), J(v3(.0070, -.0750, -.300) * s)], [.0100, .0080, .0046], .008)
    F.chain([(0, -.048, -.02), (0, -.050, -.13), (0, -.055, -.26), (0, -.063, -.40)], [.024, .0110, .0050, .0010], .006, True)         # roof
    F.chain([J(v3(0, -.074, -.03)), J(v3(0, -.0745, -.15)), J(v3(0, -.078, -.30))], [.0150, .0085, .0040], .012)            # floor
    F.chain([(0, -.058, -.050), (0, -.057, -.005), (0, -.046, .035)], [.025, .020, .012], .010, True)                    # gullet
    # ---- the skin of the face where the horn has torn it: a rolled rim and flaps
    cuff = lambda a: v3(math.sin(a) * .041, -.030 + math.cos(a) * .032, -.094 + .024 * abs(math.sin(a)))
    F.chain([cuff(a) for a in np.linspace(-1.75, 1.75, 17)], [.0060] * 17, .005)
    for a in np.linspace(-1.6, 1.6, 13):
        a += rng.normal(0, .05); L = rng.uniform(.018, .052); p = cuff(a)
        q = v3(p[0] * (1 - 2.2 * L) * .74, -.022 + (p[1] + .022) * .74 - .06 * L, p[2] - L)
        F.chain([p, p * .5 + q * .5 + v3(0, .0035, 0), q], [.0056, .0036, .0012], .004)
    F.chain([(0, .046, -.087), (0, .024, -.106), (0, .0135, -.1165)], [.0066, .0062, .0078], .010)                       # the nose is still somebody's
    for s in (1, -1):
        F.ball((s * .0090, .0105, -.1050), (.0060, .0062, .0095), .006); F.ball((s * .0054, .0062, -.1115), (.0030, .0040, .0050), .003, True)
        F.ball((s * .0560, -.006, -.058), (.018, .012, .016), .012)                                  # cheekbones pushed up by the horn
    for s in (1, -1):                                                                        # ears
        e, R = v3(s * .0715, .006, .014), turn("y", s * .5) @ turn("x", -.2)
        F.ball(e, (.0060, .026, .0155), .006, R=R); F.ball(e + v3(s * .0060, .002, -.003), (.0046, .0170, .0092), .004, True, R)
    # ---- the pouch under the bill
    for a, b, r0, r1 in (((0, -.078, -.085), (0, -.114, -.050), .017, .022), ((0, -.111, -.052), (0, -.140, -.018), .023, .013)):
        F.cone(J(v3(*a)), J(v3(*b)), r0, r1, .018)
    base = F.d.copy()
    ends = [edge(u) * s for u in np.linspace(0, .62, 12) for s in (1, side)] + [J(rim(u) * s) for u in np.linspace(0, .62, 12) for s in (1, side)]
    gums = lambda p: near(p, ends)
    line = np.array(top); rims = [np.array([cuff(a) for a in np.linspace(-1.75, 1.75, 30)])]
    cufd = lambda p: near(p, rims[0])
    socket = lambda p: np.min([np.linalg.norm((p - c) * (1, 1.12, .9), axis=1) / r for c, r in zip(E, ER)], 0)

    def horn(p):
        """The upper half in front of the torn rim, the lower one in front of the corner of the mouth."""
        w = share(p); a = step(-.088, -.100, p[:, 2] - .006 * noise(p, 35, 5)) * step(.0365, .0300, np.hypot(p[:, 0], (p[:, 1] + .032) * 1.12) + np.interp(-p[:, 2], [.10, .14], [0, -.01])) * step(.006, .000, p[:, 1]) * (1 - w)
        return np.maximum(a, step(-.085, -.115, p[:, 2] + .010 * noise(p, 30, 7)) * w)

    def inside(p):
        q = np.abs(p[:, 0]) / np.interp(-p[:, 2], [.0, .16, .30, .45], [.036, .0165, .0078, .0008])
        up = step(1.0, .8, q) * step(.25, -.35, F_n[0][:, 1]) * (share(p) < .5) * step(-.030, -.038, p[:, 1])
        dn = step(1.05, .8, q) * step(-.25, .35, F_n[0][:, 1]) * (share(p) > .5) * step(.0, -.04, p[:, 2])
        throat = step(.050, .036, np.linalg.norm((p - (0, -.057, -.018)) * (1, 1, .62), axis=1))
        return np.maximum(np.maximum(up, dn), throat) * step(.052, .044, np.abs(p[:, 0]))
    F_n = [None]
    crease = lambda p: np.maximum(lines(p * (1, 2.2, 1), 17, 31, .12), .8 * lines(p * (1.8, 1, 1.8), 24, 33, .12))
    pouch = lambda p: step(-.075, -.115, p[:, 1]) * step(-.17, -.12, p[:, 2])

    def shape(p, n):
        F_n[0] = n; x, y, z = p.T; h, ins, so = horn(p), inside(p), socket(p)
        d = (1 - h) * (.0012 * lines(p, 12, 71, .10) - .0013 * crease(p) * (1 - ins) + .0018 * plucked(p) * step(.05, .10, y))
        d -= (1 - h) * .0015 * bell(np.sin(np.arctan2(y - .026, np.abs(x) - .0365) * 12) * 1.4) * step(1.18, 1.35, so) * step(2.4, 1.5, so)                 # drawn towards the eyes
        d -= (1 - h) * .0016 * bell(np.sin(np.arctan2(x, y + .030) * 17 + 1.5 * noise(p, 20, 4)) * 1.4) * step(.030, .010, cufd(p)) * step(-.115, -.085, z)          # and towards the bill
        d -= .0020 * pouch(p) * bell(np.sin(y * 420 + 2.4 * noise(p, 16, 9)) * 1.4)
        d += h * (.0007 * np.sin(z * 520 + 2 * noise(p, 14, 3)) * step(-.30, -.10, z) - .0020 * lines(p * (1, 1, .30), 26, 41, .07) + .0005 * noise(p * (1, 1, .2), 90, 8, 2))       # growth rings and splits
        return d + .0004 * noise(p, 60, 11, 3)

    def colour(p, n, cav):
        F_n[0] = n; x, y, z = p.T; h, ins, so, g = horn(p), inside(p), socket(p), gums(p)
        c = skin_tone(p, n, cav ** .3, .18); c = mix(c, PALE * 1.1, .35)
        c = mix(c, LIVID * .20, .95 * step(2.15, 1.30, so + .15 * noise(p, 26, 3)) * step(.02, -.03, z))                      # a stork's black mask
        c = mix(c, RAW * 1.2, step(1.20, 1.08, so)); c = mix(c, LIVID * .5, crease(p) * .4)
        run = bell((np.abs(x) - .037 - .004 * np.sin(y * 130 + 2 * np.sign(x))) / .0050) * step(.014, .0, y) * step(-.095, -.02, y) * step(.0, -.04, z)
        c = mix(c, BLOOD * .5, run * .9)
        c = mix(c, RAW * 1.3, .85 * step(.014, .005, cufd(p))); c = mix(c, BLOOD * .8, .6 * step(.034, .012, cufd(p) + .008 * noise(p, 28, 3, 2)))
        c = mix(c, RAW * 1.1, .6 * pouch(p)); c = mix(c, LIVID * .6, .5 * pouch(p) * lines(p, 18, 3))
        red = mix(np.broadcast_to(RED * .72, p.shape), BLOOD * .8, .45 + .55 * noise(p * (1, 1, .3), 18, 4, 2))
        red = mix(red, HORN * 1.5, step(-.33, -.44, z + .02 * noise(p, 18, 6))); red = mix(red, HORN, .85 * lines(p * (1, 1, .30), 26, 41, .07))
        red = mix(red, BONE * .42, .75 * step(.15, 1.1, noise(p * (1, 1, .25), 24, 14, 2))); red = mix(red, BLOOD * .7, .7 * step(-.16, -.10, z))
        c = mix(c, red, h)
        c = mix(c, LIVID * .6, .8 * step(.0150, .0110, g) * step(-.36, -.30, z)); c = mix(c, RAW * 1.4, .85 * step(.0105, .0070, g) * step(-.36, -.30, z))
        c = mix(c, BLOOD * .9, ins); c = mix(c, BLACK * .7, ins * step(-.08, -.03, z))
        return c * (.16 + .84 * cav ** 1.4)[:, None] * (1 + .12 * noise(p, 90, 4))[:, None]

    def wet(p, n, c):
        F_n[0] = n
        return np.clip(.20 + .35 * horn(p) + .7 * step(.016, .008, gums(p)) + inside(p) + .8 * step(1.35, 1.1, socket(p)) + .6 * step(.016, .006, cufd(p)), 0, 1)
    v, t, n = skin_object("Head", F, colour, wet, lambda p, n, c: .75 * horn(p) * (1 - step(.012, .008, gums(p))), 0, shape, jaw=lambda p, n, c: share(p), fine=.0026)
    F.d = base
    for c, r in zip(E, ER):
        eye("Head", c, r, 1)
    # ---- teeth: a person's at the back, needles towards the tip
    for s in (v3(1, 1, 1), side):
        for upper in (True, False):
            u = .02
            while u < .93:
                human = u < .34
                wd = rng.uniform(.0070, .0085) if human else np.interp(u, [.34, .95], [.0052, .0022])
                L = rng.uniform(.011, .016) if human else np.interp(u, [.34, .95], [.017, .007]) * rng.uniform(.7, 1.3)
                f = edge if upper else rim; p = f(u) * s; along = unit((f(min(u + .03, 1)) - f(u)) * s); o = unit(np.cross(along, v3(0, 1, 0))) * -s[0]
                d = unit(v3(0, -1 if upper else 1, 0) + along * rng.normal(-.25 if not human else 0, .12) + o * rng.uniform(-.05, .22))
                if rng.random() > .10:
                    root = p + d * (.0060 if human else np.interp(u, [.34, .95], [.0062, .0014])); sharp = rng.uniform(0, .35) if human else 1.0; tint = rng.uniform(.45, 1.05)
                    if upper:
                        tooth("Head", root, d, o, L, wd, sharp, tint, 0.0)
                    else:
                        q = J(root); tooth("Head", q, unit(J(root + d * .01) - q), unit(J(root + o * .01) - q), L * .9, wd * .92, sharp, tint, 1.0)
                u += wd * 1.10 / .43
    ts = np.linspace(0, 1, 26)                                                                  # the tongue
    pts = np.stack([.010 * np.sin(ts * 5) * ts, np.interp(ts, [0, .3, .7, 1], [-.068, -.062, -.058, -.048]), -.02 - .30 * ts], -1)
    pts = np.array([J(p) for p in pts])
    tv, tt, tn, (u, a) = tube(pts, np.interp(ts, [0, .12, .5, .85, 1], [.012, .0115, .0072, .0046, .0008]), 14, .62, (1, 0, 0), lambda u, a: 1 + .10 * np.sin(u * 95) * (np.sin(a) > -.3) + .06 * np.sin(a * 5 + u * 30))
    add("Head", "Skin", tv, tt, tn, np.clip(mix(np.broadcast_to(RAW * 1.3, tv.shape), LIVID * .35, step(.35, .95, u)), .001, 1), (1, 0), (np.full(len(tv), .93), 0))
    for _ in range(13):
        u = rng.uniform(.02, .55); s = (v3(1, 1, 1), side)[rng.integers(2)]
        C.spit("Head", edge(u) * s - v3(0, .012, 0), J(rim(min(1, u + rng.normal(.01, .02))) * s + v3(0, .010, 0)), 0.0, 1.0, .001)
    for _ in range(3):                                                                        # and what drips from the tip
        p = edge(rng.uniform(.5, .97)) * (1, 1, 1); C.spit("Head", p, p - v3(0, rng.uniform(.03, .09), 0), 0.0, 0.0, 0)
    # ---- wet hair, down, a few feathers on the crown
    clear = lambda p: step(1.5, 1.9, socket(p)) * (1 - horn(p)) * step(.03, .045, cufd(p))
    scalp = lambda p: step(.050, .095, p[:, 1]) * step(-.070, -.02, p[:, 2]) * step(-.4, .3, noise(p, 15, 81)) * clear(p)
    back = lambda p, n: flat(p, (0, -.35, 1))
    stubble("Head", v, t, 240, lambda p: (.15 + scalp(p)) * clear(p) * step(.05, .0, share(p)), back, .016, .5, lambda p: SHELL * rng.uniform(.4, 1.3, (len(p), 1)))
    nape = lambda p: step(.02, .08, p[:, 2]) * clear(p)
    cover("Head", v, t, 170, lambda p: nape(p) + .25 * scalp(p), back, .038, .40, lambda p: soiled(p, .3, .95), [0, 1], .4, .7)
    cover("Head", v, t, 46, lambda p: nape(p) + .5 * scalp(p), back, .080, .38, lambda p: soiled(p, .3, .9), [2, 3, 7, 7], .6, .28)
    G = Field(F.lo, F.lo + (F.n - 1) * F.h, F.h * 2); G.d = F.d[::2, ::2, ::2].copy(); G.n = np.array(G.d.shape)
    for obj, k, wide in (("HeadHair", 1.0, 1.0), ("HeadHairFar", .35, 2.0)):
        m, S = int(300 * k), 13
        p, nn = scatter(v, t, m, scalp)
        L = rng.uniform(.10, .30, m); seg = L / (S - 1)
        d = unit(np.stack([p[:, 0] * 12 + rng.normal(0, .3, m), .1 + 0 * L, .3 + rng.normal(0, .3, m)], -1))
        path, hang, free, sway = [p - nn * .001], [np.zeros(m)], np.zeros(m), rng.normal(0, .16, (m, 3)) * (1, 0, 1)
        for i in range(1, S):
            nn = G.normal(p, .006); close = step(.030, .004, G.at(p))[:, None]
            d = unit(d * .55 + v3(0, -1, .15) * (.62 - .20 * close) + sway * .35)
            d = unit(d - nn * np.minimum((d * nn).sum(1, keepdims=True), 0) * close)
            q = p + d * seg[:, None]
            q = q + G.normal(q, .006) * np.clip(.0025 + .004 * rng.random(m) - G.at(q), 0, .02)[:, None]
            free = free + np.linalg.norm(q - p, axis=1) * step(.004, .020, G.at(q)) * step(.03, -.03, q[:, 1])
            p = q; path.append(p); hang.append(free)
        path = np.stack(path, 1)
        ribbons(obj, path, unit(path[:, 3] - v3(0, .04, .01)), .0066 * wide * rng.uniform(.5, 1.6, m), SHELL * .8 * rng.uniform(.4, 1.8, (m, 1)), pick([4, 5, 7, 7, 3], m), .15, np.stack(hang, 1))


# ==================================================================== feathers.png
def feathers():
    """Rows run from the root (the top of the file) to the tip. RGB shade, A the feather."""
    W, H = 128, 512
    out = np.zeros((H, W * COLUMNS, 4), np.float32)
    y, x = np.meshgrid((np.arange(H) + .5) / H, (np.arange(W) + .5) / W - .5, indexing="ij")
    for k in range(COLUMNS):
        r = np.random.default_rng(300 + k)
        off = x - .035 * np.sin(y * 2.6 + k) * y
        side = (off > 0).astype(int); o = np.abs(off)
        down, flight, bare = k < 2, 4 <= k <= 6, k == 7
        half = np.interp(y, [0, .06, .25, .7, .92, 1], [.02, .16, .40, .42, .26, .02]) if not flight else np.interp(y, [0, .08, .2, .75, .95, 1], [.01, .05, .30, .36, .20, .01]) * np.where(side == 1, 1.0, 1.18)
        slope = 1.0 if down else (.62 if not flight else .50)
        b = y - o * slope                                                                    # where on the shaft this barb grows
        n = 26 if down else 95
        i = np.clip((b * n).astype(int), 0, n - 1); reach = r.uniform(.45 if down else .80, 1.0, (2, n + 1))[side, i]
        frac = b * n - np.floor(b * n)
        m = 11; j = np.clip(b * m + r.uniform(0, 1), 0, m + 1); near_ = np.abs(j - np.round(j)); gap = r.uniform(-.10, .34, (2, m + 3))[side, np.round(j).astype(int)]        # the vane has split into tufts
        a = (o < half * reach) & (b > 0)
        if down:
            a &= np.abs(frac - .5) < .30 - .35 * o
        else:
            a &= near_ > gap * o / .42 * 1.25
            a &= ~((np.abs(frac - .5) > .36) & (o > half * .72))
        if bare:                                                                              # only scraps are left on the shaft
            a &= r.random((2, m + 3))[side, np.round(j).astype(int)] > .62
        lost = r.random((2, 9))[side, np.clip((b * 8).astype(int), 0, 8)] < (.10 if flight else 0)
        a &= ~(lost & (o > .05))
        shaft = o < np.interp(y, [0, .5, 1], [.030, .017, .006]) * (.6 if down else 1)
        tone = .50 + .22 * (np.abs(frac - .5) * 2 - .5) + .16 * r.uniform(-1, 1, (2, n + 1))[side, i] - .25 * (o / .45) + .10 * np.sin(y * 40) * flight
        tone = np.where(shaft, .92, tone); a = a | shaft
        a &= (y < .985) & (np.abs(x) < .485)
        out[:, k * W:(k + 1) * W] = np.stack([tone, tone, tone, a], -1)
    soft = out[..., 3]; soft = (soft + np.roll(soft, 1, 0) + np.roll(soft, 1, 1) + np.roll(np.roll(soft, 1, 0), 1, 1)) / 4
    out[..., 3] = soft
    save("feathers.png", np.clip(out, 0, 1))


if __name__ == "__main__":
    if PART == "textures":
        feathers()
    else:
        {"body": trunk_, "legs": legs, "wings": wings, "neck": neck_, "head": skull}[PART]()
        export(os.path.join(OUT, PART + ".glb"))
