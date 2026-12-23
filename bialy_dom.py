"""White house with the solar roof, its front garden and the drive to the brown gate.
Run by build_house.py in place of the older version; sizes were read off a Street View
picture (May 2025) after fitting its camera. The front wall stands at y = NY0."""
NX0, NX1, NY0, NY1, NH, NRZ = 10.9, 25.35, -3.4, 5.6, 3.6, 8.3
NT = (NRZ - NH) / ((NY1 - NY0) / 2)
NL = NX1 - NX0
NYM = (NY0 + NY1) / 2
GATE_Y = -2.85                              # the gate closes the drive almost flush with this front wall

sheet = simple("Blacha antracyt", (.028, .030, .034), .55, .1)           # the pans between the ribs lie in shade
rib_sheet = simple("Blacha antracyt grzbiety", (.105, .111, .117), .42, .2)
pink = noisy("Róż szczytu", (.53, .385, .37), (.62, .455, .44), 1.4, bump=.08, bump_scale=120)
chimney_grey = noisy("Komin szary", (.095, .088, .084), (.21, .195, .185), 9, bump=.25)
post_dark = simple("Słupki ciemnozielone", (.022, .070, .026), .45)
wire_dark = chainlink_mat("Siatka stara", color=(.10, .125, .10), metal=.3)
rubble = noisy("Murek z gruzu", (.075, .066, .052), (.24, .215, .175), 9, bump=.6, bump_scale=30)
gravel_drive = noisy("Jasny żwir", (.205, .172, .125), (.36, .31, .235), 24, bump=.35, bump_scale=70)
cracked = noisy("Popękany beton", (.20, .175, .135), (.33, .29, .225), 3.5, bump=.18, bump_scale=60)
dr = random.Random(5120)

# ---- walls: recessed fields between a raised frame of pilasters, window surrounds and a frieze
nb = gable_body("NeighbourHouse", NX0, NX1, NY0, NY1, NH, NRZ, M["fresh_white"])
add_cuts(nb, C_CUT_N)
NWIN = [(13.50, 1.72), (17.15, 1.70), (21.75, 1.72)]        # front windows: centre x, width
WZ0, WZ1 = 1.26, 2.70
for i, (cx, w) in enumerate(NWIN):
    ncutter(f"cut_nwin{i}", cx - w / 2, cx + w / 2, NY0 - 0.3, NY0 + 0.26, WZ0, WZ1)
    bpy.data.objects[f"cut_nwin{i}"].data.materials[0] = M["fresh_white"]      # the reveals take the cutter's material
    window(f"NeighbourWin{i}", cx - w / 2, cx + w / 2, WZ0, WZ1, NY0 + 0.18, (0.5,), frame_mat=M["frame_grey"], fw=0.08)
ncutter("cut_nwinG", NX0 - 0.3, NX0 + 0.2, 0.85, 1.35, 4.65, 5.75)
window("NeighbourWinG", 0.85, 1.35, 4.65, 5.75, NX0 + 0.12, (), facing="left", frame_mat=M["frame_grey"], fw=0.06)
FACE = NY0 - .10                            # face of everything raised
bm = bmesh.new()
box(bm, NX0, NX1, FACE, NY0 + .01, 2.93, 3.44)                                   # frieze
box(bm, NX0, NX1, FACE, NY0 + .01, 0, .43)                                       # base
for a, b in ((NX0, NX0 + .57), (NX1 - .37, NX1)):
    box(bm, a, b, FACE, NY0 + .01, .43, 2.93)                                    # end pilasters
    box(bm, a, b, FACE - .03, NY0 + .01, 3.44, 3.50)
    box(bm, a, b, NY0 - .27, NY0 + .01, 3.50, 3.66)                             # their heads close the gutter
for cx, w in NWIN:
    a, b = cx - w / 2, cx + w / 2
    for x0, x1, z0, z1 in ((a - .30, a, .43, 2.93), (b, b + .29, .43, 2.93), (a, b, WZ1, 2.93), (a, b, .43, WZ0 - .06)):
        box(bm, x0, x1, FACE, NY0 + .01, z0, z1)
