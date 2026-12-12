// Shared helpers. Blender scene coordinates are Z-up; Godot is Y-up: blender = (x, -z, y).
vec3 to_blender(vec3 p) { return vec3(p.x, -p.z, p.y); }

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), u.x),
				   mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
			   mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x),
				   mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}

// Roughly like Blender's Noise Texture "Fac": centred on 0.5, most values in 0.25..0.75.
float fbm(vec3 p, int octaves) {
	float s = 0.0, a = 0.5, w = 0.0;
	for (int i = 0; i < octaves; i++) {
		s += a * vnoise(p);
		w += a;
		p = p * 2.03 + vec3(17.1, 5.3, 9.7);
		a *= 0.5;
	}
	return s / w;
}

// Blender ramp with two stops: linear between p0 and p1.
float ramp2(float x, float p0, float p1) { return clamp((x - p0) / max(p1 - p0, 1e-5), 0.0, 1.0); }

// Brick pattern like Blender's Brick Texture (offset every second row).
// Returns vec3(is_mortar, per-brick random, distance to the nearest joint in metres).
vec3 brick(vec2 p, vec2 cell, float offset, float mortar) {
	float row = floor(p.y / cell.y);
	float x = p.x + (mod(row, 2.0) < 0.5 ? offset * cell.x : 0.0);
	float c = floor(x / cell.x);
	vec2 l = vec2(x - c * cell.x, p.y - row * cell.y);
	float d = min(min(l.x, cell.x - l.x), min(l.y, cell.y - l.y));
	return vec3(d < mortar ? 1.0 : 0.0, hash12(vec2(c, row) + 0.5), d);
}
