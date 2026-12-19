// Full-screen film look for the fog town and night: subtle split-tone grade,
// photographic luminance-weighted film grain (no harsh flat static), and smooth vignette.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float grain = 0.0;
uniform float vignette = 0.0;
uniform vec3 hangover = vec3(0.0); // severity, seconds of unpaused play, eyelid opening

// integer hash: no visible pattern, unlike the sin() hash at large pixel coordinates
float hash(uvec3 v) {
	uint h = v.x * 1973u + v.y * 9277u + v.z * 26699u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h ^= h >> 16u;
	return float(h & 65535u) / 65535.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = uv - 0.5;
	float k = hangover.x;
	float t = hangover.y;
	float pulse = pow(max(0.0, sin(t * 7.4)), 4.0);
	float edge = smoothstep(0.19, 0.65, length(p));
	float blur = 0.0;
	if (k > 0.0) {
		float dazed = 1.0 - smoothstep(2.0, 12.0, t);
		float wave = 0.5 + 0.5 * sin(t * 1.38);
		uv += vec2(-p.y, p.x) * (0.008 + 0.028 * dazed) * k * sin(t * 1.5);
		uv = 0.5 + (uv - 0.5) * (1.0 - k * (0.016 + 0.007 * pulse + 0.04 * dazed));
		blur = k * (dazed * (1.3 + wave * 1.4) + edge * 1.8 + 0.45 * wave);
	}
	vec3 c = textureLod(screen, uv, blur).rgb * tint;
	if (k > 0.0) {
		vec2 shift = vec2(0.012, 0.003) * k * (edge + blur * 0.45);
		c = mix(c, textureLod(screen, uv + shift, blur).rgb * tint, 0.28 * k);
		c *= 1.0 - k * (edge * 0.55 + pulse * 0.085);
		c *= mix(vec3(1.0), vec3(1.09, 1.0, 0.84), k);
	}
	// Subtle cool-shadow / neutral-warm-highlight film split-tone during fog & night.
	if (grain > 0.001) {
		float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float grade_k = clamp(grain * 10.0, 0.0, 0.35);
		vec3 graded = c * mix(vec3(0.95, 0.98, 1.05), vec3(1.03, 1.01, 0.97), smoothstep(0.08, 0.65, lum));
		c = mix(c, graded, grade_k);
		// Midtone-biased triangular film grain keeps deep shadows & details clean instead of snowy grey.
		float n1 = hash(uvec3(uvec2(FRAGCOORD.xy), uint(TIME * 24.0)));
		float n2 = hash(uvec3(uvec2(FRAGCOORD.xy) + uvec2(17u, 53u), uint(TIME * 24.0) + 7u));
		float tri = (n1 + n2) - 1.0;
		float mask = 0.28 + 0.72 * smoothstep(0.0, 0.14, lum) * (1.0 - smoothstep(0.65, 1.0, lum));
		c = max(vec3(0.0), c + tri * grain * mask);
	}
	vec2 d = SCREEN_UV - 0.5;
	d.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float v = 1.0 - smoothstep(0.48, 1.12, length(d));
	c *= mix(1.0, v, vignette);
	if (k > 0.0 && hangover.z < 1.0) {
		float gap = hangover.z * (0.98 - 1.34 * p.x * p.x);
		float lid = abs(p.y + 0.04 * sin(t) * (1.0 - hangover.z));
		c *= smoothstep(0.0, 0.085, gap - lid);
	}
	COLOR = vec4(c, 1.0);
}