make_obj("NeighbourRelief", bm, M["fresh_white"], c=C_SITE)
bm = bmesh.new()
for cx, w in NWIN:
    box(bm, cx - w / 2 - 0.02, cx + w / 2 + 0.02, FACE - .07, NY0 + .16, WZ0 - .06, WZ0)
box(bm, NX0 + .56, NX1 - .36, FACE - .055, NY0 + .01, .43, .495)                 # ledge between the end pilasters
make_obj("NeighbourSills", bm, M["dark_trim"], c=C_SITE)
bm = bmesh.new()                                                                # the west gable is painted pink
hole = (.85, 1.35, 4.65, 5.75)
roof_at = lambda y: NRZ - abs(y - NYM) * NT
ys = [NY0, hole[0], NYM, hole[1], NY1]
for a, b in zip(ys, ys[1:]):
    inside_ = hole[0] <= a and b <= hole[1]
    spans = [(0, hole[2]), (hole[3], None)] if inside_ else [(0, None)]
    for lo, hi in spans:
        prism(bm, [(a, lo), (b, lo), (b, roof_at(b) if hi is None else hi), (a, roof_at(a) if hi is None else hi)],
              "x", NX0 - .015, NX0 + .001)
make_obj("NeighbourGable", bm, pink, c=C_SITE)

# ---- roof: trapezoid sheet as real ribs, 207 mm apart, hardly any overhang
gable_roof("NeighbourRoof", NX0, NX1, NY0, NY1, NH, NRZ, sheet, ov=0.20, gov=0.05)
bm = bmesh.new()
n = round((NL + .1) / .207)
for side in (1, -1):
    up = Vector((0, -NT * side, 1)).normalized()
    top = Vector((0, NYM, NRZ + .08)); low = Vector((0, NYM - side * ((NY1 - NY0) / 2 + .2), NRZ + .08 - NT * ((NY1 - NY0) / 2 + .2)))
    for k in range(n):
        x = NX0 - .05 + (k + .5) * (NL + .1) / n
        prof = [(x - .066, 0), (x + .066, 0), (x + .046, .046), (x - .046, .046)]
        va = [bm.verts.new(low + Vector((px, 0, 0)) + up * h) for px, h in prof]
        vb = [bm.verts.new(top + Vector((px, 0, 0)) + up * h) for px, h in prof]
        bm.faces.new(va); bm.faces.new(vb[::-1])
        for j in range(1, 4):
            bm.faces.new((va[j], vb[j], vb[(j + 1) % 4], va[(j + 1) % 4]))
make_obj("NeighbourRoofRibs", bm, rib_sheet, c=C_SITE)
bm = bmesh.new()
prism(bm, [(NYM - .17, NRZ - .06), (NYM, NRZ + .125), (NYM + .17, NRZ - .06), (NYM + .17, NRZ - .04), (NYM, NRZ + .15), (NYM - .17, NRZ - .04)],
      "x", NX0 - .05, NX1 + .05)
make_obj("NeighbourRidge", bm, rib_sheet, c=C_SITE)
bm = bmesh.new()
cylinder(bm, (NX0 + .57, NY0 - .17, 3.50), (NX1 - .37, NY0 - .17, 3.50), 0.075, 12)
box(bm, NX0 + .57, NX1 - .37, NY0 - .1, NY0 + .01, 3.44, 3.62)
for x in (NX0 - .06, NX1 + .02):                                                # verge trims
    for side in (1, -1):
        d = side * ((NY1 - NY0) / 2 + .2)
        z = NRZ - NT * abs(d)
        prism(bm, [(NYM, NRZ - .10), (NYM - d, z - .10), (NYM - d, z + .11), (NYM, NRZ + .11)], "x", x, x + .04)
make_obj("NeighbourGutterRidge", bm, M["dark_trim"], c=C_SITE)
cosN = 1 / math.sqrt(1 + NT * NT)           # horizontal run per metre measured on the slope

