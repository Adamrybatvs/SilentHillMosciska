## Lemiesz Mościska: the team that has won one match in its life poses for a photograph in front of the far goal.
## Eight players (build_lemiesz.py), standing arm in arm and lying in front; they blink, breathe and turn their
## heads to the player when he comes close, otherwise to the phone taped to a stick that takes the picture. Only by day:
## in the fog and at night nobody is there. Also what hangs on the pitch all the time: the club's banner on the fence,
## the season's table on the board, the net and the ball (prints from make_lemiesz.py).
extends Node3D

const HERE := "res://characters/lemiesz/"
const CREW := Vector3(252.75, 0.0, -16.93)            # they face west, into the sun and the road
const PHONE := Vector3(-4.3, 1.42, 0.0)               # from the crew, in the world's directions
const NOTICE := 7.5                                   # metres: closer than that they look at you
const AWAKE := 60.0
const AWOKADO := 2

var main: Node
var atmo: Node
var cam: Camera3D
var crew: Node3D
var people: Array[Dictionary] = []                    # body, head, lids, yaw, pitch, blink, own phase
var walls: StaticBody3D
var clock := 0.0
var awokado := preload("res://characters/awokado/awokado.gd").new()


func _ready() -> void:
	name = "Lemiesz"
	main = get_parent()
	cam = main.player.cam
	_banner()
	_board()
	_net()
	_team()
	_phone()
	await main.ready
	atmo = main.get_node("Atmosphere")
	atmo.mode_changed.connect(func(_m: String) -> void: _here())
	_here()


func _here() -> void:
	var day: bool = atmo.mode == "day"
	crew.visible = day
	awokado.set_available(day, atmo.mode == "night")
	walls.process_mode = Node.PROCESS_MODE_INHERIT if day else Node.PROCESS_MODE_DISABLED
	for shape: CollisionShape3D in walls.get_children():
		shape.disabled = not day
	set_process(day)


# ---------------------------------------------------------------- the men
func _team() -> void:
	crew = Node3D.new()
	crew.position = CREW
	crew.rotation.y = -PI / 2
	add_child(crew)
	var mat := ShaderMaterial.new()
	mat.shader = preload("ekipa.gdshader")
	mat.set_shader_parameter("stroje", preload("stroje.png"))
	mat.set_shader_parameter("ziarno", preload("ziarno.png"))
	var model: Node3D = preload("ekipa.glb").instantiate()
	crew.add_child(model)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
	for i in 8:
		var head: MeshInstance3D = model.find_child("P%d_head" % i, true, false)
		var lids: MeshInstance3D = model.find_child("P%d_lids" % i, true, false)
		lids.visible = false
		lids.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		people.append({"body": model.find_child("P%d_body" % i, true, false), "head": head, "lids": lids,
			"yaw": 0.0, "pitch": 0.0, "blink": randf_range(0.5, 5.0), "phase": randf() * TAU, "late": randf_range(1.6, 3.4)})
	crew.add_child(awokado)
	awokado.setup(people[AWOKADO].head)
	var ball := MeshInstance3D.new()
	var round_ := SphereMesh.new()
	round_.radius = 0.11
	round_.height = 0.22
	round_.radial_segments = 32
	round_.rings = 16
	ball.mesh = round_
	ball.material_override = _print(preload("pilka.png"), 0.55)
	ball.position = Vector3(0.015, 0.11, 1.10)
	ball.rotation = Vector3(0.5, 0.4, 0.9)
	crew.add_child(ball)
	walls = StaticBody3D.new()
	crew.add_child(walls)
	for w: Array in [[Vector3(0, 0.95, 0.02), Vector3(3.7, 1.9, 0.5)], [Vector3(0, 0.35, 0.98), Vector3(3.5, 0.7, 0.7)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = w[1]
		shape.position = w[0]
		walls.add_child(shape)


func _process(dt: float) -> void:
	awokado.update_focus(main.player)
	var from := crew.to_local(cam.global_position)
	if from.length() > AWAKE:
		return
	clock += dt
	var phone := Vector3(0.0, PHONE.y, -PHONE.x)
	for i in people.size():
		var p := people[i]
		var head: MeshInstance3D = p.head
		var breath := sin(clock * 1.5 + p.phase)
		(p.body as MeshInstance3D).scale.y = 1.0 + 0.0022 * breath
		var at := head.position
		var to := (from if from.distance_to(at) < NOTICE and from.z > at.z + 0.3 else phone) - at
		var yaw := clampf(atan2(to.x, to.z), -1.0, 1.0) + 0.02 * sin(clock * 0.61 + p.phase * 2.0)
		var pitch := clampf(-atan2(to.y - 0.12, Vector2(to.x, to.z).length()), -0.45, 0.35) + 0.012 * breath
		var k := 1.0 - exp(-dt * p.late)
		p.yaw = lerpf(p.yaw, yaw, k)
		p.pitch = lerpf(p.pitch, pitch, k)
		head.basis = Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, p.pitch)
		p.blink -= dt
		p.lids.visible = p.blink < 0.0
		if p.blink < -0.13:
			p.blink = randf_range(1.8, 6.0)


## The phone that takes the picture: taped to a rake handle stuck in the turf.
func _phone() -> void:
	var stand := Node3D.new()
	stand.position = Vector3(0.12, 0.0, -PHONE.x)
	stand.rotation = Vector3(0.03, 0.0, 0.05)
	crew.add_child(stand)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.33, 0.2)
	wood.roughness = 0.9
	var stick := CylinderMesh.new()
	stick.top_radius = 0.013
	stick.bottom_radius = 0.016
	stick.height = 1.5
	stick.radial_segments = 10
	_part(stand, stick, wood, Vector3(0, 0.74, 0))
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.02, 0.024)
	black.roughness = 0.25
	var phone := BoxMesh.new()
	phone.size = Vector3(0.158, 0.076, 0.009)
	_part(stand, phone, black, Vector3(0, PHONE.y, 0.021))
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.05, 0.06, 0.07)
	screen.emission_enabled = true
	screen.emission = Color(0.20, 0.27, 0.20)
	screen.roughness = 0.12
	var glass := QuadMesh.new()
	glass.size = Vector2(0.146, 0.068)
	_part(stand, glass, screen, Vector3(0, PHONE.y, 0.0262))
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.45, 0.46, 0.47)
	silver.roughness = 0.35
	silver.metallic = 0.4
	var tape := BoxMesh.new()
	tape.size = Vector3(0.03, 0.082, 0.042)
	_part(stand, tape, silver, Vector3(0.0, PHONE.y, 0.006))


