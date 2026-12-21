"""Lofted cars and vans in place of the box-built ones. Used by realism.py.

Each old vehicle is found by its tyre and tail-lamp materials; the new one takes its place, heading,
name and paint. The bodies follow no particular make. Sizes in metres, front towards +x.
"""
import math
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

PAINT, GLASS, TYRE, ALLOY, BLACK, RED, LAMP, PLATE, AMBER = range(9)
RING = 14                                   # points of half a cross-section, sill to roof centre

#        x      sill   belt   top    w      w belt w top
ESTATE = [(-2.31, 0.42, 0.76, 0.80, 0.76, 0.72, 0.58), (-2.27, 0.31, 0.92, 1.00, 0.86, 0.81, 0.66),
          (-2.19, 0.27, 0.96, 1.17, 0.895, 0.84, 0.665), (-2.03, 0.25, 0.97, 1.40, 0.905, 0.85, 0.65),
          (-1.85, 0.24, 0.965, 1.475, 0.91, 0.855, 0.64), (-1.00, 0.235, 0.95, 1.515, 0.92, 0.86, 0.645),
          (-0.20, 0.235, 0.94, 1.505, 0.925, 0.86, 0.645), (0.25, 0.235, 0.93, 1.455, 0.925, 0.858, 0.635),
          (0.62, 0.235, 0.92, 1.265, 0.922, 0.855, 0.64), (1.12, 0.235, 0.91, 0.97, 0.92, 0.85, 0.70),
          (1.32, 0.235, 0.89, 0.93, 0.915, 0.845, 0.72), (1.90, 0.24, 0.80, 0.845, 0.895, 0.81, 0.69),
          (2.15, 0.26, 0.735, 0.775, 0.86, 0.765, 0.63), (2.26, 0.30, 0.67, 0.70, 0.79, 0.70, 0.57),
          (2.31, 0.38, 0.59, 0.61, 0.70, 0.60, 0.46)]
VAN = [(-2.42, 0.42, 1.05, 1.90, 0.88, 0.86, 0.72), (-2.38, 0.34, 1.12, 2.07, 0.935, 0.92, 0.78),
       (-2.25, 0.31, 1.15, 2.15, 0.95, 0.935, 0.80), (0.20, 0.30, 1.15, 2.18, 0.955, 0.935, 0.80),
       (0.80, 0.30, 1.15, 2.13, 0.955, 0.932, 0.79), (1.10, 0.30, 1.14, 1.90, 0.95, 0.925, 0.78),
       (1.80, 0.30, 1.10, 1.20, 0.94, 0.90, 0.77), (1.95, 0.30, 1.07, 1.12, 0.93, 0.885, 0.76),
       (2.25, 0.31, 0.95, 1.00, 0.90, 0.83, 0.70), (2.38, 0.34, 0.84, 0.88, 0.85, 0.76, 0.62),
       (2.43, 0.42, 0.70, 0.73, 0.76, 0.66, 0.50)]
SHAPES = {
    "estate": dict(keys=ESTATE, wheels=(-1.46, 1.47), radius=0.318, arch=0.375,
                   side=[(-2.00, -1.36), (-1.28, -0.46), (-0.37, 0.80)], front=(0.27, 1.09), rear=(-2.20, -1.99),
                   doors=(-1.32, -0.415, 0.90), handles=(-1.18, -0.27), hood=1.13, mirror=(0.66, 0.99),
                   head=(1.98, 2.24, 5, 7), tail=(-2.28, -2.13, 4, 7), rails=True, sill_trim=0.52),
    "van": dict(keys=VAN, wheels=(-1.53, 1.57), radius=0.335, arch=0.395,
                side=[(-2.16, -1.23), (-1.15, 0.22), (0.42, 1.42)], front=(0.84, 1.78), rear=(-2.405, -2.36),
                doors=(-1.19, 0.32, 1.50), handles=(-1.05, 0.46), hood=1.86, mirror=(1.30, 1.24),
                head=(2.12, 2.36, 5, 7), tail=(-2.40, -2.30, 3, 5), rails=False, sill_trim=0.56),
}


