shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/common.gdshaderinc"

uniform float roughness = 0.8;
uniform bool leaves = true;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 masks = texture(surface_masks, vec2(wpos.x + wpos.z, wpos.y) * 0.7).rgb;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	if (leaves) {
		float canopy = texture(surface_masks, wpos.xz * 0.09).g - 0.5;
		ALBEDO *= 1.0 + canopy * vec3(0.72, 0.46, 0.28) + (masks.g - 0.5) * 0.35;
		ALBEDO *= 1.0 - 0.11 * dampness;
		SPECULAR = 0.29;
		BACKLIGHT = vec3(0.32, 0.35, 0.24);
		ROUGHNESS = max(0.52, roughness - 0.04 * dampness);
	} else {
		// Printed banner: retain its sampled lettering and colours.
		ALBEDO *= 1.0 + (masks.r - 0.47) * 0.09;
		ROUGHNESS += 0.08 * (masks.b - 0.5);
	}
}
