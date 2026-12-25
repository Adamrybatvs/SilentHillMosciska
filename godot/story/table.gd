## The table in front of Jacek's fence, from Friday on (story/days.gd): a door on beer crates, an oilcloth, and Tuesday's five
## glasses as they were left. Four stand; the fifth lies on the player's side, where his hand was. Two crates to sit on.
## After dark a lantern burns on it. Only the player bumps into it (layer SOLID); the monsters' map has a hole there
## (footprint(), characters/spider/spiders.gd).
extends Node3D

const Things = preload("res://story/items.gd")
const AT := Vector3(-15.9, 0.0, 6.35)
const SIZE := Vector3(1.36, 0.64, 0.72)               # metres, with the top
const SOLID := 1 << 9                                 # as Awokado's (characters/awokado/patrol.gd)
const CRATE := Vector3(0.40, 0.285, 0.31)
const SEATS := [Vector2(-1.25, 0.0), Vector2(1.25, 0.0)]      # from the middle of the table

var main: Node
var lantern := OmniLight3D.new()
var flame := MeshInstance3D.new()
var bottle: Node3D
var spot: Interactable                                # E at the table


static func footprint() -> PackedVector3Array:
	var x := SIZE.x / 2.0
	var z := SIZE.z / 2.0
	return PackedVector3Array([AT + Vector3(-x, 0, -z), AT + Vector3(x, 0, -z), AT + Vector3(x, 0, z), AT + Vector3(-x, 0, z)])


func _ready() -> void:
	name = "CrateTable"
	position = AT
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(AT + Vector3.UP * 1.5, AT + Vector3.DOWN, 1))
	position.y = hit.position.y if hit else 0.0
	_build()
	var body := StaticBody3D.new()
	body.collision_layer = SOLID
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = SIZE
	shape.position.y = SIZE.y / 2.0
	body.add_child(shape)
	add_child(body)
	main.player.collision_mask |= SOLID
	spot = Interactable.new()
	spot.position = Vector3(0, SIZE.y + 0.12, 0.05)
	spot.reach = 2.7
	spot.enabled = false
	add_child(spot)
	var atmo: Node = main.get_node("Atmosphere")
	atmo.mode_changed.connect(_light)
	_light(atmo.mode)


func _light(mode: String) -> void:
	lantern.visible = mode != "day"
	flame.visible = lantern.visible


## The wine on the table, or off it.
func set_bottle(on: bool) -> void:
	if on == is_instance_valid(bottle):
		return
	if not on:
		bottle.queue_free()
		bottle = null
		return
	bottle = Things.model("wino")
	bottle.rotation = Vector3(PI / 2, -0.12, 0)            # upright again
	bottle.scale = Vector3.ONE / 0.75
	bottle.position = Vector3(0.12, SIZE.y + 0.146, 0.06)
	add_child(bottle)


