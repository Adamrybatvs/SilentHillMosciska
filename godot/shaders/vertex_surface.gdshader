// Foliage & vertex-coloured printed banners.
// Leaves use triplanar leaf-cluster relief & balanced translucency; banners stay razor crisp.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/common.gdshaderinc"

uniform float roughness = 0.8;
uniform bool leaves = true;
uniform bool has_leaf_tex = false;
uniform sampler2D leaf_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_rough : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 masks = texture(surface_masks, vec2(wpos.x + wpos.z, wpos.y) * 0.7).rgb;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	if (leaves) {
		vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		float canopy = texture(surface_masks, wpos.xz * 0.085).g - 0.5;
		ALBEDO *= 1.0 + canopy * vec3(0.55, 0.36, 0.22) + (masks.g - 0.5) * 0.24;
		if (has_leaf_tex) {
			vec3 la = triplanar_rgb(leaf_alb, wpos, wn, 1.35);
			float lr = triplanar_rgb(leaf_rough, wpos, wn, 1.35).r;
			vec4 ln = triplanar_normal_ws(leaf_nor, wpos, wn, 1.35, mix(0.65, 0.42, dampness));
			ALBEDO *= mix(vec3(1.0), la, 0.65);
			ROUGHNESS = mix(roughness, clamp(lr, 0.56, 0.92), 0.55);
			NORMAL = normalize((VIEW_MATRIX * vec4(ln.xyz, 0.0)).xyz);
		}
		// Subtle dew darkening in fog without turning leaves into glossy plastic.
		ALBEDO *= 1.0 - 0.14 * dampness;
		SPECULAR = 0.24;
		BACKLIGHT = vec3(0.18, 0.24, 0.11) * (1.0 - 0.55 * dampness);
		ROUGHNESS = max(0.56, ROUGHNESS - 0.04 * dampness);
	} else {
		// Printed banner: retain its sampled lettering and colours cleanly.
		ALBEDO *= 1.0 + (masks.r - 0.5) * 0.05;
		ROUGHNESS = clamp(roughness + 0.06 * (masks.b - 0.5) - 0.15 * dampness, 0.25, 0.95);
	}
}
