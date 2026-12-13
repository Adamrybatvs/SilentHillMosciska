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

// Packed, seamless material detail. All projections are in metres, so neighbouring
// meshes share stains even where the exported UV islands stop.
uniform sampler2D surface_masks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dampness = 0.0;
uniform float relief = 1.0;
uniform float fibres = 0.0;

vec3 surface_fields(vec3 p, vec3 world_normal) {
	vec3 w = pow(abs(world_normal), vec3(6.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	vec3 grain = texture(surface_masks, p.zy * 0.66).rgb * w.x
			   + texture(surface_masks, p.xz * 0.66).rgb * w.y
			   + texture(surface_masks, p.xy * 0.66).rgb * w.z;
	vec2 ground = p.xz + p.y * vec2(0.47, 0.31);
	vec3 large = texture(surface_masks, ground * 0.065).rgb;
	float vertical = 1.0 - w.y;
	float runoff = texture(surface_masks, vec2(p.x - p.z, p.y) * vec2(0.24, 0.12)).b;
	float stain = large.g * 0.65 + grain.g * 0.35;
	stain += vertical * (runoff - 0.5) * 0.32;
	float base = vertical * (1.0 - smoothstep(0.04, 0.76, p.y + stain * 0.25));
	float detail = mix(grain.r, grain.b, fibres) - 0.47;
	float wet = dampness * (0.25 + 0.75 * w.y) * smoothstep(0.24, 0.64, 1.0 - stain);
	return vec3(detail, stain - 0.5 - base * 0.27, wet);
}

void finish_surface(vec3 fields, inout vec3 albedo, inout float rough) {
	float wear = fields.y * 0.72 + fields.x * 0.45;
	// Embedded dirt collects in the pores of already stained patches.
	float deposits = 1.0 - smoothstep(-0.33, -0.07, fields.y + 0.24 * fields.x);
	albedo *= mix(vec3(1.0), vec3(0.71, 0.69, 0.60), deposits * relief);
	albedo *= max(0.45, 1.0 + wear * relief) * (1.0 - 0.29 * fields.z);
	rough = clamp(rough - relief * (fields.x * 0.18 + fields.y * 0.12), 0.045, 1.0);
	rough = mix(rough, min(rough, 0.23), fields.z);
}

// Surface gradient in view space, including on meshes with no usable UV tangents.
vec3 bump_surface(vec3 pos, vec3 n, float height) {
	vec3 dx = dFdx(pos), dy = dFdy(pos);
	vec3 a = cross(dy, n), b = cross(n, dx);
	float det = dot(dx, a);
	vec3 slope = (a * dFdx(height) + b * dFdy(height)) * sign(det) / max(abs(det), 1e-9);
	return normalize(n - slope);
}