# ---------------------------------------------------------------- model
func _build() -> void:
	var crate := _crate()
	var red := Things._mat("8c2320", 0.6)
	var yellow := Things._mat("b98a1d", 0.6)
	for side: int in [-1, 1]:
		for level in 2:
			var c := Things._part(self, crate, Vector3(0.44 * side + 0.02 * level, CRATE.y * (level + 0.5), 0.02 * side), red if (side + level) % 2 else yellow)
			c.rotation.y = 0.05 * side - 0.09 * level
	for i in SEATS.size():
		var seat := Things._part(self, crate, Vector3(SEATS[i].x, CRATE.x / 2, SEATS[i].y), yellow if i else red)
		seat.rotation = Vector3(0, 0.12 - 0.3 * i, PI / 2)    # on end: 40 cm high
	# an old door, with an oilcloth that hangs over its edge
	Things._part(self, Things._box(SIZE.x, 0.035, SIZE.z), Vector3(0, SIZE.y - 0.047, 0), Things._mat("6d5a43", 0.9))
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = preload("res://ui/bag/cerata.png")
	cloth.uv1_triplanar = true
	cloth.uv1_scale = Vector3.ONE * 1.1
	cloth.roughness = 0.35
	Things._part(self, Things._box(1.24, 0.006, SIZE.z + 0.016), Vector3(0.01, SIZE.y - 0.026, 0), cloth)
	for side: int in [-1, 1]:
		Things._part(self, Things._box(1.24, 0.12, 0.006), Vector3(0.01, SIZE.y - 0.085, side * (SIZE.z / 2 + 0.008)), cloth)
	var top := SIZE.y - 0.023
	var glass := Things._lathe([Vector2(0, 0), Vector2(0.027, 0), Vector2(0.029, 0.004), Vector2(0.034, 0.092), Vector2(0.032, 0.092),
		Vector2(0.027, 0.010), Vector2(0, 0.010)])
	var clear := Things._glass("e6efe9", 0.28)
	for at: Vector2 in [Vector2(-0.50, 0.02), Vector2(0.50, -0.04), Vector2(-0.31, -0.24), Vector2(0.03, -0.25)]:
		Things._part(self, glass, Vector3(at.x, top, at.y), clear)
	var fallen := Things._part(self, glass, Vector3(-0.17, top + 0.031, 0.235), clear)
	fallen.rotation = Vector3(0, 0.5, -PI / 2 - 0.05)
	# the wine that was in it
	var edge := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		edge.append(Vector2(cos(a) * 1.7, sin(a)) * (0.062 + 0.012 * sin(a * 3.0 + 0.6) + 0.008 * sin(a * 7.0)))
	Things._part(self, Things._slab(edge, 0.002, 0.0, 0.0008), Vector3(0.02, top + 0.0006, 0.245), Things._mat("4b0d18", 0.25))
	# a lantern
	var tin := Things._mat("3c4a3e", 0.5, 0.4)
	var lamp := Node3D.new()
	lamp.position = Vector3(0.33, top, -0.20)
	add_child(lamp)
	Things._part(lamp, Things._lathe([Vector2(0, 0), Vector2(0.062, 0), Vector2(0.066, 0.01), Vector2(0.060, 0.045), Vector2(0.03, 0.055), Vector2(0, 0.056)]), Vector3.ZERO, tin)
	Things._part(lamp, Things._lathe([Vector2(0.030, 0.055), Vector2(0.046, 0.095), Vector2(0.040, 0.150), Vector2(0.030, 0.170)]), Vector3.ZERO, Things._glass("f3e7c8", 0.22))
	Things._part(lamp, Things._lathe([Vector2(0.032, 0.168), Vector2(0.040, 0.176), Vector2(0.024, 0.205), Vector2(0, 0.210)]), Vector3.ZERO, tin)
	for side: int in [-1, 1]:
		Things._part(lamp, Things._box(0.006, 0.15, 0.006), Vector3(0.056 * side, 0.118, 0), tin)
	var drop := SphereMesh.new()
	drop.radius = 0.013
	drop.height = 0.055
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(5.0, 3.0, 1.1)
	drop.material = glow
	flame.mesh = drop
	flame.position.y = 0.10
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(flame)
	lantern.light_color = Color("ffb259")
	lantern.light_energy = 1.6
	lantern.omni_range = 7.0
	lantern.omni_attenuation = 1.1
	lantern.light_volumetric_fog_energy = 2.0
	lantern.position.y = 0.30
	lamp.add_child(lantern)


## A plastic beer crate: a floor, corner posts, a broad rim and a rail on each side.
static func _crate() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := CRATE / 2.0
	var bars := [[Vector3(CRATE.x, 0.02, CRATE.z), Vector3(0, -half.y + 0.01, 0)]]
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			bars.append([Vector3(0.035, CRATE.y, 0.035), Vector3(sx * (half.x - 0.0175), 0, sz * (half.z - 0.0175))])
	for s: int in [-1, 1]:
		for row: Array in [[0.07, half.y - 0.035], [0.05, -0.01], [0.055, -half.y + 0.0275]]:
			bars.append([Vector3(CRATE.x - 0.01, row[0], 0.012), Vector3(0, row[1], s * (half.z - 0.008))])
			bars.append([Vector3(0.012, row[0], CRATE.z - 0.01), Vector3(s * (half.x - 0.008), row[1], 0)])
	for bar: Array in bars:
		tool.append_from(Things._box(bar[0].x, bar[0].y, bar[0].z), 0, Transform3D(Basis(), bar[1]))
	return tool.commit()


func _process(_dt: float) -> void:
	if lantern.visible:
		var t := Time.get_ticks_msec() * 0.001
		lantern.light_energy = 1.6 + 0.16 * sin(t * 9.0) + 0.12 * sin(t * 23.0)