# ---- PV: a full row under the ridge, a small and a large block below it
glass_bm, rail_bm = bmesh.new(), bmesh.new()
def pv_grid(x0, s_top, cols, rows, pw, ph):
    """PV modules: pw along the ridge, ph down the slope (m); s_top = horizontal run from eave to top edge."""
    for c_ in range(cols):
        for r_ in range(rows):
            xa = x0 + c_ * pw
            s1 = s_top - r_ * ph * cosN
            on_slope(rail_bm, xa + .006, xa + pw - .006, s1 - (ph - .012) * cosN, s1, NY0, NH, NT, 0.125, 0.165)
            on_slope(glass_bm, xa + .03, xa + pw - .03, s1 - (ph - .036) * cosN, s1 - .024 * cosN, NY0, NH, NT, 0.160, 0.169)
    for r_ in range(rows):                  # carriers under the modules
        for q in (.25, .75):
            s = s_top - (r_ + q) * ph * cosN
            on_slope(rail_bm, x0 + .02, x0 + cols * pw - .02, s - .02, s + .02, NY0, NH, NT, 0.06, 0.125)
pv_grid(NX0 + 5.75, 4.08, 8, 1, 1.03, 1.10)
pv_grid(NX0 + 6.12, 3.31, 2, 2, 1.22, .92)
pv_grid(NX0 + 10.15, 3.31, 3, 4, 1.22, .92)
make_obj("NeighbourPV", glass_bm, M["solar"], c=C_SITE)
make_obj("NeighbourPVFrames", rail_bm, simple("Ramy paneli", (.50, .52, .55), .35, .6), c=C_SITE)
bm = bmesh.new()
for x0 in (NX0 + 5.25, NX0 + 9.32):         # tall roof windows
    on_slope(bm, x0, x0 + .70, 1.38, 1.38 + 1.50 * cosN, NY0, NH, NT, 0.05, 0.17, 0)
    on_slope(bm, x0 + .07, x0 + .63, 1.38 + .09 * cosN, 1.38 + 1.42 * cosN, NY0, NH, NT, 0.17, 0.18, 1)
make_obj("NeighbourSkylights", bm, [M["dark_trim"], M["glass"]], c=C_SITE)
bm = bmesh.new()
cx = NX0 + 7.1
for k in range(16):                         # brick courses
    z = NRZ - .5 + k * .078
    e = .012 * (k % 2) + (.05 if k in (12, 14) else .085 if k == 13 else 0)
    box(bm, cx - .27 - e, cx + .27 + e, NYM - .24 - e, NYM + .24 + e, z, z + .078)
make_obj("NeighbourChimney", bm, chimney_grey, c=C_SITE)
bm = bmesh.new()
z = NRZ - .5 + 16 * .078
for r0, r1, h in ((.08, .08, .10), (.08, .16, .07), (.16, .17, .10), (.17, .09, .14), (.09, .02, .10)):   # draught cowl
    cylinder(bm, (cx, NYM, z), (cx, NYM, z + h), r0, 14, r1=r1)
    z += h
make_obj("NeighbourTurbine", bm, M["metal"], c=C_SITE)

