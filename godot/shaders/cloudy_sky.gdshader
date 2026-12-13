// Broken stratocumulus with a high veil: blue gradient, sun disc from the scene's
// DirectionalLight3D, two cloud layers moving at different speeds.
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.22, 0.43, 0.69);
uniform vec3 horizon_color : source_color = vec3(0.74, 0.81, 0.9);
uniform vec3 ground_color : source_color = vec3(0.36, 0.38, 0.36);
uniform float coverage : hint_range(0.0, 1.0) = 0.68;
uniform float cloud_scale = 1.24;
uniform vec2 wind = vec2(0.006, 0.0025);
uniform float sun_size = 0.9997;
uniform float exposure = 1.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 6; i++) {
		s += a * vnoise(p);
		p = r * p * 2.02 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return s;
}

float density(vec2 uv) {
	vec2 q = vec2(fbm(uv * 0.6 + vec2(1.3, 7.1)), fbm(uv * 0.6 + vec2(5.2, 1.9)));
	float n = fbm(uv + 0.45 * q);
	float big = fbm(uv * 0.23 + vec2(9.1, 2.3));                 // large-scale gaps between cloud fields
	n += (big - 0.5) * 0.35;
	return n;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 sky = mix(horizon_color, zenith_color, pow(clamp(h, 0.0, 1.0), 0.46));
	vec3 col;
	if (h < 0.0) {
		col = mix(horizon_color * 0.8, ground_color, clamp(-h * 4.0, 0.0, 1.0));
	} else {
		vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.4, 0.6, 0.6));
		float sd = dot(d, sun_dir);
		col = sky + vec3(1.0, 0.9, 0.75) * pow(max(sd, 0.0), 8.0) * 0.25;           // glow around the sun
		col += vec3(1.0, 0.95, 0.85) * smoothstep(sun_size, sun_size + 0.0002, sd) * 30.0;
		vec2 plane = d.xz / (h + 0.07);
		vec2 drift = wind * TIME;
		vec2 uv = plane * cloud_scale + drift * 2.0;
		float fade = smoothstep(0.0, 0.15, h);
		float veil = fbm(plane * vec2(0.83, 1.45) + drift * 0.65 + vec2(8.7, 3.2));
		col = mix(col, vec3(0.86, 0.91, 1.0), 0.43 * fade * smoothstep(0.36, 0.71, veil));

		// Keep the density variation inside opaque clouds for shaded bases.
		float base = 1.0 - coverage;
		float n = density(uv);
		float cover = smoothstep(base, base + 0.17, n);
		vec2 to_sun = normalize(sun_dir.xz + vec2(1e-4)) * 0.16;
		float ahead = density(uv + to_sun);
		float thickness = smoothstep(base + 0.10, base + 0.41, n);
		float lit = clamp(0.85 - 0.74 * thickness + 1.55 * (n - ahead), 0.0, 1.0);
		vec3 cloud = mix(vec3(0.29, 0.35, 0.46), vec3(1.39, 1.37, 1.32), lit);
		cloud += vec3(1.0, 0.89, 0.72) * pow(max(sd, 0.0), 9.0) * (1.0 - thickness);
		col = mix(col, mix(horizon_color, cloud, fade), cover * smoothstep(0.0, 0.08, h));
	}
	COLOR = col * exposure;
}
