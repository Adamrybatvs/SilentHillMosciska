// Bends the stork's neck (build_stork.py models it straight along -Z, LENGTH long) along a cubic curve from the origin through
// the pull of c1 and c2 to c3; characters/stork.gd sets them. Every now and then something it has swallowed goes down.
const float LENGTH = 1.70;                    // NECK in build_stork.py
instance uniform vec3 c1 = vec3(0.0, 0.6, 0.0);
instance uniform vec3 c2 = vec3(0.0, 1.0, -0.5);
instance uniform vec3 c3 = vec3(0.0, 0.2, -0.6);
instance uniform vec3 across = vec3(1.0, 0.0, 0.0);
instance uniform float slim = 1.0;            // thinner when it stretches

void bend(inout vec3 v, inout vec3 n, inout vec3 b) {
	float t = clamp(-v.z / LENGTH, 0.0, 1.0);
	float over = -v.z - t * LENGTH;
	float lump = exp(-pow((t - (1.25 - 2.2 * fract(TIME * 0.075))) / 0.040, 2.0));
	v.xy *= slim * (1.0 + 0.75 * lump);
	float u = 1.0 - t;
	vec3 p = 3.0 * u * u * t * c1 + 3.0 * u * t * t * c2 + t * t * t * c3;
	vec3 go = normalize(3.0 * u * u * c1 + 6.0 * u * t * (c2 - c1) + 3.0 * t * t * (c3 - c2));
	vec3 x = normalize(across - go * dot(across, go));
	mat3 frame = mat3(x, cross(x, go), -go);
	v = p + x * v.x + frame[1] * v.y + go * over;
	n = normalize(frame * n);
	b = frame * b;
}
