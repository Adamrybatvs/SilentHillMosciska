// A molehill that a dog digs open: `risen` 0..1 grows the heap out of the grass, `dug` 0..1 turns it into a hole with
// a torn rim. The mesh is a flat disc (molehills.gd), all heights come from height(). The street has solid ground at
// y = 0, so the inside of the hole is not modelled: the ray of sight goes on into a bowl under the disc.
// The dog stands on the side +Z and throws the soil that way, there the rim is low.
shader_type spatial;
render_mode diffuse_lambert_wrap;

instance uniform float dug = 0.0;
instance uniform float risen = 1.0;
instance uniform float seed = 0.0;

varying vec3 at;
varying vec3 eye;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float hole_radius(vec2 p) {
	float a = atan(p.y, p.x);
	return (0.140 + 0.030 * sin(a) + 0.012 * sin(3.0 * a + seed) + 0.007 * sin(7.0 * a - seed)) * smoothstep(0.05, 0.75, dug);
}

float height(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	vec2 bent = p + 0.030 * vec2(sin(p.y * 41.0 + seed), sin(p.x * 37.0 - seed));       // hides the squares of the noise
	float lumps = noise(mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * bent * 19.0 + seed) * 0.55 + noise(bent * 43.0 - seed) * 0.45 - 0.5;
	float edge = r * (1.0 + 0.09 * sin(2.0 * a + seed) + 0.06 * sin(3.0 * a + seed * 2.7) + 0.035 * sin(5.0 * a - seed * 1.3)
			+ 0.02 * sin(9.0 * a + seed * 3.1));                                         // no two are round the same way
	float heap = 0.165 * exp(-pow(edge / 0.165, 2.3)) + 0.055 * lumps * smoothstep(0.30, 0.10, edge);
	float side = p.y / max(r, 0.001);
	float rim = (0.070 - 0.040 * smoothstep(0.1, 0.9, side)) * exp(-pow((edge - 0.225) / 0.062, 2.0)) * (0.75 + 0.7 * noise(bent * 11.0 + seed))
			+ 0.026 * lumps * smoothstep(0.36, 0.20, edge)
			+ 0.020 * smoothstep(0.62, 0.20, length(p - vec2(0.0, 0.10)));                   // spread soil
	float inside = smoothstep(hole_radius(p) + 0.045, hole_radius(p) - 0.005, r);
	rim = mix(rim, 0.030, inside);
	return mix(heap, rim, smoothstep(0.0, 1.0, dug)) * risen - 0.012 - 0.03 * smoothstep(0.40, 0.55, edge);
}

void vertex() {
	VERTEX.y = height(VERTEX.xz);
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float e = 0.004;
	float h = height(p);
	vec3 n = normalize(vec3(h - height(p + vec2(e, 0.0)), e, h - height(p + vec2(0.0, e))));
	vec2 turned = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;                  // two grids, so that neither shows
	float crumbs = noise(p * 95.0 + seed) * 0.35 + noise(turned * 150.0) * 0.35 + noise(p * 290.0) * 0.30;
	if (h < 0.022 && length(p) > 0.24 && noise(turned * 85.0) * 0.6 + noise(p * 160.0) * 0.4 > 0.25 + 0.6 * smoothstep(-0.004, 0.022, h)) {
		discard;                                 // the edge crumbles away into the grass
	}
	float big = noise(p * 14.0 + seed);
	float fresh = smoothstep(0.0, 0.5, dug);
	vec3 soil = mix(vec3(0.078, 0.050, 0.032), vec3(0.050, 0.031, 0.020), fresh * 0.75) * (0.30 + 1.30 * crumbs) * (0.8 + 0.4 * big);
	float light = 1.0;
	float hole = hole_radius(p);
	if (dug > 0.05 && length(p) < hole) {
		vec3 v = normalize(at - eye);
		float deep = 0.34 * smoothstep(0.05, 1.0, dug);
		float k = deep / (hole * hole);
		float aa = k * dot(v.xz, v.xz);
		float b = 2.0 * k * dot(p, v.xz) - v.y;
		float c = k * dot(p, p) - deep;
		float t = aa < 0.0005 ? -c / max(b, 0.001) : (-b + sqrt(max(b * b - 4.0 * aa * c, 0.0))) / (2.0 * aa);
		vec3 q = vec3(p.x, 0.0, p.y) + v * t;
		n = normalize(vec3(-2.0 * k * q.x, 1.0, -2.0 * k * q.z));
		float grain = noise(q.xz * 60.0 + q.y * 45.0 + seed);
		n = normalize(n + 0.5 * vec3(grain - 0.5, 0.0, noise(q.zx * 70.0 + q.y * 30.0) - 0.5));
		float down = clamp(-q.y / 0.34, 0.0, 1.0);
		soil = vec3(0.050, 0.032, 0.021) * (0.5 + 0.9 * grain);
		light = mix(0.85, 0.10, pow(down, 0.7));
	}
	vec2 rough = vec2(noise(p * 130.0 + 3.1), noise(turned * 130.0 - 7.7)) * 0.6 + vec2(noise(turned * 310.0), noise(p * 310.0 + 5.0)) * 0.4 - 0.5;
	n = normalize(n + 1.5 * vec3(rough.x, 0.0, rough.y) * light);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = soil * light;
	AO = light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
