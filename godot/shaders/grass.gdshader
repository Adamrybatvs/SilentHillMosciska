// Grass blades and other fine stems: real triangles, coloured from root to tip by realism.py.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float dampness = 0.0;
uniform float wind = 1.0;

varying vec3 wpos;

float patch_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)),
		dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + 1.0, vec2(12.99, 78.23)))) * 43758.55);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(wpos.y, 0.0, 2.0);
	float g = patch_noise(wpos.xz * 0.35 + vec2(TIME * 0.55, TIME * 0.21) * wind);
	VERTEX.xz += vec2(0.8, 0.35) * (g - 0.35) * h * 0.30 * wind;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float broad = patch_noise(wpos.xz * 0.16);
	ALBEDO = COLOR.rgb * mix(vec3(1.02, 1.06, 0.62), vec3(0.76, 1.00, 0.70), broad) * (1.0 - 0.22 * dampness);
	BACKLIGHT = COLOR.rgb * vec3(0.75, 0.85, 0.28) * (1.0 - 0.4 * dampness);
	ROUGHNESS = mix(0.72, 0.42, dampness * 0.7);
	// Same as in leaf_cards: no frosting where the smoothed normal leans away from the eye.
	SPECULAR = 0.18 * smoothstep(0.05, 0.45, dot(NORMAL, VIEW));
}
