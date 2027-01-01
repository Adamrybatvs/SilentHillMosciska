// Broken stratocumulus with a high cirrus veil: atmospheric gradient, Mie sun glow,
// silver-lined cloud rims, and deeper volumetric-feeling cloud underbellies.
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.20, 0.42, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.76, 0.83, 0.92);
uniform vec3 ground_color : source_color = vec3(0.30, 0.33, 0.31);
uniform float coverage : hint_range(0.0, 1.0) = 0.68;
uniform float cloud_scale = 1.24;
uniform vec2 wind = vec2(0.006, 0.0025);
uniform float sun_size = 0.9997;
uniform float exposure = 1.0;
uniform float ritual_red : hint_range(0.0, 1.0) = 0.0;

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
	float n = fbm(uv + 0.48 * q);
	float big = fbm(uv * 0.22 + vec2(9.1, 2.3));
	n += (big - 0.5) * 0.36;
	return n;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 sky = mix(horizon_color, zenith_color, pow(clamp(h, 0.0, 1.0), 0.48));
	vec3 col;
	if (h < 0.0) {
		col = mix(horizon_color * 0.78, ground_color, clamp(-h * 4.5, 0.0, 1.0));
	} else {
		vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.4, 0.6, 0.6));
		float sd = max(dot(d, sun_dir), 0.0);
		// Warm atmospheric Mie scatter around the sun + soft horizon aerial warmth.
		float horizon_band = pow(1.0 - clamp(h, 0.0, 1.0), 3.2);
		col = sky + vec3(1.0, 0.90, 0.74) * horizon_band * pow(sd, 3.0) * 0.22;
		col += vec3(1.0, 0.91, 0.76) * pow(sd, 10.0) * 0.28;
		col += vec3(1.0, 0.96, 0.88) * pow(sd, 96.0) * 0.65;
		col += vec3(1.0, 0.96, 0.88) * smoothstep(sun_size, sun_size + 0.0002, dot(d, sun_dir)) * 32.0;

		vec2 plane = d.xz / (h + 0.085);
		vec2 drift = wind * TIME;
		vec2 uv = plane * cloud_scale + drift * 2.0;
		float fade = smoothstep(0.0, 0.17, h);

		// High wispy cirrus veil
		float veil = fbm(plane * vec2(0.75, 1.65) + drift * 0.55 + vec2(8.7, 3.2));
		col = mix(col, vec3(0.90, 0.93, 1.0), 0.40 * fade * smoothstep(0.38, 0.73, veil));

		// Layered stratocumulus with two-step sun lighting & crisp silver lining
		float base = 1.0 - coverage;
		float n = density(uv);
		float cover = smoothstep(base, base + 0.16, n);
		vec2 to_sun = normalize(sun_dir.xz + vec2(1e-4)) * 0.14;
		float ahead = density(uv + to_sun);
		float ahead2 = density(uv + to_sun * 2.6);
		float thickness = smoothstep(base + 0.08, base + 0.42, n);
		float slope = (n - ahead) * 1.65 + (n - ahead2) * 0.65;
		float lit = clamp(0.84 - 0.78 * thickness + slope, 0.0, 1.0);
		vec3 shadow_col = mix(vec3(0.28, 0.35, 0.49), vec3(0.42, 0.49, 0.60), horizon_band);
		vec3 bright_col = vec3(1.42, 1.38, 1.30);
		vec3 cloud = mix(shadow_col, bright_col, lit);
		// Silver lining when looking near the sun through thin cloud rims.
		float rim = (1.0 - thickness * 0.88) * smoothstep(0.0, 0.25, cover);
		cloud += vec3(1.0, 0.90, 0.74) * pow(sd, 10.0) * rim * 1.15;
		col = mix(col, mix(horizon_color, cloud, fade), cover * smoothstep(0.0, 0.08, h));
	}
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float sky_h = clamp(h, 0.0, 1.0);
	float horizon_glow = pow(1.0 - sky_h, 2.4);
	vec2 r_plane = d.xz / (max(sky_h, 0.02) + 0.14);
	float r_cloud = fbm(r_plane * (cloud_scale * 0.85) + wind * TIME * 1.4 + vec2(3.7, 9.1));
	float cloud_mask = smoothstep(0.32, 0.78, r_cloud);
	vec3 red_zenith = vec3(0.28, 0.012, 0.02);
	vec3 red_horizon = vec3(0.82, 0.045, 0.04);
	vec3 crimson = mix(red_zenith, red_horizon, horizon_glow);
	crimson += vec3(1.10, 0.07, 0.05) * cloud_mask * (0.28 + 0.42 * horizon_glow) * smoothstep(-0.08, 0.16, h);
	crimson *= (0.72 + 0.34 * clamp(luma, 0.0, 1.2));
	COLOR = mix(col * exposure, crimson, ritual_red);
}

