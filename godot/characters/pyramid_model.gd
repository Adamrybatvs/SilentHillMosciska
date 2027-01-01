## Articulated figure in metres, facing -Z. Blade extends along the grip's +Z.
extends Node3D

var patina := NoiseTexture2D.new()
var iron: Material
var rim: Material
var skin: Material
var hide_mat: Material
var cloth: Material
var torso := Node3D.new()
var hood := Node3D.new()
var grip := Node3D.new()
var apron: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var wrists: Array[Node3D] = []
var chains: Array[Node3D] = []
var glow := OmniLight3D.new()


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.045
	noise.fractal_octaves = 6
	patina.noise = noise
	patina.seamless = true
	iron = _material("56332e", 0.62, 0.065)
	rim = _material("8e8279", 0.82, -0.07)
	skin = _material("827777", 0, 0.052)
	hide_mat = _material("362826", 0.1, -0.09)
	cloth = _material("867969", 0, 0.018)
	add_child(torso)
	torso.add_child(hood)
	add_child(grip)
	_body()
	_helmet()
	_blade()


func _material(color: String, metal: float, stain: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://characters/pyramid.gdshader")
	mat.set_shader_parameter("tint", Color(color))
	mat.set_shader_parameter("metal", metal)
	mat.set_shader_parameter("stain", stain)
	mat.set_shader_parameter("patina", patina)
	return mat


func _part(parent: Node3D, mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	piece.position = at
	parent.add_child(piece)
	return piece


func _oval(parent: Node3D, at: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radial_segments = 16
	ball.rings = 10
	var part := _part(parent, ball, mat, at)
	part.scale = radii * 2.0
	return part


func _bar(parent: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var rod := CylinderMesh.new()
	rod.radial_segments = 8
	rod.top_radius = width
	rod.bottom_radius = width
	rod.height = a.distance_to(b)
	_part(parent, rod, mat, (a + b) / 2.0).quaternion = Quaternion(Vector3.UP, a.direction_to(b))


## Elliptical sections [height, half width, depth]. Leave a slit and an uneven hem on the skirt.
func _profile(parent: Node3D, rows: Array, mat: Material, skirt := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 48
	for j in rows.size():
		var row: Array = rows[j]
		for i in N + 1:
			var a := TAU * i / N
			var y: float = row[0]
			var fold := 1.0
			if skirt:
				var hem := 1.0 - smoothstep(-0.74, -0.12, y)
				a += 0.22 + (1.0 - 2.0 * i / N) * 0.08 * hem
				y += hem * (0.035 * sin(7 * a) + 0.024 * sin(19 * a))
				if j == 0 and i % 7 == 3:
					y += 0.09
				fold += (0.025 + 0.032 * hem) * sin(12 * a + y) + 0.024 * sin(7 * a)
			st.add_vertex(Vector3(sin(a) * row[1] * fold, y, -cos(a) * row[2] * fold))
			if i and j:
				var k := j * (N + 1) + i
				for idx: int in [k-N-2, k-N-1, k-1, k-1, k-N-1, k]:
					st.add_index(idx)
	st.generate_normals()
	return _part(parent, st.commit(), mat)


func _body() -> void:
	_profile(torso, [[-0.09,0.22,0.16],[0.12,0.19,0.14],[0.32,0.29,0.19],
		[0.47,0.34,0.20],[0.55,0.29,0.15],[0.65,0.10,0.11]], skin)
	_profile(torso, [[-0.1,0.24,0.18],[0.11,0.207,0.155],[0.24,0.26,0.19],
		[0.37,0.32,0.214],[0.46,0.31,0.215]], cloth)
	apron = _profile(self, [[-0.83,0.40,0.35],[-0.74,0.39,0.34],[-0.49,0.36,0.31],
		[-0.22,0.32,0.235],[-0.12,0.30,0.22],[0.04,0.22,0.175]], cloth, true)
	_profile(torso, [[-0.025,0.261,0.193],[0.10,0.23,0.18]], hide_mat)
	for y in [0.0, 0.075]:
		_profile(torso, [[y,0.261-y*0.24,0.198-y*0.1],[y+0.013,0.261-y*0.24,0.198-y*0.1]], iron)
	for side: int in [-1, 1]:
		var x := side * 0.064
		_bar(torso, Vector3(x,0,-0.20), Vector3(x,0.086,-0.19), 0.01, rim)
		_bar(torso, Vector3(side*0.17,0.34,-0.174), Vector3(side*0.24,0.56,-0.085), 0.03, hide_mat)
		_oval(torso, Vector3(side*0.17,0.345,-0.197), Vector3.ONE*0.019, rim)
		_oval(torso, Vector3(side*0.32,0.47,0), Vector3(0.135,0.156,0.135), skin)
		var upper := _profile(self, [[0,0.111,0.11],[0.10,0.126,0.119],[0.23,0.112,0.124],
			[0.33,0.082,0.082],[0.415,0.076,0.074]], skin)
		arms.append(upper)
		var lower := _profile(self, [[-0.05,0.064,0.06],[0.06,0.098,0.096],[0.14,0.094,0.10],
			[0.29,0.064,0.071],[0.405,0.053,0.059]], skin)
		_profile(lower, [[0.295,0.073,0.08],[0.372,0.071,0.074]], iron)
		wrists.append(lower)
		var leg := Node3D.new()
		add_child(leg)
		legs.append(leg)
		leg.position = Vector3(side * 0.14, 1.12, 0)
		_profile(leg, [[-1.04,0.091,0.097],[-0.92,0.086,0.10],[-0.69,0.12,0.13],
			[-0.54,0.10,0.12],[-0.21,0.122,0.13],[0,0.079,0.11]], hide_mat)
		_oval(leg, Vector3(0,-1.02,-0.063), Vector3(0.115,0.10,0.202), hide_mat)
		_oval(leg, Vector3(0,-1.08,-0.07), Vector3(0.118,0.043,0.209), iron)
	_bar(torso, Vector3(0.064,0,-0.20), Vector3(-0.064,0,-0.20), 0.009, rim)
	_bar(torso, Vector3(0.064,0.086,-0.19), Vector3(-0.064,0.086,-0.19), 0.009, rim)
	_oval(grip, Vector3.ZERO, Vector3(0.084,0.084,0.108), skin)
	_oval(wrists[0], Vector3(0,0.455,0), Vector3(0.064,0.102,0.075), skin)
	for i in 4:
		_oval(wrists[0], Vector3(0,0.534,i*0.033-0.05), Vector3(0.022,0.08,0.019), skin)
		_oval(grip, Vector3(0.05,-0.026,i*0.043-0.064), Vector3(0.037,0.06,0.025), skin)


## Flat panels retain sharp creases along the welded seams.
func _panel(parent: Node3D, points: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(2, points.size()):
		for p: Vector3 in [points[0], points[i-1], points[i]]:
			st.add_vertex(p)
	st.generate_normals()
	_part(parent, st.commit(), mat)


func _helmet() -> void:
	hood.position = Vector3(0,0.64,-0.055)
	var peak := Vector3(0,0.83,0.04)
	var beak := Vector3(0,-0.075,-0.69)
	var heel := Vector3(0,-0.21,-0.57)
	for s: int in [-1,1]:
		var brow := Vector3(s*0.242,-0.06,-0.54)
		var cheek := Vector3(s*0.234,-0.19,-0.46)
		var corner := Vector3(s*0.295,0.17,0.22)
		var back := Vector3(s*0.27,-0.10,0.25)
		_panel(hood, [peak,brow,beak], iron)
		_panel(hood, [peak,corner,brow], iron)
		_panel(hood, [brow,corner,back,cheek], hide_mat)
		_panel(hood, [beak,brow,cheek,heel], hide_mat)
		_panel(hood, [peak,corner,Vector3(0,0.17,0.32)], iron)
		_bar(hood, peak, brow, 0.013, iron)
		_bar(hood, corner, brow, 0.019, iron)
		_bar(hood, brow, beak, 0.017, rim)
		_bar(hood, cheek, heel, 0.012, iron)
		_bar(hood, back, cheek, 0.016, iron)
		for i in 7:
			_oval(hood, brow.lerp(corner,(i+0.5)/7.0), Vector3.ONE*0.024, rim)
		_chain(cheek, 9 if s == 1 else 6)
	_bar(hood, peak, beak, 0.012, iron)
	hood.add_child(glow)
	glow.position = Vector3(0,-0.245,-0.405)
	glow.light_color = Color("ff260d")
	glow.omni_range = 1.65
	glow.light_volumetric_fog_energy = 0.24


func _chain(anchor: Vector3, count: int) -> void:
	var chain := Node3D.new()
	hood.add_child(chain)
	chain.position = anchor
	chains.append(chain)
	var link := TorusMesh.new()
	link.inner_radius = 0.017
	link.outer_radius = 0.029
	link.rings = 12
	link.ring_segments = 6
	for i in count:
		var ring := _part(chain, link, iron, Vector3(0,-0.056*i,0))
		ring.rotation = Vector3(PI/2, i%2 * PI/2, 0)
		ring.scale.z = 1.65


func _blade() -> void:
	_bar(grip, Vector3(0,0,-0.27), Vector3(0,0,0.34), 0.037, hide_mat)
	_bar(grip, Vector3(0,0,-0.27), Vector3(0,0,-0.22), 0.061, iron)
	_bar(grip, Vector3(0,-0.07,0.23), Vector3(0,0.14,0.23), 0.036, iron)
	var tip := Vector3(0,-0.16,2.13)
	var heel := Vector3(0,-0.16,0.45)
	for s: int in [-1,1]:
		var x := s * 0.036
		var spine := Vector3(x,0.17,0.39)
		var end := Vector3(x,0.17,1.76)
		var edge := Vector3(x,-0.104,0.43)
		_panel(grip, [spine,end,tip,edge,Vector3(x,0,0.215)], iron)
		_panel(grip, [edge,tip,heel], rim)
		_bar(grip, spine, end, 0.009, iron)
		for i in 3:
			_oval(grip, Vector3(x,0.11,0.45+0.12*i), Vector3.ONE*0.019, rim)
	_panel(grip, [Vector3(-0.036,0.17,0.39),Vector3(0.036,0.17,0.39),
		Vector3(0.036,0.17,1.76),Vector3(-0.036,0.17,1.76)], iron)


func _span(limb: Node3D, a: Vector3, b: Vector3) -> void:
	limb.position = a
	limb.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b))) * Basis.from_scale(Vector3(1,a.distance_to(b)/0.405,1))


func pose(clock: float, phase: float, moving: float, lift: float, sweep: float, recoil: float, fall: float) -> void:
	var gait := sin(phase) * moving
	var pull := lift * (1.0 - sweep)
	var breath := sin(clock * 2.45 + 0.4 * sin(clock * 1.1))
	var twitch := smoothstep(0.86, 0.99, sin(clock*1.72 + sin(clock*0.83))) * sin(35.0*clock)
	var bob := 0.036 * absf(gait) + 0.012 * breath
	torso.position = Vector3(0,1.12 + bob,0)
	torso.rotation = Vector3(-0.12 + 0.17*pull - 0.25*sweep + 0.17*recoil,
		0.12*gait - 0.62*pull + 0.82*sweep, 0.045*gait + 0.12*recoil)
	hood.rotation = Vector3(-0.15 + 0.045*gait - 0.15*recoil + 0.24*pull,
		0.06*breath + 0.15*twitch, -0.1 + 0.06*gait - 0.09*twitch)
	for i in chains.size():
		chains[i].rotation = Vector3(0.31 + 0.22*sin(phase + i)*moving + 0.55*sweep,
			0, -hood.rotation.z + 0.21*sin(phase - 0.6*i)*moving + 0.38*pull - 0.42*sweep)
	glow.light_energy = (0.47 + 0.15*breath + 0.12*twitch + 2.3*pull) * (1.0-fall)
	apron.position.y = torso.position.y
	apron.rotation.y = 0.25*gait
	apron.scale.z = 1.0 + 0.23*absf(gait)
	grip.position = Vector3(0.55,0.86+bob,0.05).lerp(Vector3(0.87,1.51,0.23), pull)
	grip.position = grip.position.lerp(Vector3(0.1,0.81,-0.74), sweep)
	grip.rotation = Vector3(0.33 + bob/2 - 0.5*pull - 0.05*sweep, 0.51 + 0.63*pull + 2.93*sweep, 1.32*lift)
	grip.position.z -= 0.23*fall
	grip.rotation = grip.rotation.lerp(Vector3(0,PI/2,0),fall)
	for i in 2:
		var s := float(i*2-1)
		legs[i].rotation.x = s * gait * 0.27
		legs[i].position.y = 1.12 + maxf(0, s*cos(phase))*0.09*moving
		var shoulder := torso.transform * Vector3(s*0.32,0.47,0)
		var wrist := grip.position if i == 1 else torso.transform * Vector3(-0.48,-0.29,-0.09 - 0.2*gait)
		var elbow := (shoulder + wrist) * 0.5 + Vector3(s*0.075,-0.055,0.128)
		_span(arms[i], shoulder, elbow)
		_span(wrists[i], elbow, wrist)
	rotation.x = -1.53 * fall
	position.y = 0.28 * scale.y * fall
