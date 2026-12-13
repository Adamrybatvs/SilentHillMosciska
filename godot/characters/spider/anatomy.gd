## Local coordinates in metres, facing -Z. The face is sculpted with the jaw
## fully open. UV2.x carries the lower jaw weight for closing it in the shader.
extends RefCounted

static var skull: ArrayMesh
static var locks: ArrayMesh
static var jaw_shader: Shader

static func skin_material() -> ShaderMaterial:
	if not jaw_shader:
		jaw_shader = Shader.new()
		jaw_shader.code = """
shader_type spatial;
instance uniform float gape = 0.0;
void vertex() {
	VERTEX.y += UV2.x * 0.085 * (1.0 - gape);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.62, 0.33, UV2.y);
	SPECULAR = 0.32 * smoothstep(0.002, 0.055, COLOR.r);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = jaw_shader
	return mat


static func _bell(x: float, y: float) -> float:
	return exp(-x*x - y*y)


static func face() -> ArrayMesh:
	if skull:
		return skull
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.frequency = 140.0
	const ROWS := 144
	const COLS := 160
	for j in ROWS + 1:
		var y := lerpf(-0.177, 0.144, float(j) / ROWS)
		var lower := 1.0 - smoothstep(-0.04, 0.04, y)
		var radius := sqrt(maxf(0.0001, 1.0 - pow((y + 0.0165) / 0.1605, 2)))
		for i in COLS:
			var a := TAU * i / COLS
			var x := sin(a) * radius * (0.105 - lower * 0.024)
			var z := -0.016 - cos(a) * radius * 0.114
			var p := absf(x)
			var front := smoothstep(0.2, 0.85, cos(a))
			var socket := _bell((p - 0.038)/0.026, (y - 0.033)/0.021)
			var brow := _bell((p - 0.036)/0.035, (y - 0.056 - p*0.1)/0.012)
			var cheek := _bell((p - 0.061)/0.023, (y + 0.001)/0.019)
			var nose := _bell(x/0.013, (y - 0.008)/0.035) + 0.67*_bell(x/0.018, (y + 0.007)/0.01)
			var nostril := _bell((p - 0.009)/0.005, (y + 0.013)/0.003)
			var r := Vector2(x/0.045, (y + 0.084 + x*0.09)/0.055).length()
			var lip := exp(-pow((r-1.0)/0.12, 2))
			var throat := 1.0 - smoothstep(0.74, 0.98, r)
			var grain := noise.get_noise_3d(x,y,z)
			z += front * (0.017*socket - 0.012*brow - 0.016*cheek - 0.019*nose + 0.006*nostril)
			z = lerpf(z, -0.126 + x*x*3.0 - 0.006*lip + 0.038*throat, front*(1.0-smoothstep(1.0,1.52,r)))
			z += grain * 0.001
			var c := Color(0.31,0.245,0.19) * (0.91 + grain*0.35)
			var streak := _bell((p-0.037-0.002*sin(y*190.0))/0.004,(y-0.004)/0.033)
			c = c.lerp(Color(0.035,0.012,0.017), front*minf(1.0,1.6*socket + streak*0.65 + nostril))
			c = c.lerp(Color(0.085,0.013,0.015), front*(1.0-smoothstep(1.0,1.24+grain*0.13,r)))
			c = c.lerp(Color(0.001,0.0002,0.0003), front*minf(1.0,throat*1.6))
			st.set_color(c)
			st.set_uv2(Vector2(clampf((-y-0.029-x*0.09)/0.11,0,1),lip*front))
			st.add_vertex(Vector3(x,y,z))
			if j:
				var k := j*COLS + i
				var next := j*COLS + (i+1)%COLS
				for idx in [k-COLS,next-COLS,k,k,next-COLS,next]:
					st.add_index(idx)
	st.generate_normals()
	skull = st.commit()
	return skull


## Tapered, uneven clumps with fine loose strands along the temples.
static func hair() -> ArrayMesh:
	if locks:
		return locks
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 156:
		var a := rng.randf_range(0.86, TAU-0.86)
		var direction := Vector3(sin(a),0,-cos(a))
		var tangent := Vector3(cos(a),0,sin(a))
		var width := rng.randf_range(0.0006,0.008)
		var length := rng.randf_range(0.14,0.31)
		var bend := rng.randf_range(-0.045,0.045)
		for j in 17:
			var u := j/16.0
			var arc := minf(1.0,u*2.0)*PI/2
			var centre := Vector3(0,0.022+0.125*cos(arc)-length*maxf(0.0,2*u-1),-0.016)
			centre += direction*(0.112*sin(arc)+0.006*sin(i+u*9)) + tangent*(bend*u*u)
			for side in [-1,1]:
				st.add_vertex(centre + tangent*width*float(side)*(1-u*u))
			if j:
				var k := i*34+j*2
				for idx in [k-2,k-1,k,k,k-1,k+1]:
					st.add_index(idx)
	st.generate_normals()
	locks = st.commit()
	return locks

## One shared shell per segment, with a swollen joint and swept-back spines.
static var segments := {}

static func limb(length: float, radius: float, tip: bool) -> ArrayMesh:
	if segments.has(length):
		return segments[length]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [0.78,1.22,0.84,0.73,0.61,0.42,0.02] if tip else [0.85,1.21,1.0,0.77,0.68,0.92,0.76]
	var distances := [0.0,0.07,0.18,0.46,0.77,0.94,1.0]
	for j in profile.size():
		var u: float = distances[j]
		for i in 12:
			var a := TAU*i/12.0
			var offset := Vector3(0,cos(a),sin(a))*radius*float(profile[j])
			offset.y += sin(u*PI)*radius
			st.add_vertex(Vector3(length*u,0,0)+offset)
			if j:
				var k := j*12+i
				var next := j*12+(i+1)%12
				for idx in [k-12,k,next-12,k,next,next-12]:
					st.add_index(idx)
	for i in 30:
		var u := 0.1+i*0.028
		var axis := Vector3(0,cos(i*2.4),sin(i*2.4))
		var base := Vector3(length*u,sin(u*PI)*radius,0)+axis*radius*(0.68-0.4*u)
		var spike := base + (axis+Vector3.RIGHT)*(0.026+0.013*sin(i*7.0))
		for j in 3:
			for n in [j,j+1]:
				st.add_vertex(base+Vector3.RIGHT.rotated(axis,TAU*float(n)/3.0)*0.004)
			st.add_vertex(spike)
			var k := profile.size()*12+i*9+j*3
			for idx in [k,k+1,k+2]:
				st.add_index(idx)
	st.generate_normals()
	segments[length] = st.commit()
	return segments[length]