func _part(to: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	to.add_child(m)


# ---------------------------------------------------------------- what hangs on the pitch
func _print(picture: Texture2D, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = picture
	mat.roughness = rough
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


## A sheet of cols x rows cells; `at(u, v)` gives the place, u to the right and v down as one sees its front.
func _sheet(cols: int, rows: int, at: Callable, mat: Material, tile := Vector2.ONE, turned := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows + 1:
		for c in cols + 1:
			var uv := Vector2(float(c) / cols, float(r) / rows)
			st.set_uv(uv * tile)
			st.add_vertex(at.call(uv.x, uv.y))
	for r in rows:
		for c in cols:
			var a := r * (cols + 1) + c
			var quad := [a, a + 1, a + cols + 2, a, a + cols + 2, a + cols + 1]
			if turned:
				quad.reverse()
			for k: int in quad:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	add_child(m)
	return m


## Vinyl tied to the fence on the road's side: it sags between the ties and bellies in the wind that is long gone.
func _banner() -> void:
	var posts := [Vector2(236.86, 2.79), Vector2(239.97, 2.54), Vector2(243.1, 2.25)]
	var at := func(u: float, v: float) -> Vector3:
		var x: float = lerpf(posts[0].x + 0.07, posts[2].x - 0.07, u)
		var half := 0 if x < posts[1].x else 1
		var z: float = lerpf(posts[half].y, posts[half + 1].y, inverse_lerp(posts[half].x, posts[half + 1].x, x))
		var tie := absf(sin(u * PI * 9.0))                # 0 at an eyelet
		var sag := 0.022 * tie * (1.0 - v) - 0.012 * tie * v
		var belly := (0.022 * sin(u * 17.0 + v * 2.1) + 0.012 * sin(u * 41.0 + 1.0 - v * 3.0)) * sin(PI * clampf(v, 0.04, 0.96))
		return Vector3(x, 0.985 - 0.86 * v - sag, z + 0.075 + belly)
	var front := _sheet(90, 10, at, _print(preload("baner.png"), 0.5))
	front.name = "Baner"
	var back := StandardMaterial3D.new()
	back.albedo_color = Color(0.62, 0.62, 0.58)
	back.roughness = 0.6
	_sheet(90, 10, func(u: float, v: float) -> Vector3: return at.call(u, v) - Vector3(0, 0, 0.004), back, Vector2.ONE, true)


## The season so far, over the empty board by the entrance.
func _board() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.86, 1.09)
	var m := MeshInstance3D.new()
	m.name = "Tabela"
	m.mesh = quad
	m.material_override = _print(preload("tablica.png"), 0.6)
	m.rotation.y = 0.0482
	m.position = Vector3(223.85, 1.68, 2.7025) + m.basis.z * 0.014
	add_child(m)


## Blue cord on the bare goal: the slope at the back and the two sides.
func _net() -> void:
	var mat := _print(preload("siatka.png"), 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bar := Vector3(254.02, 1.97, -14.42)             # the crossbar's south end; the other one is `wide` further north
	var foot := 1.27
	var wide := 5.0
	var slope := Vector2(foot, bar.y).length()
	var back := func(u: float, v: float) -> Vector3:
		var belly := 0.10 * sin(PI * v) * (0.6 + 0.4 * absf(sin(u * PI * 3.0)))
		var top := 0.03 * absf(sin(u * PI * 8.0)) * (1.0 - v)
		return Vector3(bar.x + foot * v + belly * 0.8, bar.y * (1.0 - v) - top + 0.01, bar.z - wide * u)
	var nets: Array[MeshInstance3D] = [_sheet(48, 12, back, mat, Vector2(wide, slope) / 0.24)]
	for end: float in [bar.z, bar.z - wide]:
		var side := func(u: float, v: float) -> Vector3:
			return Vector3(bar.x + foot * u * v, bar.y * (1.0 - v) + 0.01, end + 0.04 * sin(PI * v) * sin(PI * u))
		var m := _sheet(8, 12, side, mat, Vector2(foot, bar.y) / 0.24)
		nets.append(m)
	for m in nets:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