# ---- front garden: rubble kerb, dark green posts, slack chain-link without a top rail
YARD = [(11.22, NY0 - .12), (11.82, -4.72), (12.45, -5.70), (24.5, -5.55)]
bm = bmesh.new()
for (ax, ay), (bx, by) in zip(YARD, YARD[1:]):
    d = math.hypot(bx - ax, by - ay)
    u = Vector(((bx - ax) / d, (by - ay) / d, 0)); v = Vector((-u.y, u.x, 0))
    s = 0.0
    while s < d:
        l_ = min(dr.uniform(.10, .30), d - s + .02)
        w0, w1, h = dr.uniform(.08, .13), dr.uniform(.08, .13), dr.uniform(.11, .20)
        o = Vector((ax, ay, 0))
        c = o + u * (s + l_ / 2)
        rows = []                           # an uneven eight-sided lump, narrower at the top
        for q, grow in ((-.05, 1.0), (h * .55, dr.uniform(.92, 1.05)), (h, dr.uniform(.55, .78))):
            row = []
            for k in range(8):
                a = (k + .5) * math.tau / 8
                ca, sa = math.cos(a), math.sin(a)
                e = (abs(ca) ** 4 + abs(sa) ** 4) ** -.25 * dr.uniform(.92, 1.06) * grow
                row.append(bm.verts.new(c + u * ca * e * (l_ / 2 + .015) + v * sa * e * (w0 if sa < 0 else w1) + Vector((0, 0, q + (dr.uniform(-.02, .015) if q > 0 else 0)))))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(8):
                bm.faces.new((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]))
        bm.faces.new(rows[2])
        s += l_
make_obj("ChainLinkS_kerb", bm, rubble, c=C_SITE)


def slack_fence(name, posts, sag=.045):
    bm = bmesh.new()
    for x, y in posts:
        lean = (dr.uniform(-.012, .012), dr.uniform(-.012, .012))
        cylinder(bm, (x, y, 0), (x + lean[0], y + lean[1], 1.31), .028, 10)
        cylinder(bm, (x + lean[0], y + lean[1], 1.31), (x + lean[0], y + lean[1], 1.335), .034, 10)
    make_obj(name + "_posts", bm, post_dark, c=C_SITE)
    bm = bmesh.new()
    for (ax, ay), (bx, by) in zip(posts, posts[1:]):
        m = max(2, round(math.hypot(bx - ax, by - ay) / .24))
        row = []
        for k in range(m + 1):
            t = k / m
            x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            z = 1.20 - sag * math.sin(math.pi * t) + (dr.uniform(-.012, .012) if 0 < k < m else 0)
            row.append((bm.verts.new((x, y, .13)), bm.verts.new((x, y, z))))
        for (a, b), (c, d) in zip(row, row[1:]):
            bm.faces.new((a, c, d, b))
    make_obj(name + "_mesh", bm, wire_dark, c=C_SITE, recalc=False)


slack_fence("ChainLinkS", [(12.5, -5.66), (14.18, -5.64), (14.45, -5.64), (16.33, -5.62), (18.2, -5.60), (20.05, -5.58),
                           (21.9, -5.56), (23.3, -5.54), (24.5, -5.52)])
slack_fence("ChainLinkW", [(12.5, -5.66), (11.9, -4.80)], .07)
chainlink("ChainLinkE", (24.5, -5.5), (NX1, NY0 - 0.05))

# ---- drive: broken slabs along the picket fence, a gravel track, grass, a sandy track
SLABS = [[(7.52, -3.0), (8.33, -2.98), (8.47, -3.58), (7.67, -3.64)], [(7.69, -3.69), (8.49, -3.63), (8.62, -4.15), (7.82, -4.20)],
         [(7.84, -4.25), (8.64, -4.20), (8.77, -4.76), (7.97, -4.68)], [(7.98, -4.73), (8.78, -4.82), (8.73, -5.36), (8.12, -5.30)],
         [(8.14, -5.36), (8.71, -5.42), (8.56, -5.92), (8.22, -5.86)]]
GRAVEL = [(8.36, -2.95), (9.08, -2.95), (9.18, -3.9), (9.52, -5.1), (10.2, -6.42), (9.2, -6.42), (8.76, -5.75), (8.82, -4.8), (8.67, -4.15), (8.52, -3.6)]
TRACK = [(9.95, -2.95), (10.52, -2.95), (10.52, -3.9), (11.02, -5.1), (11.45, -5.9), (11.95, -6.42), (10.35, -6.42), (10.52, -5.9), (10.34, -5.1), (10.06, -4.1)]


def in_poly(poly, x, y):
    odd = False
    for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            odd = not odd
    return odd


def on_drive(x, y):
    return 7.4 < x < 12.1 and any(in_poly(p, x, y) for p in SLABS + [GRAVEL, TRACK])