def pchip(xk, yk, x):
    """Monotone cubic through the key stations: smooth, no overshoot."""
    h, d = np.diff(xk), np.diff(yk) / np.diff(xk)
    m = np.zeros_like(yk)
    for i in range(1, len(yk) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    m[0], m[-1] = d[0], d[-1]
    i = np.clip(np.searchsorted(xk, x) - 1, 0, len(h) - 1)
    t = (x - xk[i]) / h[i]
    return ((1 + 2 * t) * (1 - t) ** 2 * yk[i] + t * (1 - t) ** 2 * h[i] * m[i]
            + t * t * (3 - 2 * t) * yk[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])


def section(shape, x):
    """Half cross-section at x: RING points (y, z) from the underside to the roof centre."""
    keys = np.array(shape["keys"])
    x = float(np.clip(x, keys[0, 0], keys[-1, 0]))
    s, b, t, w, wb, wt = (float(pchip(keys[:, 0], keys[:, k], x)) for k in range(1, 7))
    side = b - s
    glass = lambda f: (wb + (wt - wb) * f - 0.012 * (1 - (2 * f - 1) ** 2) * -1, b + (t - 0.055 - b) * f)
    return [(0, s), (w * 0.86, s), (w * 0.955, s + 0.045), (w * 0.985, s + side * 0.36), (w, s + side * 0.66),
            (w * 0.988, b - 0.07 * min(1, side)), (wb, b), glass(0.10), glass(0.5), glass(0.90), (wt, t - 0.05),
            (wt * 0.93, t - 0.014), (wt * 0.5, t + 0.012), (0, t + 0.02)]


def body(shape):
    keys = shape["keys"]
    x0, x1 = keys[0][0], keys[-1][0]
    xs = set(np.round(np.arange(x0 + 0.3, x1 - 0.3, 0.085), 3))
    xs |= set(np.round(np.linspace(x0, x0 + 0.33, 14), 3)) | set(np.round(np.linspace(x1 - 0.36, x1, 14), 3))
    cuts = [v for r in shape["side"] for v in r] + list(shape["front"]) + list(shape["rear"]) + list(shape["head"][:2]) + list(shape["tail"][:2])
    xs = sorted({x for x in xs if min(abs(x - c) for c in cuts) > 0.012} | set(cuts))
    bm = bmesh.new()
    rows = []
    for x in xs:
        half = section(shape, x)
        rows.append([bm.verts.new((x, y, z)) for y, z in half] + [bm.verts.new((x, -y, z)) for y, z in half[-2:0:-1]])
    n = len(rows[0])
    inside = lambda x, r: r[0] < x < r[1]
    for a, b, xa, xb in zip(rows, rows[1:], xs, xs[1:]):
        x = (xa + xb) / 2
        for k in range(n):
            j = k if k < RING - 1 else n - 1 - k                # same index on both halves
            f = bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
            f.smooth = True
            mi = PAINT
            if j == 0:
                mi = BLACK
            elif 7 <= j <= 8 and any(inside(x, r) for r in shape["side"]):
                mi = GLASS
            elif j >= 10 and (inside(x, shape["front"]) or inside(x, shape["rear"])):
                mi = GLASS
            for part, m in (("head", LAMP), ("tail", RED)):
                r = shape[part]
                if inside(x, r) and r[2] <= j < r[3]:
                    mi = m
            f.material_index = mi
    for row in (rows[0], rows[-1]):
        bm.faces.new(row).material_index = PAINT
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def lathe(bm, profile, x, y, z, side, mi, seg=32):
    """Turns (radius, offset from the car's middle) pairs around the axle."""
    rings = [[bm.verts.new((x + r * math.cos(a), side * (y + o), z + r * math.sin(a)))
              for a in (2 * math.pi * k / seg for k in range(seg))] for r, o in profile]
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            f = bm.faces.new([a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]])
            f.material_index, f.smooth = mi, True


def slab(bm, c, size, mi, turn=None):
    m = Matrix.Translation(c) @ (turn or Matrix.Identity(4)) @ Matrix.Diagonal((*size, 1))
    before = set(bm.faces)
    bmesh.ops.create_cube(bm, size=1, matrix=m)
    for f in set(bm.faces) - before:
        f.material_index = mi


