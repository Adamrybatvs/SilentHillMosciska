## Footstep player shared by the player and the NPCs.
## Call walked(dist) every frame with the metres moved on the ground; a step sounds every half
## stride. The surface under the foot comes from a ray down: the hit triangle (face_index of the
## street's trimesh collision) gives the mesh surface, its material name gives the kind.
## Samples: audio/steps/<kind>_<n>.wav, cut from ElevenLabs sound effects by
## sound_design/cut_footsteps.py (prompts in audio/steps/steps.json).
class_name Footsteps
extends AudioStreamPlayer3D

const KINDS := ["asphalt", "concrete", "grass", "gravel", "dirt", "wood"]
const DEFAULT_KIND := "concrete"
const BASE_DB := -6.0                      # the cut samples are loud; per-walker gain_db adds to this

## Material name (street materials.json) -> footstep kind. Names not listed count as concrete.
const MATERIAL_KIND := {
	"Asphalt.001": "asphalt", "AsphaltPatch": "asphalt", "Road seam": "asphalt",
	"GroundGrass": "grass", "Spring field": "grass", "Foliage": "grass",
	"Kwiaty 0": "grass", "Kwiaty 1": "grass", "Kwiaty 2": "grass", "Kwiaty 3": "grass",
	"Szuter placu": "gravel", "Żwir polny": "gravel", "Żwir z piaskiem": "gravel", "Lane aggregate": "gravel",
	"Ubita ziemia": "dirt", "Ujeżdżona ziemia": "dirt", "Dry wheel rut": "dirt", "Sand": "dirt", "Słoma": "dirt",
	"Deski wiaty": "wood", "ShedBoards.001": "wood", "Modrzew": "wood", "WoodDark": "wood",
	"Stained boards 0": "wood", "Stained boards 1": "wood", "Stained boards 2": "wood",
	"Stara sosna 0": "wood", "Stara sosna 1": "wood", "Stara sosna 2": "wood", "Stara sosna 3": "wood",
}

static var _samples := {}                  # kind -> Array[AudioStream]
static var _mesh_info := {}                # collider instance id -> {"ends": PackedInt32Array, "kinds": Array}

var stride := 1.4                          # metres per full gait cycle (two steps)
var gain_db := 0.0                         # added to every step (running is louder)
var pitch_base := 1.0                      # above 1 for a lighter walker
var exclude: Array[RID] = []               # bodies the ground ray must skip (the walker's own)
var kind := DEFAULT_KIND                   # surface of the last step
var _travel := 0.0
var _next := 0.0


func _ready() -> void:
	_load_samples()
	max_polyphony = 3
	bus = &"SFX"                           # SFX volume slider in the Esc menu
	if unit_size == 10.0:                  # untouched default: footsteps carry a few metres only
		unit_size = 1.8
	if max_distance == 0.0:
		max_distance = 28.0
	attenuation_filter_cutoff_hz = 9000.0
	reset()


## Starts a new walk: the first foot lands a quarter cycle in, as the leg swing animations do.
func reset() -> void:
	_travel = 0.0
	_next = stride * 0.25


## Metres moved on the ground since the last call.
func walked(dist: float) -> void:
	if dist <= 0.0:
		return
	_travel += dist
	if _travel >= _next:
		_next = _travel + stride * 0.5
		step()


## Plays one footstep now (also used for landing after a jump).
func step(extra_db: float = 0.0) -> void:
	kind = surface_at(get_world_3d(), global_position, exclude)
	var list: Array = _samples.get(kind, [])
	if list.is_empty():
		list = _samples.get(DEFAULT_KIND, [])
	if list.is_empty():
		return
	stream = list.pick_random()
	pitch_scale = pitch_base * randf_range(0.92, 1.08)
	volume_db = BASE_DB + gain_db + extra_db + randf_range(-1.5, 1.0)
	play()


## Footstep kind of the ground under `pos` (collision layer 1).
static func surface_at(world: World3D, pos: Vector3, skip: Array[RID] = []) -> String:
	if world == null:
		return DEFAULT_KIND
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos - Vector3(0, 1.2, 0), 1)
	q.exclude = skip
	var hit := world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return DEFAULT_KIND
	return kind_of_hit(hit)


static func kind_of_hit(hit: Dictionary) -> String:
	var body: Object = hit.get("collider")
	if body == null:
		return DEFAULT_KIND
	if body.has_meta("footstep_kind"):
		return body.get_meta("footstep_kind")
	var mi := (body as Node).get_parent() as MeshInstance3D if body is Node else null
	if mi == null or mi.mesh == null:
		return DEFAULT_KIND
	var info: Dictionary = _info_for(body, mi)
	var face: int = hit.get("face_index", -1)
	var ends: PackedInt32Array = info["ends"]
	for s in ends.size():
		if face < ends[s]:
			return info["kinds"][s]
	return info["kinds"][0] if info["kinds"].size() > 0 else DEFAULT_KIND


## Triangle ranges per surface, in the order Mesh.create_trimesh_shape() lists the faces.
static func _info_for(body: Object, mi: MeshInstance3D) -> Dictionary:
	var id := body.get_instance_id()
	if _mesh_info.has(id):
		return _mesh_info[id]
	var mesh := mi.mesh
	var ends := PackedInt32Array()
	var kinds := []
	var total := 0
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh:
			# Only the counts: surface_get_arrays() fetches the mesh back from the graphics card, and the
			# game stood still for 12-29 ms at the first step on every new piece of ground.
			var indices: int = mesh.surface_get_array_index_len(s)
			total += (indices if indices > 0 else mesh.surface_get_array_len(s)) / 3
		else:
			var arrays := mesh.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += (idx.size() if idx != null and idx.size() > 0 else verts.size()) / 3
		ends.append(total)
		var mat := mesh.surface_get_material(s)
		kinds.append(MATERIAL_KIND.get(mat.resource_name, DEFAULT_KIND) if mat else DEFAULT_KIND)
	var info := {"ends": ends, "kinds": kinds}
	_mesh_info[id] = info
	return info


static func _load_samples() -> void:
	if not _samples.is_empty():
		return
	for k in KINDS:
		var list: Array = []
		var i := 1
		while ResourceLoader.exists("res://audio/steps/%s_%d.wav" % [k, i]):
			list.append(load("res://audio/steps/%s_%d.wav" % [k, i]))
			i += 1
		_samples[k] = list
