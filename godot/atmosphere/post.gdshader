// Full-screen film look for the fog town: slight warm-grey tint, moving film grain, dark vignette.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0, 0.985, 0.93);
uniform float grain = 0.07;
uniform float vignette = 0.6;

// integer hash: no visible pattern, unlike the sin() hash at large pixel coordinates
float hash(uvec3 v) {
	uint h = v.x * 1973u + v.y * 9277u + v.z * 26699u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h ^= h >> 16u;
	return float(h & 65535u) / 65535.0;
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb * tint;
	float n = hash(uvec3(uvec2(FRAGCOORD.xy), uint(TIME * 24.0)));
	c += (n - 0.5) * grain * (0.35 + 0.65 * (1.0 - dot(c, vec3(0.33))));   // grain shows most in the shadows
	vec2 d = SCREEN_UV - 0.5;
	d.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float v = 1.0 - smoothstep(0.42, 1.05, length(d));
	c *= mix(1.0, v, vignette);
	COLOR = vec4(c, 1.0);
}