def wheel(bm, x, y, r, side):
    rim = r * 0.66
    lathe(bm, [(rim, -0.20), (r * 0.93, -0.205), (r * 0.985, -0.19), (r, -0.16), (r, -0.045), (r * 0.985, -0.015),
               (r * 0.93, 0.0), (r * 0.80, 0.004), (rim + 0.008, -0.006), (rim, -0.012)], x, y, r, side, TYRE, 40)
    for g in (-0.065, -0.10, -0.135):                             # tread grooves
        lathe(bm, [(r + 0.0012, g - 0.004), (r + 0.0012, g + 0.004)], x, y, r, side, BLACK, 40)
    lathe(bm, [(rim, -0.008), (rim - 0.012, -0.004), (rim - 0.022, -0.016), (rim - 0.026, -0.10)], x, y, r, side, ALLOY, 40)
    lathe(bm, [(rim - 0.02, -0.09), (0.002, -0.09)], x, y, r, side, BLACK, 40)
    lathe(bm, [(0.135, -0.082), (0.135, -0.074), (0.05, -0.074)], x, y, r, side, ALLOY)   # brake disc
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        for d in (-0.13, 0.13):
            c, s = math.cos(a + d), math.sin(a + d)
            mid = (rim - 0.02) / 2 + 0.018
            slab(bm, (x + mid * c, side * (y - 0.026), r + mid * s), (rim - 0.045, 0.020, 0.024), ALLOY,
                 Matrix.Rotation(-(a + d), 4, "Y"))
    lathe(bm, [(0.055, -0.035), (0.05, -0.013), (0.028, -0.008), (0.001, -0.007)], x, y, r, side, ALLOY)


def strip(bm, shape, path, width, mi, lift=0.0015):
    """Thin line on the body: path is a list of (x, ring index); drawn on both sides."""
    for side in (1, -1):
        pts = []
        for x, j in path:
            half = section(shape, x)
            i = min(int(j), RING - 2)
            f = j - i
            y, z = (half[i][k] + (half[i + 1][k] - half[i][k]) * f for k in (0, 1))
            a, b = Vector(half[i]), Vector(half[i + 1])
            t = (b - a).normalized()
            pts.append((Vector((x, side * (y + t.y * lift), z - t.x * lift))))
        for p, q in zip(pts, pts[1:]):
            d = (q - p).normalized()
            out = Vector((0, side, 0.25)) if abs(d.z) > 0.2 or abs(d.x) > 0.9 else Vector((0, 0, 1))
            s = d.cross(out).normalized() * width / 2
            f = bm.faces.new([bm.verts.new(v) for v in (p - s, q - s, q + s, p + s)])
            f.material_index = mi


