shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/common.gdshaderinc"

uniform vec4 tint : source_color;
uniform float rough;
uniform bool portrait;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	// All pieces share the slab's coordinate system, including the portrait.
	// Distort two overlapping mineral seams at different scales.
	vec3 p = pos * 2.4;
	float cloud = fbm(p, 4) - 0.5;
	vec2 uv = vec2(pos.x + 0.63 * pos.z, pos.y - 0.44 * pos.z);
	vec3 grain = texture(surface_masks, uv * 0.63).rgb - 0.5;
	float warp = 1.15 * cloud + 0.22 * (fbm(4.7 * p, 3) - 0.5) + 0.048 * grain.g;
	float plane = dot(pos, vec3(0.94, 1.48, -0.62)) + warp;
	float seam = abs(fract(plane) - 0.5);
	float thread = abs(fract(plane * 1.86 + cloud + 0.3 * pos.z) - 0.5);
	float vein = 0.25 * exp(-seam * 15.0) + 0.32 * exp(-seam * 98.0)
		+ 0.18 * exp(-thread * 82.0);
	vec3 base = tint.rgb * (1.0 + 0.36 * cloud + 0.08 * grain.r);
	vec3 mineral = tint.r < 0.15 ? vec3(0.28, 0.30, 0.32) : vec3(0.14, 0.17, 0.20);
	ALBEDO = mix(base, mineral, vein * (portrait ? 0.30 : 1.0));
	ROUGHNESS = rough + 0.055 * grain.r + 0.04 * vein;
	SPECULAR = 0.35;
	if (portrait) {
		// Retain the carved shadows at the eyes and mouth without blowing out the forehead.
		float tone = clamp(COLOR.r / 0.61, 0.14, 1.15);
		ALBEDO *= pow(tone, 1.55);
	}
}
