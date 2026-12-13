// Poly Haven texture set tiled over metre-based UVs, tinted, with large-scale dirt variation
// (the same structure as pbr() in build_house.py).
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_gray, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool paving = false;
uniform bool absorbent = false;
uniform bool aggregate = false;
uniform float uv_scale = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 tint_low = vec3(0.75);
uniform float normal_strength = 1.0;
uniform float rough_mul = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 fields = surface_fields(wpos, mat3(INV_VIEW_MATRIX) * NORMAL);
	vec2 uv = UV * uv_scale;
	float n = fbm(to_blender(wpos) * 0.35, 4);
	vec3 t = mix(tint_low, tint, ramp2(n, 0.3, 0.7));
	ALBEDO = texture(albedo_tex, uv).rgb * t;
	ROUGHNESS = clamp(texture(rough_tex, uv).r * rough_mul, 0.0, 1.0);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	// Break up repeating gravel without rotating paving joints or brick courses.
	if (aggregate) {
		vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 1.73;
		vec3 fine = texture(albedo_tex, uv2).rgb * t;
		ALBEDO = mix(ALBEDO, fine, 0.34 * smoothstep(0.25, 0.68, n));
	}
	// Shallow, broken patches of water sit in low spots on level paving.
	float level = smoothstep(0.93, 0.995, (mat3(INV_VIEW_MATRIX) * NORMAL).y);
	float pool = float(paving) * level * dampness * (1.0 - smoothstep(-0.23, -0.10, fields.y + 0.17 * fields.x));
	fields.z = absorbent ? fields.z * 0.26 : max(fields.z, pool);
	NORMAL_MAP_DEPTH = normal_strength * (1.1 - fields.z * 0.38 - pool * 0.45);
	finish_surface(fields, ALBEDO, ROUGHNESS);
	ROUGHNESS = mix(ROUGHNESS, 0.14, pool);
	NORMAL = bump_surface(VERTEX, NORMAL, fields.x * 0.0012);
}