def build(kind):
    s = SHAPES[kind]
    bm = body(s)
    me = bpy.data.meshes.new("Vehicle | " + kind)
    bm.to_mesh(me); bm.free()
    # The boolean merges slots that hold the same material, so every slot needs one of its own.
    slots = [bpy.data.materials.new(f"slot {i}") for i in range(9)]
    for m in slots:
        me.materials.append(m)
    ob = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(ob)
    # wheel arches: cut with cylinders whose faces become the dark liners
    cut = bmesh.new()
    y = s["keys"][len(s["keys"]) // 2][4]
    for x in s["wheels"]:
        for side in (1, -1):
            bmesh.ops.create_cone(cut, cap_ends=True, segments=40, radius1=s["arch"], radius2=s["arch"], depth=0.5,
                                  matrix=Matrix.Translation((x, side * (y - 0.02), s["radius"] + 0.012)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    for f in cut.faces:
        f.material_index = BLACK
    cm = bpy.data.meshes.new("arches"); cut.to_mesh(cm); cut.free()
    for m in slots:
        cm.materials.append(m)
    cutter = bpy.data.objects.new("arches", cm)
    bpy.context.scene.collection.objects.link(cutter)
    mod = ob.modifiers.new("arches", "BOOLEAN")
    mod.operation, mod.solver, mod.object = "DIFFERENCE", "EXACT", cutter
    bpy.context.view_layer.update()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    slot = [int(m.name.split()[1].split(".")[0]) if m else 0 for m in done.materials]
    bpy.data.objects.remove(ob); bpy.data.objects.remove(cutter)
    bpy.data.meshes.remove(me); bpy.data.meshes.remove(cm)

    for m in slots:
        bpy.data.materials.remove(m)

    bm = bmesh.new(); bm.from_mesh(done); bpy.data.meshes.remove(done)
    for f in bm.faces:
        f.material_index = slot[f.material_index]
    keys = s["keys"]
    front, rear = keys[-1][0], keys[0][0]
    for x in s["wheels"]:
        for side in (1, -1):
            wheel(bm, x, y - 0.018, s["radius"], side)
        # rolled lip of the arch
        for side in (1, -1):
            lip = []
            for k in range(25):
                a = math.pi * (k / 24)
                px, pz = x + s["arch"] * math.cos(a), s["radius"] + 0.012 + s["arch"] * math.sin(a)
                half = section(s, px)
                j = next((i for i in range(1, 8) if half[i][1] <= pz <= half[i + 1][1]), 2)
                t = np.clip((pz - half[j][1]) / max(half[j + 1][1] - half[j][1], 1e-4), 0, 1)
                lip.append((px, half[j][0] + (half[j + 1][0] - half[j][0]) * t, pz, a))
            for p, q in zip(lip, lip[1:]):
                if p[2] < 0.27 or q[2] < 0.27:
                    continue
                o = lambda v, grow, dy: bm.verts.new((v[0] + grow * math.cos(v[3]), side * (v[1] + dy), v[2] + grow * math.sin(v[3])))
                f = bm.faces.new([o(p, 0, 0.007), o(q, 0, 0.007), o(q, 0.026, 0.0015), o(p, 0.026, 0.0015)])
                f.material_index = PAINT
    line = lambda x: [(x, j) for j in np.linspace(1.6, 9.8, 18)]
    for x in s["doors"]:
        strip(bm, s, line(x), 0.007, BLACK)
    a, b = s["doors"][0], s["doors"][-1]
    strip(bm, s, [(x, 6.12) for x in np.linspace(s["side"][0][0] - 0.02, s["side"][-1][1], 30)], 0.016, BLACK, 0.003)   # window seal
    strip(bm, s, [(x, 2.3) for x in np.linspace(a, b, 12)], 0.007, BLACK)
    trim = [x for x in np.linspace(s["wheels"][0] + s["arch"] + 0.06, s["wheels"][1] - s["arch"] - 0.06, 14)]
    strip(bm, s, [(x, 3.05) for x in trim], 0.045, BLACK, 0.008)
    strip(bm, s, [(s["hood"], j) for j in np.linspace(6.3, 13, 12)], 0.012, BLACK, 0.002)
    strip(bm, s, [(x, 6.4) for x in np.linspace(s["hood"], front - 0.16, 14)], 0.006, BLACK)
    for x in s["handles"]:
        half = section(s, x)
        for side in (1, -1):
            slab(bm, (x, side * (half[5][0] + 0.012), half[5][1] - 0.02), (0.17, 0.022, 0.026), PAINT)
            slab(bm, (x, side * (half[5][0] + 0.001), half[5][1] - 0.028), (0.13, 0.006, 0.045), BLACK)
    mx, mz = s["mirror"]
    for side in (1, -1):
        w = section(s, mx)[6][0]
        size = (0.075, 0.115, 0.075) if kind == "estate" else (0.075, 0.095, 0.135)
        before = set(bm.faces)
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1, matrix=Matrix.Translation((mx, side * (w + 0.13), mz + 0.03)) @ Matrix.Diagonal((*size, 1)))
        for f in set(bm.faces) - before:
            c = f.calc_center_median()
            f.material_index, f.smooth = (GLASS if c.x < mx - size[0] * 0.55 else PAINT), True
        slab(bm, (mx + 0.01, side * (w + 0.03), mz - 0.01), (0.05, 0.09, 0.03), BLACK)
    if s["rails"]:
        for side in (1, -1):
            for xa, xb in zip(np.linspace(-1.85, 0.05, 12), np.linspace(-1.85, 0.05, 12)[1:]):
                za, zb = section(s, xa)[11][1] + 0.045, section(s, xb)[11][1] + 0.045
                slab(bm, ((xa + xb) / 2, side * 0.585, (za + zb) / 2), (xb - xa + 0.004, 0.026, 0.022), BLACK,
                     Matrix.Rotation(-math.atan2(zb - za, xb - xa), 4, "Y"))
            for x in (-1.82, -0.9, 0.02):
                slab(bm, (x, side * 0.585, section(s, x)[11][1] + 0.02), (0.06, 0.028, 0.045), BLACK)
    # nose: grille with bars, intake, plate; tail: plate, bumper strip, lamps already in the body
    low, top = keys[-1][1], keys[-1][3]
    slab(bm, (front - 0.004, 0, top - 0.055), (0.03, 0.72, 0.085), BLACK)
    for k in range(4):
        slab(bm, (front + 0.012, 0, top - 0.088 + k * 0.022), (0.008, 0.70, 0.006), ALLOY)
    slab(bm, (front - 0.01, 0, low + 0.012), (0.03, 0.98, 0.07), BLACK)
    slab(bm, (front + 0.012, 0, low + 0.085), (0.012, 0.52, 0.112), PLATE)
    slab(bm, (rear - 0.008, 0, low + (0.20 if kind == "estate" else 0.32)), (0.012, 0.52, 0.112), PLATE)
    slab(bm, (rear + 0.006, 0, low + 0.06), (0.03, 1.30, 0.05), BLACK)
    for side in (1, -1):
        slab(bm, (front - 0.10, side * 0.70, low + 0.035), (0.05, 0.12, 0.05), LAMP, Matrix.Rotation(side * 0.6, 4, "Z"))
        slab(bm, (rear + 0.02, side * 0.55, low + 0.13), (0.03, 0.10, 0.035), AMBER)
    # wipers lie along the lower edge of the windscreen
    x = s["front"][1] - 0.05
    z = section(s, x)[12][1]
    for y0 in (-0.42, 0.12):
        slab(bm, (x, y0 + 0.16, z + 0.012), (0.018, 0.52, 0.012), BLACK, Matrix.Rotation(0.05, 4, "Z"))
    me = bpy.data.meshes.new("Vehicle | " + kind)
    bm.to_mesh(me); bm.free()
    me.set_sharp_from_angle(angle=math.radians(38))
    return me


def centroid(ob, index):
    me = ob.data
    pts = [me.vertices[v].co for p in me.polygons if p.material_index == index for v in p.vertices]
    return sum(pts, Vector()) / len(pts), min(p.z for p in pts)


def replace_vehicles():
    from realism_materials import plain
    alloy = plain("Alloy", (0.52, 0.53, 0.55), 0.30, 0.95)
    black = plain("Car trim", (0.016, 0.016, 0.017), 0.55)
    red = plain("Tail lamp", (0.30, 0.006, 0.008), 0.10, 0.0, 0.7)
    lamp = plain("Head lamp", (0.62, 0.65, 0.68), 0.06, 0.55, 0.8)
    plate = plain("Number plate", (0.78, 0.78, 0.75), 0.40)
    amber = plain("Reflector", (0.42, 0.03, 0.01), 0.20)
    base, count = {}, 0
    for ob in list(bpy.data.objects):
        if ob.type != "MESH":
            continue
        names = [m.name.split(".")[0] if m else "" for m in ob.data.materials]
        if len(ob.data.polygons) == 925 and "FlagRed" in names and "Tyre" in names:
            kind, tail = "estate", names.index("FlagRed")
        elif len(ob.data.polygons) == 326 and "Bordowa emalia" in names and "Tyre" in names:
            kind, tail = "van", names.index("Bordowa emalia")
        else:
            continue
        mid, ground = centroid(ob, names.index("Tyre"))
        back, _ = centroid(ob, tail)
        heading = math.atan2(mid.y - back.y, mid.x - back.x)
        base.setdefault(kind, None)
        if base[kind] is None:
            base[kind] = build(kind)
        paint, glass, tyre = ob.data.materials[0], ob.data.materials[1], ob.data.materials[2]
        if paint.name.split(".")[0] in ("FrameGrey", "PVCWhite", "RenderWhite", "Granat"):
            # house paints made the bodies matt: give them car paint of the same colour
            src = next(n for n in paint.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
            colour = tuple(src[:3]) if paint.name.startswith(("FrameGrey", "Granat")) else (0.74, 0.74, 0.72)
            paint = plain("Lakier " + paint.name.split(".")[0], colour, 0.22, 0.15)
        me = base[kind].copy()               # has no materials yet; clear() would reset every face to slot 0
        for m in (paint, glass, tyre, alloy, black, red, lamp, plate, amber):
            me.materials.append(m)
        place = Matrix.Translation((mid.x, mid.y, ground)) @ Matrix.Rotation(heading, 4, "Z")
        me.transform(place)
        me.name = ob.name
        ob.modifiers.clear()
        ob.data = me
        count += 1
    print("Vehicles:", count)
