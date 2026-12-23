// Poly Haven texture set tiled over metre-based UVs, tinted, with dual-scale anti-tiling
// for albedo, normal, and roughness, cavity AO, and realistic wet puddles.
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_gray, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool paving = false;
uniform bool absorbent = false;
uniform bool aggregate = false;
uniform bool anti_tile = false;
uniform float uv_scale = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 tint_low = vec3(0.75);
uniform float normal_strength = 1.0;
uniform float rough_mul = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 rotate_uv(vec2 uv, float c, float s) {
	return vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
}

void fragment() {
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 fields = surface_fields(wpos, wn);
	vec2 uv = UV * uv_scale;
	vec3 b = to_blender(wpos);
	float n = fbm(b * 0.30, 4);
	vec3 t = mix(tint_low, tint, ramp2(n, 0.28, 0.72));

	vec3 alb = texture(albedo_tex, uv).rgb;
	float rgh = texture(rough_tex, uv).r;
	vec3 nrm = texture(normal_tex, uv).rgb;

	// Dual-scale rotated anti-tiling on albedo, roughness, AND normal (with inverse normal rotation).
	if (aggregate || absorbent || anti_tile) {
		float cs = 0.8;
		float sn = 0.6;
		float s2 = absorbent ? 1.43 : (aggregate ? 1.73 : 1.37);
		vec2 uv2 = rotate_uv(uv * s2, cs, sn) + vec2(0.37, 0.61);
		float blend = (absorbent ? 0.50 : (aggregate ? 0.44 : 0.30)) * smoothstep(0.22, 0.74, n);
		alb = mix(alb, texture(albedo_tex, uv2).rgb, blend);
		rgh = mix(rgh, texture(rough_tex, uv2).r, blend);
		vec3 n1 = nrm * 2.0 - 1.0;
		vec3 n2 = texture(normal_tex, uv2).rgb * 2.0 - 1.0;
		// Inverse rotate n2 tangent XY so lighting stays aligned with the surface.
		n2.xy = rotate_uv(n2.xy, cs, -sn);
		nrm = normalize(mix(n1, n2, blend)) * 0.5 + 0.5;
	}

	// The scanned asphalt is far more cracked than the road in the village: fill the cracks in.
	if (aggregate) {
		vec3 plain = textureLod(albedo_tex, uv, 7.0).rgb;
		alb = mix(alb, max(alb, plain * 0.86), 0.72);
	}

	ALBEDO = alb * t;
	ROUGHNESS = clamp(rgh * rough_mul, 0.04, 1.0);

	// Natural meadow patch variation on ground grass so lawns never look like one uniform carpet.
	if (absorbent) {
		float dry = smoothstep(0.46, 0.82, fbm(b * 0.09 + vec3(4.1, 1.7, 0.0), 3));
		float lush = smoothstep(0.42, 0.78, fbm(b * 0.14 - vec3(2.3, 6.5, 0.0), 3));
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.14, 0.94, 0.72), dry * 0.38);
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.76, 0.96, 0.72), lush * 0.28);
	}

	// Derive subtle crevice AO from normal steepness (darkens brick mortar, cracks, roof grooves).
	vec3 tn = nrm * 2.0 - 1.0;
	float crevice = clamp(1.0 - max(tn.z, 0.0), 0.0, 1.0);
	ALBEDO *= 1.0 - crevice * (absorbent ? 0.28 : 0.42);

	NORMAL_MAP = nrm;

	// Shallow, broken rain puddles sit in low spots on level paving.
	float level = smoothstep(0.92, 0.995, wn.y);
	float pool = float(paving) * level * smoothstep(0.15, 0.85, dampness) * (1.0 - smoothstep(-0.22, -0.07, fields.y + 0.16 * fields.x));
	fields.z = absorbent ? fields.z * 0.28 : max(fields.z, pool);

	// Wet puddles flatten micro-normal ripple and sheen softly without mirror artifacts in fog.
	NORMAL_MAP_DEPTH = normal_strength * (1.15 - fields.z * 0.34 - pool * 0.55);
	finish_surface(fields, ALBEDO, ROUGHNESS);
	ROUGHNESS = mix(ROUGHNESS, 0.20, pool);
	SPECULAR = mix(0.5, 0.58, pool);
}