def ragged_pad(name, polys, mat, z, amp, step=.16, tilt=0.0):
    """Low ground plates with an uneven, slightly sunken rim."""
    bm = bmesh.new()
    for poly in polys:
        rim = []
        for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
            m = max(1, round(math.hypot(bx - ax, by - ay) / step))
            for k in range(m):
                e = amp if k else amp * .3
                rim.append((ax + (bx - ax) * k / m + dr.uniform(-e, e), ay + (by - ay) * k / m + dr.uniform(-e, e)))
        mx, my = sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)
        gx, gy = dr.uniform(-tilt, tilt), dr.uniform(-tilt, tilt)
        hi_ = [bm.verts.new((x, y, z + (x - mx) * gx + (y - my) * gy)) for x, y in rim]
        lo_ = [bm.verts.new((x + (x - mx) * .03, y + (y - my) * .03, -.05)) for x, y in rim]
        bm.faces.new(hi_)
        for i in range(len(rim)):
            j = (i + 1) % len(rim)
            bm.faces.new((hi_[i], lo_[i], lo_[j], hi_[j]))
    make_obj(name, bm, mat, c=C_SITE)


ragged_pad("DriveSlabs", SLABS, cracked, .034, .022, tilt=.016)
ragged_pad("DriveGravel", [GRAVEL], gravel_drive, .014, .07)
ragged_pad("DriveTrackSand", [TRACK], gravel_drive, .012, .06)
bm = bmesh.new()                            # loose stones, thickest on the gravel track
left = 1500
while left:
    x, y = dr.uniform(8.3, 12.0), dr.uniform(-6.4, -2.95)
    if not (in_poly(GRAVEL, x, y) or left % 4 == 0 and in_poly(TRACK, x, y)):
        continue
    left -= 1
    r = dr.uniform(.006, .024) if left % 9 else dr.uniform(.025, .042)
    a0 = dr.uniform(0, 6)
    tip = bm.verts.new((x, y, .014 + r * .42))
    ring = [bm.verts.new((x + r * math.cos(a0 + k * math.tau / 5), y + .75 * r * math.sin(a0 + k * math.tau / 5), .012)) for k in range(5)]
    for k in range(5):
        bm.faces.new((ring[k], ring[(k + 1) % 5], tip)).material_index = left % 3
make_obj("DriveStones", bm, [rubble, gravel_drive, cracked], c=C_SITE)
bm = bmesh.new()                            # manhole in the red paving
box(bm, 9.55, 10.0, -6.92, -6.47, .05, .066)
cylinder(bm, (9.775, -6.695, .066), (9.775, -6.695, .071), .19, 24, 1)
for k in range(-3, 4):
    w = math.sqrt(max(0, .17 ** 2 - (k * .05) ** 2))
    box(bm, 9.775 - w, 9.775 + w, -6.695 + k * .05 - .011, -6.695 + k * .05 + .011, .07, .076, 1)
make_obj("DriveManhole", bm, [cracked, noisy("Żeliwo właz", (.05, .036, .026), (.15, .105, .075), 22)], c=C_SITE)
bm = bmesh.new()                            # dark steel post at the corner of the picket fence
cylinder(bm, (8.19, FRONT_FENCE_Y - .05, 0), (8.19, FRONT_FENCE_Y - .05, 1.42), .032, 10)
make_obj("PicketCornerPost", bm, M["dark_trim"], c=C_SITE)

# open gravel drive east of the neighbour, grey concrete panel fence behind; the gate and porch are in srodek.py
GY = NY0 + 0.6
bm = bmesh.new(); box(bm, 25.4, 30.4, FENCE_Y - 2.1, 9.0, -0.2, 0.02)
make_obj("EastGravelPath", bm, M["sand"], c=C_SITE)
bm = bmesh.new(); box(bm, 30.5, 30.6, GY, 14.0, 0.0, 1.8)
make_obj("ConcretePanelFence", bm, M["concrete_fence"], c=C_SITE)
