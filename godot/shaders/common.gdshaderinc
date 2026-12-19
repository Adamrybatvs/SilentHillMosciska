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

vec3 triplanar_rgb(sampler2D tex, vec3 p, vec3 wn, float scale) {
	vec3 a = abs(wn);
	vec3 w = a * a;
	w = w * w * w;
	w /= max(dot(w, vec3(1.0)), 1e-5);
	vec2 uv_x = vec2(wn.x >= 0.0 ? p.z : -p.z, -p.y) * scale;
	vec2 uv_y = vec2(p.x, p.z) * scale;
	vec2 uv_z = vec2(wn.z >= 0.0 ? p.x : -p.x, -p.y) * scale;
	return texture(tex, uv_x).rgb * w.x
		 + texture(tex, uv_y).rgb * w.y
		 + texture(tex, uv_z).rgb * w.z;
}

// Upright triplanar OpenGL normal map blended in wn's tangent plane (cannot invert or produce NaN).
vec4 triplanar_normal_ws(sampler2D tex, vec3 p, vec3 wn, float scale, float strength) {
	vec3 a = abs(wn);
	vec3 w = a * a;
	w = w * w * w;
	w /= max(dot(w, vec3(1.0)), 1e-5);
	vec2 uv_x = vec2(wn.x >= 0.0 ? p.z : -p.z, -p.y) * scale;
	vec2 uv_y = vec2(p.x, p.z) * scale;
	vec2 uv_z = vec2(wn.z >= 0.0 ? p.x : -p.x, -p.y) * scale;
	vec3 tx = texture(tex, uv_x).rgb * 2.0 - 1.0;
	vec3 ty = texture(tex, uv_y).rgb * 2.0 - 1.0;
	vec3 tz = texture(tex, uv_z).rgb * 2.0 - 1.0;
	float avg_z = tx.z * w.x + ty.z * w.y + tz.z * w.z;
	vec2 xy_x = tx.xy * strength;
	vec2 xy_y = ty.xy * strength;
	vec2 xy_z = tz.xy * strength;
	// Flipped U on negative faces keeps upright orientation; flip tangent X to keep world direction exact.
	float sx = wn.x >= 0.0 ? 1.0 : -1.0;
	float sz = wn.z >= 0.0 ? 1.0 : -1.0;
	vec3 dx = vec3(0.0, xy_x.y, xy_x.x * sx);
	vec3 dy = vec3(xy_y.x, 0.0, -xy_y.y);
	vec3 dz = vec3(xy_z.x * sz, xy_z.y, 0.0);
	vec3 delta = dx * w.x + dy * w.y + dz * w.z;
	// Project onto wn's tangent plane and cap slope so dot(result, wn) > 0 always.
	delta -= wn * dot(delta, wn);
	float dlen = length(delta);
	if (dlen > 1.25) {
		delta *= 1.25 / dlen;
	}
	return vec4(normalize(wn + delta), avg_z);
}

vec3 surface_fields(vec3 p, vec3 world_normal) {
	vec3 a = abs(world_normal);
	vec3 w = a * a;
	w = w * w * w;
	w /= max(dot(w, vec3(1.0)), 0.0001);
	// Dual-scale rotated sampling avoids visible repeating tiles across large facades & roads.
	vec3 grain = texture(surface_masks, p.zy * 0.68).rgb * w.x
			   + texture(surface_masks, p.xz * 0.68).rgb * w.y
			   + texture(surface_masks, p.xy * 0.68).rgb * w.z;
	vec2 g1 = p.xz + p.y * vec2(0.47, 0.31);
	vec2 g2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * g1 * 0.037;
	vec3 large = mix(texture(surface_masks, g1 * 0.072).rgb, texture(surface_masks, g2).rgb, 0.45);
	float vertical = 1.0 - w.y;
	float runoff = texture(surface_masks, vec2(p.x - p.z, p.y) * vec2(0.28, 0.11)).b;
	float stain = large.g * 0.58 + grain.g * 0.42;
	stain += vertical * (runoff - 0.5) * 0.24;
	// Rising damp near foundations (world Y ~ 0..0.7m).
	float base = vertical * (1.0 - smoothstep(0.03, 0.68, p.y + stain * 0.22));
	float detail = mix(grain.r, grain.b, fibres) - 0.50;
	float wet = dampness * (0.28 + 0.72 * w.y) * smoothstep(0.22, 0.66, 1.0 - stain);
	return vec3(detail, stain - 0.5 - base * 0.26, wet);
}

void finish_surface(vec3 fields, inout vec3 albedo, inout float rough) {
	// Balanced subtle weathering (avoids crushing sunlit plaster into muddy olive patches).
	float wear = fields.y * 0.38 + fields.x * 0.26;
	float deposits = 1.0 - smoothstep(-0.34, -0.09, fields.y + 0.22 * fields.x);
	albedo *= mix(vec3(1.0), vec3(0.76, 0.74, 0.68), deposits * relief * 0.62);
	albedo *= clamp(1.0 + wear * relief * 0.85, 0.62, 1.18);
	// Wet surfaces darken noticeably due to internal scattering in the water film.
	albedo *= (1.0 - 0.32 * fields.z);
	rough = clamp(rough - relief * (fields.x * 0.14 + fields.y * 0.09), 0.045, 1.0);
	rough = mix(rough, min(rough, 0.44), fields.z);
}

// Surface gradient in view space, including on meshes with no usable UV tangents.
vec3 bump_surface(vec3 pos, vec3 n, float height) {
	vec3 dx = dFdx(pos), dy = dFdy(pos);
	vec3 a = cross(dy, n), b = cross(n, dx);
	float det = dot(dx, a);
	vec3 slope = (a * dFdx(height) + b * dFdy(height)) * sign(det) / max(abs(det), 1e-9);
	return normalize(n - slope);
}
