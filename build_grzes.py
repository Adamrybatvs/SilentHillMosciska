"""Blender 5.3: blender -b --factory-startup --python-exit-code 1 -P build_grzes.py

The monument faces -Y in Blender (+Z in Godot). Units are metres except for the
portrait, sculpted in a local grid registered to the supplied portrait photo.
To resample the portrait vertices, append -- --portrait <path to reference photo>.
The second, uncapped view can be resampled independently with --uncapped <path>.
"""
import random
import sys
from math import cos, sin, pi, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).parent / "godot" / "monument"
out.mkdir(exist_ok=True)
rng = random.Random(1971)
uniform = rng.uniform


def material(name, color, metal=0, rough=.7):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return m


# Different finishes of the same pale marble. A darker slab makes the
# raised white inscription legible in the oblique light of the candles.
marble = material("Marble", (.665, .657, .623), rough=.43)
face = material("Portrait", (.665, .657, .623), rough=.48)
polished = material("MarblePolished", (.805, .797, .755), rough=.26)
honed = material("MarbleHoned", (.49, .498, .49), rough=.53)
inlay = material("MarbleInlay", (.24, .26, .27), rough=.38)
plaque = material("MarblePlaque", (.065, .073, .082), rough=.34)
marble.use_backface_culling = False

# Freestanding wreaths and votive lights keep their own materials.
dark = material("Oxide", (.082, .045, .023), .5, .6)
gold = material("Gilt", (.92, .54, .15), .64, .3)
black = material("Enamel", (.012, .023, .026), .28, .34)
red = material("Crimson", (.55, .009, .017))
ivory = material("Ivory", (.93, .84, .64))
red.use_backface_culling = ivory.use_backface_culling = False
greens = [material("Fir%d" % i, c) for i, c in enumerate([
    (.012, .049, .019), (.026, .112, .046), (.084, .2, .055)])]

# Batch the small sculpture details by material.
groups = {}
transform = Matrix.Identity(4)


def mesh(m, points, faces):
    vs, fs = groups.setdefault(m, ([], []))
    k = len(vs)
    vs.extend(transform @ Vector(p) for p in points)
    fs.extend(tuple(k+i for i in f) for f in faces)


def rings(m, rows, caps=True):
    n = len(rows[0])
    v = [p for row in rows for p in row]
    fs = []
    for j in range(0, len(v)-n, n):
        for i in range(n):
            a, b = j+i, j+(i+1) % n
            fs.append((a, b, b+n, a+n))
    if caps:
        fs.extend([tuple(reversed(range(n))), tuple(range(len(v)-n, len(v)))])
    mesh(m, v, fs)


def loft(m, profile, n=40):
    rings(m, [[(x+w*sin(t*tau/n), y-d*cos(t*tau/n), z) for t in range(n)]
              for z, x, y, w, d in profile])


def lathe(m, x, y, profile, n=40):
    loft(m, [(z, x, y, r, r) for z, r in profile], n)


