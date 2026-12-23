@tool
## Finds the window panes in the street meshes and prepares them for window_room.gdshader, which draws
## a furnished room, curtains and flower pots behind the glass. Every pane is a separate thin box in
## street.glb, so its size and place are read from the mesh; nothing has to be marked in Blender.
##
## Per pane:  UV = metres from its centre (right, up), UV2 = half its size,
##            COLOR = (random, has lace curtain, second random, 1)
## The strips of the modelled lace ("Firanka") hang outside the glass; they are dropped and the shader
## draws the lace inside. Roof lights, cars and the shop front keep the plain glass.
class_name WindowPanes
extends RefCounted

const GLASS := ["Glass", "Odbicie nieba"]
const LACE := "Firanka"
const SKIP := ["Door", "Wejście sklepu", "Witryna i gablotka"]     # rebuilt or cut by other scripts
const THICKEST := 0.12                                              # m
const SMALLEST := 0.28


## Returns true if the mesh was rebuilt.
static func furnish(mi: MeshInstance3D, root: Node, room: ShaderMaterial) -> bool:
	if String(mi.name) in SKIP:
		return false
	var old := mi.mesh
	var names := []
	for s in old.get_surface_count():
		var src := old.surface_get_material(s)
		names.append(src.resource_name if src else "")
	if "Tyre" in names or not GLASS.any(func(n): return n in names):
		return false
	var xf := mi.transform
	var up := mi.get_parent()
	while up != null and up != root:
		if up is Node3D:
			xf = up.transform * xf
		up = up.get_parent()
	var lace := PackedVector3Array()
	for s in names.size():
		if names[s] == LACE:
			lace.append_array(xf * (old.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var mesh := ArrayMesh.new()
	var active := []
	var found := false
	for s in names.size():
		var arrays := old.surface_get_arrays(s)
		var parts := []                                            # [arrays, material]
		if names[s] in GLASS:
			var split := _split(arrays, xf, lace)
			if split[0] != null:
				found = true
				parts.append([split[0], room])
			if split[1] != null:
				parts.append([split[1], mi.get_active_material(s)])
		elif names[s] != LACE:
			parts.append([arrays, mi.get_active_material(s)])
		for p in parts:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p[0])
			mesh.surface_set_material(mesh.get_surface_count() - 1, old.surface_get_material(s))
			active.append(p[1])
	if not found:
		return false
	for s in old.get_surface_count():
		mi.set_surface_override_material(s, null)
	mi.mesh = mesh
	for s in active.size():
		mi.set_surface_override_material(s, active[s])
	return true


## [room arrays or null, plain glass arrays or null]
static func _split(arrays: Array, xf: Transform3D, lace: PackedVector3Array) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		idx = arrays[Mesh.ARRAY_INDEX]
	else:
		idx = PackedInt32Array(range(v.size()))
	# corners at the same place belong together, triangles that share one form a pane
	var ids := {}
	var weld := PackedInt32Array()
	var parent := PackedInt32Array()
	weld.resize(v.size())
	for i in v.size():
		var key := Vector3i((v[i] * 2000.0).round())
		if not ids.has(key):
			ids[key] = parent.size()
			parent.append(parent.size())
		weld[i] = ids[key]
	for t in range(0, idx.size(), 3):
		var a := _find(parent, weld[idx[t]])
		parent[_find(parent, weld[idx[t + 1]])] = a
		parent[_find(parent, weld[idx[t + 2]])] = a
	var panes := {}
	for t in range(0, idx.size(), 3):
		var r := _find(parent, weld[idx[t]])
		if not panes.has(r):
			panes[r] = []
		panes[r].append(t)

	var room := _empty()
	var plain := _empty()
	for tris: Array in panes.values():
		var facing := Vector3.ZERO
		var largest := 0.0
		for t in tris:
			var c := (xf * v[idx[t + 1]] - xf * v[idx[t]]).cross(xf * v[idx[t + 2]] - xf * v[idx[t]])
			if c.length() > largest:
				largest = c.length()
				facing = c.normalized()
		var right := Vector3.UP.cross(facing).normalized()
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for t in tris:
			for k in 3:
				var w := xf * v[idx[t + k]]
				var q := Vector3(w.dot(right), w.y, w.dot(facing))
				lo = lo.min(q)
				hi = hi.max(q)
		var size := hi - lo
		var upright := absf(facing.y) < 0.2 and size.z < THICKEST and minf(size.x, size.y) > SMALLEST
		var mid := (lo + hi) * 0.5
		var centre := right * mid.x + Vector3.UP * mid.y + facing * mid.z
		var seed_a := float(absi(hash(Vector3i((centre * 100.0).round()))) % 256) / 255.0
		var seed_b := float(absi(hash(Vector3i((centre * 100.0).round()) + Vector3i(7, 3, 1))) % 256) / 255.0
		var laced := 0.0
		for w in lace:
			if absf(w.dot(right) - mid.x) < size.x * 0.5 and absf(w.y - mid.y) < size.y * 0.5 \
					and absf(w.dot(facing) - mid.z) < 0.25:
				laced = 1.0
				break
		for t in tris:
			# outward normal of this side of the pane; the edges of the box stay plain
			var n := (xf.basis * (nr[idx[t]] + nr[idx[t + 1]] + nr[idx[t + 2]])).normalized()
			var flat := upright and absf(n.dot(facing)) > 0.7
			var to := room if flat else plain
			var r := Vector3.UP.cross(n).normalized()
			for k in 3:
				var i := idx[t + k]
				to[0].append(v[i])
				to[1].append(nr[i])
				if flat:
					var d := xf * v[i] - centre
					to[2].append(Vector2(d.dot(r), d.y))
					to[3].append(Vector2(size.x, size.y) * 0.5)
					to[4].append(Color(seed_a, laced, seed_b))
	return [_pack(room, true), _pack(plain, false)]


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i


static func _empty() -> Array:
	return [[], [], [], [], []]


static func _pack(from: Array, pane: bool) -> Variant:
	if from[0].is_empty():
		return null
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = PackedVector3Array(from[0])
	out[Mesh.ARRAY_NORMAL] = PackedVector3Array(from[1])
	if pane:
		out[Mesh.ARRAY_TEX_UV] = PackedVector2Array(from[2])
		out[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(from[3])
		out[Mesh.ARRAY_COLOR] = PackedColorArray(from[4])
	return out
