// Two-colour procedural shader upgraded with optional upright world-space triplanar PBR maps
// (no UV requirement: upgrades all 95 noisy village materials cleanly without changing street.glb).
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform vec3 c1 = vec3(0.2);
uniform vec3 c2 = vec3(0.3);
uniform float scale = 3.0;
uniform vec2 transition = vec2(0.25, 0.75);
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform float specular_val = 0.5;
uniform float clearcoat_val = 0.0;
uniform float clearcoat_rough = 0.15;

uniform bool has_tex = false;
uniform sampler2D detail_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.8;
uniform float normal_strength = 1.0;
uniform float detail_strength = 0.8;
uniform float rough_mix = 0.75;
uniform float ao_strength = 0.35;
uniform bool detail_is_srgb = false;
uniform float detail_gain = 1.95;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 fields = surface_fields(wpos, wn);
	float n = fbm(to_blender(wpos) * scale, 5);
	vec3 base_col = mix(c1, c2, clamp((n - transition.x) / max(0.001, transition.y - transition.x), 0.0, 1.0));
	float rgh = roughness;

	if (has_tex) {
		vec3 d_alb = triplanar_rgb(detail_alb, wpos, wn, tex_scale);
		if (detail_is_srgb) {
			// Normalize reused sRGB Poly Haven diffuse maps around 1.0 so materials.json hues stay faithful.
			float lum = dot(d_alb, vec3(0.299, 0.587, 0.114));
			d_alb = mix(vec3(1.0), vec3(clamp(lum * detail_gain, 0.46, 1.24)), detail_strength);
		} else {
			d_alb = mix(vec3(1.0), d_alb, detail_strength);
		}
		float d_rgh = triplanar_rgb(detail_rough, wpos, wn, tex_scale).r;
		vec4 tn = triplanar_normal_ws(detail_nor, wpos, wn, tex_scale, normal_strength * (1.0 - fields.z * 0.25));
		float crevice = clamp(1.0 - tn.w, 0.0, 1.0);
		base_col *= d_alb * (1.0 - crevice * ao_strength);
		rgh = mix(roughness, clamp(d_rgh, 0.06, 1.0), rough_mix);
		NORMAL = normalize((VIEW_MATRIX * vec4(tn.xyz, 0.0)).xyz);
	} else {
		NORMAL = bump_surface(VERTEX, NORMAL, fields.x * 0.0018 * relief);
	}

	ALBEDO = base_col;
	ROUGHNESS = rgh;
	METALLIC = metallic;
	SPECULAR = specular_val;
	finish_surface(fields, ALBEDO, ROUGHNESS);
	// Only keep clearcoat on genuinely coated materials (metal tile, enamel, foil), never on bark/stone/plaster/foliage cores.
	if (clearcoat_val > 0.001) {
		CLEARCOAT = clearcoat_val;
		CLEARCOAT_ROUGHNESS = mix(clearcoat_rough, max(clearcoat_rough, 0.28), fields.z * 0.6);
	}
}