def oval(m, center, size, n=16):
    x, y, z = center
    w, d, h = size
    a = [3.12*(i/(n//2)-.5) for i in range(n//2+1)]
    loft(m, [(z+h*sin(t), x, y, w*cos(t), d*cos(t)) for t in a], n)


def tube(m, path, radii, n=8):
    path = list(map(Vector, path))
    u = Vector((0, 1, 0))
    rows = []
    for j, p in enumerate(path):
        tangent = (path[min(j+1, len(path)-1)]-path[max(0, j-1)]).normalized()
        if tangent.length < 1e-6:
            tangent = Vector((0, 0, 1))
        if abs(tangent.dot(u)) > .98:
            u = Vector((1, 0, 0))
        v = tangent.cross(u).normalized()
        u = v.cross(tangent)
        r = radii[j] if isinstance(radii, list) else radii
        rows.append([p+r*(cos(i*tau/n)*u + sin(i*tau/n)*v) for i in range(n)])
    rings(m, rows)


def block(m, center, size, bevel=.01):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    ob = bpy.context.object
    ob.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(m)
    mod = ob.modifiers.new("Edge", 'BEVEL')
    mod.width = bevel
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)


def legend(text, z, width, y=-.512, x=0):
    bpy.ops.object.text_add(location=(x, y, z), rotation=(pi/2, 0, 0))
    ob = bpy.context.object
    f = ob.data
    f.font = font
    f.body = text
    f.align_x = f.align_y = 'CENTER'
    f.space_character = 1.09
    f.extrude = .017
    f.bevel_depth = .005
    f.resolution_u = 6
    f.materials.append(polished)
    bpy.context.view_layer.update()
    ob.scale = (width/ob.dimensions.x,)*3
    bpy.ops.object.convert(target='MESH')


# Two broad steps, a moulded plinth and the dedication.
font = bpy.data.fonts.load("C:/Windows/Fonts/timesbd.ttf")
for m, lo, hi, w, d in [
        (marble, -.21, .115, 4.18, 2.96), (honed, .115, .24, 3.92, 2.7),
        (marble, .24, .38, 1.84, 1.34), (honed, .38, .47, 1.68, 1.2),
        (polished, .47, .488, 1.56, 1.1), (honed, .488, .56, 1.51, 1.05),
        (marble, .56, 1.78, 1.39, .96), (honed, 1.78, 1.87, 1.49, 1.08),
        (polished, 1.87, 1.89, 1.57, 1.13), (honed, 1.89, 2.01, 1.66, 1.22)]:
    block(m, (0, 0, (lo+hi)/2), (w, d, hi-lo), min(.024, (hi-lo)*.2))
for m, y, w, h in [(polished, -.487, 1.26, .97), (plaque, -.501, 1.227, .937)]:
    block(m, (0, y, 1.17), (w, .016, h), .005)
for s in [-1, 1]:
    for z in [.76, 1.58]:
        oval(polished, (s*.553, -.509, z), (.018, .009, .018))
    tube(polished, [(s*.048, -.515, 1.175), (s*.47, -.515, 1.175)], [.006, .001])
oval(polished, (0, -.515, 1.175), (.022, .007, .022))
legend("GRZEGORZ", 1.35, 1.06)
legend("PIERWSZY I OSTATNI", 1.042, 1.054)
legend("KRÓL MOŚCISK", .875, 1.025)


def blur_2d(arr, passes=4):
    res = arr.copy()
    for _ in range(passes):
        res = (4*res + np.roll(res, 1, 0) + np.roll(res, -1, 0)
               + np.roll(res, 1, 1) + np.roll(res, -1, 1))/8
    return res


def portrait_samples(x, z, facing):
    """Bake calibrated monochrome lightness from the straight-on reference photo."""
    cache = out.parents[1] / "textures" / "grzes_vertices.npy"
    if "--portrait" not in sys.argv:
        return np.load(cache).astype(float)/255

    ref = bpy.data.images.load(sys.argv[sys.argv.index("--portrait")+1])
    w, h = ref.size
    pixels = np.empty(w*h*4, dtype=np.float32)
    ref.pixels.foreach_get(pixels)
    # Blender stores sRGB PNG/JPG image pixels bottom-up; flip to top-down.
    pixels = pixels.reshape(h, w, 4)[::-1, :, :3]

    # Piecewise registration calibrated to the 521x694 front portrait:
    # chin y=397 (z=0), mentolabial y=340 (z=81), mouth slit y=322 (z=107),
    # nose tip y=286 (z=158), eyes y=227 (z=242), brows y=203 (z=276),
    # forehead top y=146 (z=356), hairline y=132 (z=376), crown y=15 (z=542).
    levels = [0, 44, 81, 107, 139, 158, 200, 242, 276, 320, 356, 376, 488]
    rows = [397, 366, 340, 322, 299, 286, 256, 227, 203, 172, 146, 132, 53]
    centers = [262, 262, 262, 262, 261, 261, 263, 266, 265, 264, 264, 264, 264]
    scale_x = np.interp(z, levels, [0.71, 0.71, 0.70, 0.70, 0.70, 0.70, 0.70, 0.705, 0.70, 0.70, 0.70, 0.70, 0.72])
    center = np.interp(z, levels, centers)
    row = np.interp(z, levels, rows)

    u = center + scale_x * x
    # Photo has a ~2.6 deg roll: his left eye (viewer-right, +x) is ~4px lower.
    roll = np.interp(z, [100, 242, 360], [-0.012, 0.032, 0.025])
    v = row + roll * x

    # Bilinear sampling for smooth, alias-free vertex baking.
    uc = np.clip(u * (w / 521.0), 0.0, w - 1.001)
    vc = np.clip(v * (h / 694.0), 0.0, h - 1.001)
    u0 = np.floor(uc).astype(int)
    v0 = np.floor(vc).astype(int)
    du = uc - u0
    dv = vc - v0
    rgb = ((1-du)*(1-dv))[..., None]*pixels[v0, u0] + (du*(1-dv))[..., None]*pixels[v0, u0+1]
    rgb += ((1-du)*dv)[..., None]*pixels[v0+1, u0] + (du*dv)[..., None]*pixels[v0+1, u0+1]

    # Use perceptual luminance centered near 0.61 (matching weathering.gdshader).
    lum = np.clip(rgb @ np.array([0.299, 0.587, 0.114]), 0.0, 1.0)
    # Remove gentle side-to-side outdoor illumination bias across the face.
    broad = blur_2d(lum, passes=28)
    face_mask = np.clip((facing - 0.35) / 0.35, 0.0, 1.0) * np.clip((z - 20) / 35, 0.0, 1.0)
    face_mask *= np.clip((365 - z) / 35, 0.0, 1.0)
    med = np.median(lum[face_mask > 0.5]) if np.any(face_mask > 0.5) else 0.66
    # Blend broad equalization softly to keep natural facial plane shading intact.
    eq = lum - 0.42 * (broad - med)
    # Enhance mid-tone micro-contrast so eyes, crows-feet, furrows, and smile stay crisp in marble.
    light = 0.61 + 0.92 * (eq - med)
    light = np.clip(light, 0.14, 0.92)

    fade = np.clip((facing - 0.25) / 0.40, 0.0, 1.0) * np.clip(z / 26.0, 0.0, 1.0)
    fade *= np.clip((370.0 - z) / 34.0, 0.0, 1.0)
    # Keep hairline fringe from bleeding flat white patches onto the forehead edge.
    samples = np.rint(255 * (0.61 + fade * (light - 0.61))).astype(np.uint8)
    np.save(cache, samples)
    return samples.astype(float)/255


def uncapped_detail(x, z, facing):
    """Reproject the lowered, slightly turned face onto the front portrait grid."""
    cache = out.parents[1] / "textures" / "grzes_uncapped.npy"
    if "--uncapped" not in sys.argv:
        return np.load(cache).astype(float)/255
    ref = bpy.data.images.load(sys.argv[sys.argv.index("--uncapped")+1])
    w, h = ref.size
    pixels = np.empty(w*h*4, dtype=np.float32)
    ref.pixels.foreach_get(pixels)
    pixels = pixels.reshape(h, w, 4)[::-1, :, :3]
    # Chin, mouth, nose, eyes, brows and hairline. The far cheek is foreshortened.
    levels = [0, 40, 107, 158, 194, 242, 276, 356, 488]
    center = np.interp(z, levels, [321, 330, 337, 349, 351, 345, 343, 339, 319])
    row = np.interp(z, levels, [603, 574, 520, 457, 424, 382, 328, 248, 103])
    u = center + .99*x - (center-314)*(x/161)**2
    v = row - .036*x - .00052*x*x
    i = np.clip(np.rint(u*w/776).astype(int), 0, w-1)
    j = np.clip(np.rint(v*h/1034).astype(int), 0, h-1)
    light = np.sqrt(pixels[j, i] @ [.30, .58, .12])
    fade = np.clip((facing-.33)/.39, 0, 1)*np.clip(z/24, 0, 1)
    fade *= np.clip((369-z)/35, 0, 1)
    samples = np.rint(255*(.61+fade*(light-.61))).astype(np.uint8)
    np.save(cache, samples)
    return samples.astype(float)/255


def portrait():
    # (z, half_width, depth, y_offset)
    profile = np.array([
        (0,   35,  46, -74),
        (14,  75,  78, -56),
        (36, 104, 109, -26),
        (68, 131, 140,   2),
        (106, 144, 159, 18),
        (148, 152, 172, 24),
        (190, 154, 179, 26),
        (228, 157, 182, 28),
        (264, 157, 184, 28),
        (308, 154, 180, 27),
        (356, 148, 172, 28),
        (398, 140, 162, 32),
        (438, 121, 142, 35),
        (468,  79, 102, 34),
        (488,  20,  28, 32),
    ])

    # Round off the transitions between profile sections. Hard changes of slope
    # otherwise show up as horizontal bands in the marble at grazing angles.
    levels = np.arange(489)
    window = np.hanning(33)
    window /= window.sum()
    sections = [np.convolve(np.pad(np.interp(levels, profile[:, 0], p), 16, mode="edge"),
                            window, mode="valid") for p in profile.T[1:]]

    def dims(z):
        return [np.interp(z, levels, p) for p in sections]

    def g(v, width):
        return np.exp(-(v/width)**2)

    def eye_curve(ex, upper=True):
        # Warmly squinting almond contour matching his smiling hooded eyes.
        t = np.clip(ex / 35.5, -1.0, 1.0)
        arch = np.maximum(0.0, 1.0 - t*t)
        # Slightly fuller outer hooding on upper lid.
        skew = 1.0 - 0.08 * np.clip(t, -1.0, 1.0)
        return (8.4 * arch**0.84 * skew) if upper else (-6.6 * arch**0.90)

    # Dense non-uniform grid front-facing for crisp eyelids, pupils, nostrils, and lips.
    t_front = np.linspace(-1.34, 1.34, 310, endpoint=False)
    t_back = np.linspace(1.34, tau - 1.34, 56, endpoint=False)
    z_rows = np.r_[
        np.linspace(0, 75, 44, endpoint=False),
        np.linspace(75, 185, 88, endpoint=False),
        np.linspace(185, 295, 104, endpoint=False),
        np.linspace(295, 378, 52, endpoint=False),
        np.linspace(378, 488, 30),
    ]
    t, z = np.meshgrid(np.r_[t_front, t_back], z_rows)
    w, depth, offset = dims(z)
    x, facing = w * np.sin(t), np.cos(t)
    a = np.abs(x)
    sample = portrait_samples(x, z, facing)
    uncapped = uncapped_detail(x, z, facing)
    sample = .51*sample + .49*uncapped

    # 1. Primary facial structure: broad cheekbones, full smiling cheeks, rounded friendly chin.
    d = 21 * g(a - 94, 50) * g(z - 196, 46)       # plump cheek apples lifted in smile
    d += 12 * g(a - 96, 40) * g(z - 118, 46)      # full lower cheeks tapering gently to chin
    d += 5 * g(a - 54, 30) * g(z - 28, 22)        # subtle soft chin-corner fullness (less boxy)
    d += 18 * g(x, 56) * g(z - 38, 28)            # rounded sturdy chin pad
    d += 13 * g(x, 72) * g(z - 102, 38)           # full muzzle / orbicularis roundness
    d += 8 * g(x, 122) * g(z - 322, 46)           # solid broad frontal forehead plane
    # Slight temporal indentation right beside outer brows / forehead corners.
    d -= 7 * g(a - 134, 24) * g(z - 284, 48)

    # 2. Soft curved parenthesis nasolabial folds framing plump smiling cheeks.
    fold_x = 46.5 + 45.0 * np.clip((186.0 - z) / 88.0, 0.0, 1.3)**0.78
    fold = a - fold_x
    fold_env = g(z - 128, 46) * (1.0 - g(z - 194, 15))
    d -= 5.2 * g(fold, 8.2) * fold_env
    d += 5.2 * g(fold - 15.0, 13.5) * fold_env
    # Gentle smile dimples beyond outer mouth corners.
    d -= 3.8 * g(a - 82, 7.5) * g(z - 86, 22)

    # 3. Signature broad, fleshy, rounded bulbous nose (balanced projection in profile!).
    nx = x + 2.0 * g(z - 158, 52)                 # microscopic natural asymmetry
    na = np.abs(nx)
    # Soft concave nasion root into a broad sturdy sloping bridge.
    d -= 6.5 * g(nx, 25) * g(z - 246, 17)
    d += 21.0 * g(nx, 29) * g(z - 208, 48)        # broad solid nasal bridge
    d += 31.0 * g(nx, 39) * g(z - 163, 29)        # broad rounded bulbous tip dropping gently
    d += 17.0 * g(nx, 32) * g(z - 146, 19)        # fuller rounded bottom lobule overhang
    d += 8.0 * g(nx, 34) * g(z - 178, 22)         # plump lower-bridge volume
    # Wide thick rounded nostril wings (alae) reaching ~±51 units wide.
    d += 25.0 * g(na - 36, 18.0) * g(z - 159, 18)
    # Soft deep curved alar grooves wrapping outside the wide nostril wings.
    d -= 9.5 * g(na - 51.0, 6.2) * g(z - 159, 17)
    # Recessed nostril openings underneath (clearly visible from ground level).
    d -= 13.5 * g(na - 22.0, 9.0) * g(z - 141, 6.5)
    # Subnasale hollow separating rounded tip from upper lip.
    d -= 7.5 * g(nx, 36) * g(z - 133, 7.0)
    # Very soft subtle philtrum (no stamped ridges above the upper lip).
    d -= 1.0 * g(nx, 9.0) * g(z - 124, 11)
    d += 0.9 * g(na - 14.0, 7.0) * g(z - 124, 11)

    # 4. Warm, relaxed, gently closed-ish smile (slightly narrower & softer than v10).
    smile_z = 107.0 + 0.0008 * x * x + .057*x - 1.4*np.sin(.075*x)
    lip = z - smile_z
    mouth_env = g(x, 58)
    bow = 0.6 * g(x, 16) - 0.4 * g(a - 17, 13)
    d += mouth_env * (7.2 * g(lip - 7.8 + bow, 7.5) + 12.2 * g(lip + 10.8, 9.8))
    # Gentle narrow parting shadow slit tapering naturally into soft smiling corners.
    slit_env = g(x, 51)
    d -= slit_env * 9.8 * g(lip, 3.0)
    # Soft dimpled corner pockets tucking gently into the cheeks.
    d -= 5.5 * g(a - 64, 9.5) * g(lip - 1.5, 7.8)
    d += 4.5 * g(a - 74, 11.5) * g(lip - 5.5, 13.0)
    # Soft mentolabial crease separating lower lip from friendly rounded chin.
    d -= 8.8 * g(z - 80 - 0.0014 * x * x, 9.5) * g(x, 45)

    # 5. Deep-set OPEN smiling almond eyes under heavy brow ridges & hooded lids.
    side_sign = np.sign(x)
    ex = a - 63.0
    ez_center = 242.0 - 1.5 * side_sign
    h = z - ez_center + 0.03 * ex
    # Deep orbital socket cavity.
    d -= 22.0 * g(ex, 48) * g(h, 31)
    # Heavy prominent brow ridge overhanging the socket.
    brow_arch = 35.0 - 0.0046 * (ex - 10)**2
    d += 17.5 * g(ex - 2, 54) * g(h - brow_arch, 17.5)
    # Subtle vertical glabella frown crease between inner brows.
    d -= 4.0 * g(x, 7.5) * g(z - 266, 17)
    d += 3.5 * g(a - 15, 7.5) * g(z - 266, 17)

    # Smooth almond aperture between sculpted upper and lower eyelids.
    up_edge = eye_curve(ex, upper=True)
    lo_edge = eye_curve(ex, upper=False)
    open_t = np.clip((up_edge - h) / 2.6, 0.0, 1.0) * np.clip((h - lo_edge) / 2.6, 0.0, 1.0)
    open_t *= np.clip((35.0 - np.abs(ex)) / 5.5, 0.0, 1.0)

    # Spherical sculpted eyeball recessed cleanly behind the lid rims.
    r_eye = np.sqrt(ex*ex + (h + 0.5)**2)
    eyeball = np.sqrt(np.maximum(0.0, 25.0**2 - np.minimum(r_eye, 25.0)**2))
    d += open_t * (0.55 * eyeball - 2.6)
    # Soft cast crease directly beneath the overhanging upper eyelid.
    d -= 8.5 * g(h - up_edge + 1.0, 2.7) * g(ex, 31)
    # Soft iris dish + crisp recessed pupil pit sitting slightly tucked under upper lid
    # (relaxed, warm smiling gaze matching the photo — never wide or startled).
    iris_r = np.sqrt(ex*ex + (h - 1.3)**2)
    iris_dish = np.clip((13.5 - iris_r) / 4.2, 0.0, 1.0) * open_t
    pupil_pit = np.clip((5.8 - iris_r) / 2.6, 0.0, 1.0) * open_t
    d -= 1.2 * iris_dish + 3.8 * pupil_pit

    # Heavy hooded upper eyelid fold draping softly over outer corner of eye.
    d += 11.5 * g(h - up_edge - 5.8, 5.8) * g(ex, 32)
    d += 9.5 * g(h - (up_edge + 12.8 - 0.10 * ex), 9.0) * g(ex - 16, 25)
    # Soft lower eyelid rim catching light beneath open eye.
    d += 7.0 * g(h - lo_edge + 3.5, 4.0) * g(ex, 30)
    d -= 3.2 * g(h - lo_edge + 8.5, 3.2) * g(ex, 29)
    # Distinctive soft puffy lower eye bags (slightly plumper under his left eye!).
    bag_boost = np.where(x > 0, 11.2, 8.6)
    bag_center = lo_edge - 15.0 + 0.004 * ex * ex
    d += bag_boost * g(h - bag_center, 8.8) * g(ex - 2, 30)
    d -= 4.8 * g(h - bag_center + 9.5, 5.5) * g(ex, 31)
    # Soft radiating crow's-feet wrinkles fanning outward from outer corners.
    for slope, w_len in [(-0.46, 19), (-0.18, 22), (0.12, 20), (0.40, 16)]:
        d -= 2.4 * g(h - slope * (ex - 30.0), 2.5) * g(ex - 48.0, w_len)

    # 6. Four natural wavy horizontal forehead furrows (harmonized with baked relief).
    for i, (fz, amp, depth_f) in enumerate([
            (299, 2.0, 3.2), (319, 2.5, 3.5), (338, 1.8, 2.9), (355, 2.2, 2.2)]):
        crease = z - fz + 0.0011 * x * x - amp * np.sin(0.068 * x + i * 1.4)
        env = g(x, 102 - i * 6)
        d += (depth_f * 0.68 * g(crease - 5.2, 4.6) - depth_f * g(crease, 3.1)) * env * .57

    # 7. Subtle photo-sampled micro-relief (smoothed so vertices never look noisy).
    soft_s = blur_2d(sample, passes=6)
    fine = blur_2d(sample - soft_s, passes=1)
    d += 4.6 * fine

    # Darken vertex Relief subtly inside sculpted pupil pits, lash line, mouth slit & nostrils
    # so the open gaze and warm expression remain unmistakable from every lighting angle.
    relief_out = .61 + 1.32*(sample-.61)
    relief_out -= 0.14 * pupil_pit + 0.05 * iris_dish
    relief_out -= 0.07 * g(h - up_edge + 1.0, 2.4) * g(ex, 30) * facing
    relief_out -= 0.07 * slit_env * g(lip, 2.6)
    relief_out -= 0.07 * g(na - 21.0, 7.5) * g(z - 142, 5.5)
    relief_out = np.clip(relief_out, 0.09, 0.94)

    # Keep gentle organic skull rounding underneath hair in back.
    y = offset - depth * facing - d * np.clip(3.2 * facing, 0.0, 1.0)
    rings(face, np.stack((x, y, z), axis=-1))

    # Helper to query sculpted surface Y at any front (px, pz).
    front_x = x[:, :len(t_front)]
    front_y = y[:, :len(t_front)]
    z_col = z[:, 0]

    def sample_y(px, pz):
        j = int(np.argmin(np.abs(z_col - pz)))
        k = int(np.argmin(np.abs(front_x[j] - px)))
        return float(front_y[j, k])

    # 8. Sculpted anatomical ears peeking cleanly beneath fluffy temple hair.
    for s in [-1, 1]:
        # Thin sculpted ear base plate so recessed concha and helix rim stay crisply visible!
        ear_prof = [
            (152, 152*s, 14,  8, 13),
            (166, 155*s, 17, 10, 20),
            (186, 158*s, 22, 11, 27),
            (210, 159*s, 27, 11, 31),
            (234, 158*s, 30, 11, 30),
            (251, 154*s, 29,  9, 23),
            (261, 149*s, 25,  5, 12),
        ]
        loft(marble, ear_prof, 20)
        # Recessed dark concha cavity sitting visibly on outer-front face of ear plate!
        oval(honed, (168*s, 18, 206), (7.5, 13.5, 25), 14)
        # Smooth continuous helix rim wrapping seamlessly into the earlobe.
        helix = [
            (s*154, 8, 242), (s*167, 10, 256), (s*176, 22, 242),
            (s*178, 34, 210), (s*173, 27, 178), (s*165, 16, 156), (s*154, 12, 153)
        ]
        tube(polished, helix, [4.2, 6.0, 6.5, 6.2, 5.8, 4.9, 3.4], 10)
        # Subtle inner antihelix ridge framing the concha.
        antihelix = [
            (s*166, 11, 232), (s*172, 20, 218), (s*172, 19, 195), (s*166, 12, 177)
        ]
        tube(marble, antihelix, [3.0, 4.2, 3.8, 2.8], 8)
        # Subtle tragus shielding ear canal entrance.
        oval(polished, (161*s, 4, 201), (4.8, 5.8, 8.5), 10)

    # 9. Natural, softer bushy brows hugging the brow ridge (mix of silver & darker inner hairs).
    for s in [-1, 1]:
        for i in range(54):
            u = i / 53.0
            px = s * (26.0 + 90.0 * u + uniform(-2.8, 2.8))
            inner_drop = -5.0 if s > 0 else 0.0
            peak = 278.0 - 10.5 * ((u - 0.54) / 0.56)**2 + inner_drop * (1.0 - u)
            pz = peak + uniform(-7.5, 7.5) * (0.72 + 0.35 * (1.0 - abs(u - 0.45)))
            py = sample_y(px, pz)
            length = uniform(10.0, 17.0)
            angle_z = (0.38 if u < 0.48 else -0.20) + uniform(-0.34, 0.34)
            dx = s * length * cos(angle_z)
            dz = length * sin(angle_z)
            py_end = sample_y(px + dx * 0.7, pz + dz * 0.7)
            mat_b = marble if (i % 4 != 0) else polished
            tube(mat_b, [
                (px, py + 1.4, pz),
                (px + 0.52 * dx, min(py, py_end) - 2.2 - uniform(0, 1.3), pz + 0.55 * dz + 0.9),
                (px + dx, py_end - 0.2, pz + dz),
            ], [0.95, 1.5 + uniform(0, 0.6), 0.25], 5)

    # 10. Silver hair, fitted under the crown after adding individual strands.
    hair_start = {m: len(groups[m][0]) for m in (marble, polished)}
    def hairline_z(ang):
        ca = cos(ang)
        front_w = 0.5 * (1.0 + ca)
        temple_w = sin(ang)**2
        # Slightly lower front hairline behind messy bangs; kisses ear tops cleanly.
        z_base = 152.0 + 210.0 * (front_w**1.30)
        center_dip = -12.0 * np.exp(-(ang / 0.28)**2)
        temple_drop = 34.0 * temple_w * np.exp(-((ca - 0.12) / 0.55)**2)
        return z_base + center_dip - temple_drop + 4.0 * sin(ang * 7.0)

    def hair_shell_pt(ang, v):
        zl = hairline_z(ang)
        th = v * pi / 2.0
        # Superellipse dome (p=0.78): broad soft shoulders, perfectly smooth top (no apex bun!).
        z_pt = zl + (520.0 - zl) * (sin(th)**0.78)
        # Use the skull's wide upper radius (not its pinched 20-unit pole at 488!) so the superellipse crown is silky smooth.
        w_base, d_base, y_off = dims(min(z_pt, 385.0))
        rim_taper = sin(min(1.0, v / 0.20) * pi / 2.0)
        # Generous fluffy temple flare melting smoothly into a wide, softly rounded crown!
        side_flare = 25.0 * (abs(sin(ang))**1.1) * np.exp(-((v - 0.30) / 0.30)**2) * rim_taper
        crown_pad = 16.0 * sin(v * pi) * rim_taper
        bump = (3.4 * sin(ang * 9.0 + v * 12.0)
                + 2.4 * cos(ang * 17.0 - v * 19.0)
                + 1.8 * sin(ang * 29.0 + v * 23.0)
                + 1.3 * cos(ang * 41.0 - v * 31.0)) * (0.25 + 0.75 * rim_taper)
        crown_shrink = (cos(th)**0.64) if v < 0.999 else 0.0
        rx = (w_base - 2.0 + 18.0 * rim_taper + side_flare + crown_pad * 0.55 + bump) * crown_shrink
        ry = (d_base - 2.0 + 18.0 * rim_taper + crown_pad * 0.72 + 0.8 * bump) * crown_shrink
        back_pull = 18.0 * max(0.0, -cos(ang)) * sin(v * pi)**1.1 * rim_taper
        z_pt += 0.45 * bump * rim_taper * (1.0 - 0.5 * v)
        return Vector((rx * sin(ang), y_off - ry * cos(ang) + back_pull, z_pt))

    n_ang, n_v = 96, 30
    shell_rows = []
    for iv in range(n_v):
        v = iv / (n_v - 1)
        shell_rows.append([hair_shell_pt(ia * tau / n_ang, v) for ia in range(n_ang)])
    rings(marble, shell_rows, caps=True)

    # Layer 1: Dense hairline-to-mid-crown slender wavy locks (ZERO bald strip at hairline!).
    for j in range(260):
        ang = (j + uniform(-0.35, 0.35)) * tau / 260.0
        v0 = uniform(0.0, 0.14)
        v_span = uniform(0.32, 0.56)
        phase = uniform(0.0, tau)
        sweep_dir = 0.18 * sin(ang)
        wave_amp = uniform(3.0, 6.2)
        lift_amp = uniform(6.0, 14.0)
        steps = 7
        path = []
        for k in range(steps):
            u = k / (steps - 1)
            va = min(0.95, v0 + v_span * u)
            aa = ang + sweep_dir * u + 0.04 * sin(u * 6.0 + phase)
            p = hair_shell_pt(aa, va)
            out_dir = Vector((p.x, p.y - 26.0, max(12.0, p.z - 310.0))).normalized()
            side_push = 1.0 + 0.60 * (abs(sin(aa))**1.5) * max(0.0, 1.0 - va * 1.25)
            out_lift = lift_amp * side_push * sin(u * pi * 0.85) + 1.0
            wave = Vector((
                wave_amp * sin(u * 7.2 + phase),
                wave_amp * cos(u * 6.4 + phase * 1.2),
                wave_amp * 0.5 * sin(u * 7.8 + phase * 0.8),
            )) * sin(u * pi)
            path.append(p + out_dir * out_lift + wave)
        thick = uniform(3.8, 6.8)
        radii = [thick * (0.38 + 0.68 * sin(pi * (k / (steps - 1))**0.7)) for k in range(steps)]
        radii[-1] = 0.8
        tube(marble, path, radii, 5)

    # Layer 2: 230 mid-to-upper wavy locks stopping cleanly before the pole (no pileup bun!).
    for j in range(230):
        ang = (j + uniform(-0.4, 0.4)) * tau / 230.0
        v0 = uniform(0.24, 0.62)
        v_span = uniform(0.18, 0.30)
        phase = uniform(0.0, tau)
        sweep_dir = 0.22 * sin(ang)
        wave_amp = uniform(3.2, 5.8)
        lift_amp = uniform(4.5, 9.5)
        steps = 6
        path = []
        for k in range(steps):
            u = k / (steps - 1)
            va = min(0.84, v0 + v_span * u)
            aa = ang + sweep_dir * u + 0.05 * sin(u * 6.2 + phase)
            p = hair_shell_pt(aa, va)
            out_dir = Vector((p.x, p.y - 26.0, max(16.0, p.z - 310.0))).normalized()
            out_lift = lift_amp * (1.0 - 0.65 * max(0.0, va - 0.52) / 0.32) * sin(u * pi) + 0.8
            wave = Vector((
                wave_amp * sin(u * 7.5 + phase),
                wave_amp * cos(u * 6.6 + phase * 1.3),
                wave_amp * 0.35 * sin(u * 8.0 + phase * 0.7),
            )) * sin(u * pi)
            path.append(p + out_dir * out_lift + wave)
        thick = uniform(3.8, 6.2)
        radii = [thick * (0.35 + 0.7 * sin(pi * (k / (steps - 1))**0.7)) for k in range(steps)]
        radii[-1] = 0.7
        tube(marble, path, radii, 5)

    # Layer 2b: 110 crisscrossing wavy top locks hugging the dome directly (zero pole pileup or float!).
    for j in range(110):
        rot = uniform(0.0, pi)
        lat = uniform(-0.68, 0.68)
        phase = uniform(0.0, tau)
        steps = 7
        path = []
        for k in range(steps):
            u = k / (steps - 1)
            s_val = (u - 0.5) * 1.45  # -0.725..+0.725 across dome top
            gx = s_val * cos(rot) - lat * sin(rot)
            gy = s_val * sin(rot) + lat * cos(rot)
            r_top = min(0.92, (gx * gx + gy * gy) ** 0.5)
            ang_p = float(np.arctan2(gx, -gy))
            # v = 1 at apex (r=0), descending smoothly down to v ~ 0.62 at r=0.92
            v_p = max(0.58, 1.0 - 0.42 * r_top)
            p = hair_shell_pt(ang_p, v_p)
            out_dir = Vector((p.x, p.y - 26.0, max(16.0, p.z - 310.0))).normalized()
            lift = (3.5 + 3.0 * sin(u * pi)) * (1.0 - 0.25 * r_top)
            wave = Vector((
                3.2 * sin(u * 6.8 + phase),
                3.2 * cos(u * 6.2 + phase),
                1.5 * sin(u * 7.2 + phase),
            )) * sin(u * pi)
            path.append(p + out_dir * lift + wave)
        thick = uniform(3.8, 5.8)
        radii = [thick * (0.35 + 0.68 * sin(pi * (k / (steps - 1))**0.72)) for k in range(steps)]
        radii[-1] = 0.7
        tube(marble, path, radii, 5)

    # Layer 3: 320 airy feathered silhouette wisps around wide temples & soft rounded crown!
    for j in range(320):
        ang = uniform(0.0, tau)
        v0 = uniform(0.05, 0.46) if uniform(0.0, 1.0) < 0.62 else uniform(0.38, 0.72)
        p0 = hair_shell_pt(ang, v0)
        out_dir = Vector((p0.x * 1.15, p0.y - 26.0, max(14.0, p0.z - 310.0))).normalized()
        if abs(sin(ang)) > 0.55 and v0 < 0.52:
            out_dir = (out_dir + Vector((np.sign(sin(ang)) * 0.55, -0.05, 0.25))).normalized()
        length = uniform(7.0, 14.0) if v0 > 0.56 else uniform(15.0, 29.0)
        phase = uniform(0.0, tau)
        drift = Vector((uniform(-0.26, 0.26), uniform(-0.20, 0.24), uniform(0.18, 0.50)))
        path = []
        for k in range(5):
            u = k / 4.0
            curl = Vector((
                3.6 * sin(u * 6.8 + phase),
                3.6 * cos(u * 6.2 + phase),
                3.0 * sin(u * 7.4 + phase * 1.3),
            )) * u
            path.append(p0 + out_dir * (length * u) + drift * (length * 0.35 * u * u) + curl)
        r = uniform(2.2, 4.2)
        tube(marble, path, [r * 0.72, r, r * 0.85, r * 0.52, 0.4], 5)

    # Layer 4: Dedicated temple, sideburn, and nape filler locks (zero bare silver patches!).
    for j in range(130):
        side = -1.0 if j % 2 == 0 else 1.0
        ang = side * uniform(0.62, 2.95)
        v0 = uniform(0.0, 0.08)
        v_span = uniform(0.22, 0.44)
        phase = uniform(0.0, tau)
        steps = 6
        path = []
        for k in range(steps):
            u = k / (steps - 1)
            va = min(0.62, v0 + v_span * u)
            aa = ang - side * 0.08 * u + 0.03 * sin(u * 5.8 + phase)
            p = hair_shell_pt(aa, va)
            out_dir = Vector((p.x, p.y - 26.0, max(10.0, p.z - 310.0))).normalized()
            out_lift = uniform(3.5, 9.0) * sin(u * pi) + 1.2
            path.append(p + out_dir * out_lift)
        thick = uniform(4.2, 6.8)
        radii = [thick * (0.45 + 0.62 * sin(pi * (k / (steps - 1))**0.7)) for k in range(steps)]
        radii[-1] = 0.7
        tube(marble, path, radii, 5)

    # Layer 5: Soft tousled forehead fringe curls blending hairline organically onto brow!
    for j in range(88):
        ang = uniform(-1.12, 1.12)
        p0 = hair_shell_pt(ang, uniform(0.0, 0.06))
        phase = uniform(0.0, tau)
        dip = uniform(5.0, 15.0) * (0.65 + 0.55 * np.exp(-(ang / 0.34)**2))
        swirl_x = uniform(-22.0, 22.0)
        out_y = -uniform(2.5, 6.5)
        path = [
            p0 + Vector((-0.2 * swirl_x, 3.5, 16.0)),
            p0 + Vector((0.25 * swirl_x, out_y * 0.65, 5.0)),
            p0 + Vector((0.70 * swirl_x, out_y, -0.35 * dip)),
            p0 + Vector((swirl_x, out_y * 0.45, -dip)),
        ]
        r = uniform(2.4, 4.2)
        tube(marble, path, [r * 0.45, r, r * 0.65, 0.4], 5)

    # Tuck only the hair inside the elliptical lower rim, including loose ends.
    inverse = transform.inverted()
    for m, start in hair_start.items():
        verts = groups[m][0]
        for i in range(start, len(verts)):
            p = inverse @ verts[i]
            if p.z < 335:
                continue
            limit = 180 + .012*max(0, 394-p.z)**2
            r = (p.x**2 + ((p.y-27)*.90)**2)**.5
            if r > limit:
                p.x *= limit/r
                p.y = 27 + (p.y-27)*limit/r
                verts[i] = transform @ p
    return relief_out


def crown():
    # Keep the circlet in head space so it follows the tilt of the portrait.
    loft(honed, [(419, 0, 27, 176, 198), (477, 0, 27, 179, 196),
                  (519, 0, 27, 165, 181), (548, 0, 27, 122, 134),
                  (565, 0, 27, 63, 70), (568, 0, 27, 8, 9)], 64)

    def at(a, z, r):
        return (r*sin(a), 27-(r+21)*cos(a), z)

    loft(polished, [(z, 0, 27, r, r+21) for z, r in [
        (394, 181), (395, 190), (400, 193), (406, 190), (409, 186),
        (455, 190), (457, 195), (462, 197), (468, 194), (470, 188)]], 96)
    for i in range(16):
        angle = i*tau/16
        oval(polished, at(angle, 432, 189), (19, 19, 22))
        oval(honed, at(angle, 432, 196), (14, 14, 17))
        for k in range(1, 4):
            oval(polished, at(angle+k*tau/64, 432, 190), (5, 5, 5), 10)

    # Eight flared points, each edged with a raised bead and a finial.
    for i in range(8):
        a = i*tau/8
        rows = []
        for j in range(13):
            u = j/12
            width = .39*(1-u)**1.85 + .035
            z = 464+130*u
            r = 190+36*u
            rows.append([at(a+w*width, z, r+dr) for w, dr in [
                (-1, 0), (-.55, 6), (0, 11), (.55, 6), (1, 0), (1, -6), (0, -6), (-1, -6)]])
        rings(polished, rows)
        for k in [0, 4]:
            tube(polished, [row[k] for row in rows], 4)
        oval(polished, at(a, 501, 211), (15, 15, 22))
        oval(honed, at(a, 501, 219), (10, 10, 16))
        oval(polished, at(a, 597, 226), (14, 14, 14))


# Subtle warm forward tilt addresses ground-level viewers eye-to-eye, matching the photo.
transform = (Matrix.Translation((0, -.092, 2.97)) @ Matrix.Rotation(.035, 4, 'X')
             @ Matrix.Rotation(-.025, 4, 'Z') @ Matrix.Scale(.00176, 4))
face_values = portrait()
crown()
transform = Matrix.Identity(4)

# Sturdy neck and broad jacket shoulders, with classic notched lapels and open collar.
loft(marble, [(2.60, 0, 0, .33, .29), (2.90, 0, 0, .238, .225),
              (3.12, 0, -.005, .205, .235), (3.32, 0, 0, .225, .225)])
coat_profile = [
    (2.01, 0, 0, .54, .33), (2.12, 0, 0, .55, .35),
    (2.24, 0, 0, .69, .406), (2.4, 0, 0, .855, .43),
    (2.66, 0, 0, .85, .412), (2.78, 0, 0, .79, .38),
    (2.865, 0, 0, .64, .335), (2.95, 0, 0, .34, .265),
    (3.018, 0, 0, .25, .218),
]
loft(honed, coat_profile, 64)


def coat_y(x, z, offset=.018):
    """Exact front Y coordinate slightly outside the jacket loft so lapels never clip."""
    zs = [p[0] for p in coat_profile]
    ws = [p[3] for p in coat_profile]
    ds = [p[4] for p in coat_profile]
    w = float(np.interp(z, zs, ws))
    d = float(np.interp(z, zs, ds))
    ratio = min(0.95, abs(x) / max(w, 1e-4))
    return -d * (1.0 - ratio * ratio) ** 0.5 - offset


for s in [-1, 1]:
    # Clean open folded shirt collar wrapping naturally around the marble neck.
    collar_top = [
        (s*.085, -.228, 2.94),
        (s*.175, -.235, 2.99),
        (s*.255, -.105, 3.03),
        (s*.245, .10, 3.03),
    ]
    collar_bot = [
        (s*.04, coat_y(s*.04, 2.74, .016), 2.74),
        (s*.17, coat_y(s*.17, 2.82, .016), 2.82),
        (s*.275, -.16, 2.90),
        (s*.26, .09, 2.94),
    ]
    for k in range(3):
        mesh(marble, [collar_top[k], collar_top[k+1], collar_bot[k+1], collar_bot[k]],
             [(0, 1, 2, 3)] if s > 0 else [(0, 3, 2, 1)])
    tube(polished, collar_top, [.009, .011, .011, .009], 8)
    tube(polished, [collar_top[0], collar_bot[0]], [.009, .007], 8)

    # Classic broad notched suit lapels subdivided to hug the curved chest (zero clipping!).
    inner_xz = [(.24, 3.00), (.26, 2.94), (.22, 2.85), (.165, 2.75), (.11, 2.58), (.03, 2.38)]
    outer_xz = [(.31, 2.96), (.38, 2.87), (.365, 2.77), (.285, 2.71), (.22, 2.53), (.06, 2.35)]
    n_u, n_v_seg = 5, 4
    lap_pts = []
    lap_back = []
    for k in range(len(inner_xz) - 1):
        ix0, iz0 = inner_xz[k]
        ix1, iz1 = inner_xz[k + 1]
        ox0, oz0 = outer_xz[k]
        ox1, oz1 = outer_xz[k + 1]
        sv_range = range(n_v_seg + 1) if k == len(inner_xz) - 2 else range(n_v_seg)
        for iv in sv_range:
            tv = iv / n_v_seg
            x_i = ix0 + (ix1 - ix0) * tv
            z_i = iz0 + (iz1 - iz0) * tv
            x_o = ox0 + (ox1 - ox0) * tv
            z_o = oz0 + (oz1 - oz0) * tv
            row_f = []
            row_b = []
            for iu in range(n_u):
                tu = iu / (n_u - 1)
                px = s * (x_i + (x_o - x_i) * tu)
                pz = z_i + (z_o - z_i) * tu
                off = 0.022 if pz < 2.90 else 0.017
                row_f.append((px, coat_y(px, pz, off), pz))
                row_b.append((px, coat_y(px, pz, 0.002), pz))
            lap_pts.append(row_f)
            lap_back.append(row_b)
    n_rows = len(lap_pts)
    for ir in range(n_rows - 1):
        for iu in range(n_u - 1):
            a, b = lap_pts[ir][iu], lap_pts[ir + 1][iu]
            c, d_p = lap_pts[ir + 1][iu + 1], lap_pts[ir][iu + 1]
            mesh(marble, [a, b, c, d_p], [(0, 1, 2, 3) if s > 0 else (0, 3, 2, 1)])
        # Side skirt along outer lapel edge closes thickness down to coat surface.
        mesh(honed, [lap_pts[ir][-1], lap_pts[ir + 1][-1], lap_back[ir + 1][-1], lap_back[ir][-1]],
             [(0, 1, 2, 3) if s > 0 else (0, 3, 2, 1)])
    tube(polished, [r[-1] for r in lap_pts], [.009 - .004 * i / (n_rows - 1) for i in range(n_rows)], 8)
    tube(polished, [r[0] for r in lap_pts], [.008 - .004 * i / (n_rows - 1) for i in range(n_rows)], 7)

    # Carved chain of office.
    chain = []
    for i in range(13):
        u = i/12
        p = (s*(.47*u+.03*sin(pi*u)), -.48+.255*u**3, 2.32+.59*u**1.45)
        chain.append(p)
        if i % 2:
            oval(polished, p, (.045, .023, .045))
            oval(inlay, (p[0], p[1]-.018, p[2]), (.028, .009, .028))
    chain.extend([(s*.47, -.16, 2.921), (s*.47, -.06, 2.921), (s*.47, 0, 2.86)])
    tube(polished, chain, .014)

for m, y, r in [(polished, -.475, .123), (inlay, -.493, .098)]:
    oval(m, (0, y, 2.272), (r, .023, r), 32)
legend("M", 2.272, .129, -.519)
for z, y in [(2.61, -.414), (2.75, -.38)]:
    oval(marble, (0, y, z), (.024, .012, .024))
tube(marble, [(.016, -.432, 2.45), (.016, -.41, 2.66), (.016, -.382, 2.78),
              (.016, -.32, 2.86)], .007)

# Raised right forearm. The fingers curl round the bottle from the outside.
tube(honed, [(-.55, .025, 2.585), (-.68, -.018, 2.564), (-.754, -.122, 2.398),
            (-.81, -.25, 2.334), (-.9, -.42, 2.46), (-.976, -.515, 2.752)],
     [.257, .242, .202, .184, .185, .129], 32)
tube(marble, [(-.946, -.49, 2.615), (-.972, -.517, 2.777), (-1, -.53, 2.91)],
     [.121, .106, .09], 24)
tube(honed, [(-.95, -.49, 2.626), (-.966, -.51, 2.703)], [.145, .145], 24)
tube(polished, [(-.966, -.51, 2.7), (-.971, -.515, 2.72)], [.145, .143], 24)
oval(marble, (-1.005, -.517, 2.916), (.114, .123, .182), 24)
bx, by = -.912, -.61
lathe(marble, bx, by, [(2.747, .105), (2.756, .13), (2.77, .135), (3.283, .135),
      (3.32, .13), (3.36, .116), (3.4, .073), (3.429, .054), (3.693, .048)])
lathe(polished, bx, by, [(3.54, .052), (3.674, .052), (3.68, .06), (3.71, .06), (3.718, .049)])
lathe(honed, bx, by, [(3.562, .053), (3.607, .053)])
lathe(polished, bx, by, [(3.072, .137), (3.285, .137)])
lathe(inlay, bx, by, [(3.086, .138), (3.271, .138)])
legend("WINO", 3.185, .205, by-.142, bx)
for i in range(4):
    z = 3.028-.064*i
    tube(marble, [(bx+.161*cos(a), by-.159*sin(a), z-.031*j/8)
                  for j, a in enumerate([3.44-j*(.282-i*.016) for j in range(9)])],
         [.048, .045, .04, .039, .035, .034, .032, .029, .019], 12)
    a = 3.44-8*(.282-i*.016)
    oval(marble, (bx+.161*cos(a), by-.159*sin(a), z-.031), (.021, .022, .021))
tube(polished, [(-.99, -.455, 2.86), (-.849, -.489, 2.96),
            (-.766, -.55, 3.016), (-.755, -.638, 3.04)], [.067, .055, .048, .036], 14)


def wreath(x):
    # Inclined oval on a three-legged stand.
    for dx, y in [(-.27, -.45), (.27, -.45), (0, .41)]:
        tube(dark, [(x+dx, y, .24), (x, .02, 1.49)], .026)

    def point(a, r=0, depth=0):
        return Vector((x+(.36+r)*sin(a), -.288+.16*cos(a)-depth, .98+(.522+r)*cos(a)))

    tube(greens[0], [point(i*tau/48) for i in range(49)], .109, 12)
    for i in range(510):
        a = i*tau/510
        r = uniform(-.126, .126)
        p = point(a, .55*r, uniform(.012, .105))
        q = point(a+uniform(.11, .33), r*1.36, uniform(.075, .132))
        w = (q-p).cross(Vector((0, 1, 0))).normalized()*uniform(.014, .038)
        c = p.lerp(q, .48)
        mesh(rng.choice(greens), [p, c+w, q, c-w, c+Vector((0, -.021, 0))],
             [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)])
    for j in range(28):
        a = j*tau/28
        p = point(a, .056*(-1)**j, .137)
        m = red if (j//4) % 2 else ivory
        oval(m, p, (.047, .039, .047), 10)
        for i in range(7):
            t = i*tau/7+j
            oval(m, p+Vector((.041*sin(t), -.008, .041*cos(t))), (.026, .024, .026), 8)
        oval(gold, p+Vector((0, -.039, 0)), (.016, .009, .016), 8)
    for s in [-1, 1]:
        for m, shift in [(red, .024), (ivory, -.024)]:
            path = []
            for i in range(12):
                u = i/11
                path.append((x+s*(.265*u+.029*sin(7*u)+shift), -.38-.286*u-.034*sin(9*u),
                             1.48-1.10*u+shift*s))
            for p, q in zip(path, path[1:]):
                w = Vector((.0245, 0, 0))
                mesh(m, [Vector(p)-w, Vector(p)+w, Vector(q)+w, Vector(q)-w],
                     [(0, 1, 2, 3)])
        tube(red, [(x, -.39, 1.47), (x+.158*s, -.391, 1.58),
                   (x+.168*s, -.411, 1.51), (x, -.426, 1.47)], [.023, .05, .051, .02])
    oval(gold, (x, -.431, 1.47), (.046, .033, .046))


glass = material("Ruby", (.6, .015, .003), .23, .21)
shader = glass.node_tree.nodes["Principled BSDF"]
shader.inputs["Emission Color"].default_value = (.67, .012, .001, 1)
shader.inputs["Emission Strength"].default_value = .73

for side in [-1, 1]:
    transform = Matrix.Identity(4)
    wreath(side*1.354)
    for offset, y, scale in [(.25, -1.02, .83), (.53, -.92, 1), (.8, -1.06, .74), (1.1, -.96, .91)]:
        transform = Matrix.Translation((side*offset, y, .24)) @ Matrix.Scale(scale, 4)
        lathe(gold, 0, 0, [(0, .098), (.03, .098), (.047, .078)], 24)
        lathe(glass, 0, 0, [(.036, .081), (.07, .09), (.2, .09), (.24, .074)], 24)
        lathe(gold, 0, 0, [(.23, .08), (.24, .098), (.253, .095), (.27, .072)], 24)
        lathe(black, 0, 0, [(.27, .061), (.274, .061)], 24)
        bpy.ops.object.empty_add(location=transform @ Vector((0, 0, .274)))
        bpy.context.object.name = "Wick"

for m, (verts, faces) in groups.items():
    data = bpy.data.meshes.new(m.name)
    data.from_pydata(verts, [], faces)
    data.materials.append(m)
    data.polygons.foreach_set("use_smooth", [True]*len(faces))
    if m == face:
        attr = data.color_attributes.new(name="Relief", type="FLOAT_COLOR", domain="POINT")
        rgba = np.ones((len(verts), 4), dtype=np.float32)
        rgba[:, :3] = face_values.reshape(-1, 1)
        attr.data.foreach_set("color", rgba.ravel())
        data.color_attributes.active_color = attr
    bpy.context.collection.objects.link(bpy.data.objects.new(m.name, data))

# Consolidate the stepped masonry and lettering with the sculpture.
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.object.select_by_type(type='MESH')
bpy.data.objects["Portrait"].select_set(False)
bpy.context.view_layer.objects.active = bpy.data.objects["Marble"]
bpy.ops.object.join()
bpy.context.object.name = "Grzegorz"
bpy.ops.export_scene.gltf(filepath=str(out/"grzes.glb"), export_format="GLB", export_vertex_color="ACTIVE")
