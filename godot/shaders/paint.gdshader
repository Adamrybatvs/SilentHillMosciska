// Clean painted/glossy/metallic/glass shader: separates spotless surfaces (cars, glass, PVC, flowers)
// from weathered outdoor metal/wood trim so dirt never smears across shiny car paint or windows.
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);
uniform float roughness = 0.6;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform float wear_amount = 0.35;
uniform float clearcoat_val = 0.0;
uniform float clearcoat_rough = 0.08;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 fields = surface_fields(wpos, wn);
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	if (wear_amount > 0.001) {
		vec3 scaled = vec3(fields.x * wear_amount, fields.y * wear_amount, fields.z);
		finish_surface(scaled, ALBEDO, ROUGHNESS);
		if (relief > 0.02) {
			NORMAL = bump_surface(VERTEX, NORMAL, fields.x * relief * wear_amount * 0.0005);
		}
	} else {
		// Still dampen slightly when misty without turning matte flowers into glossy plastic.
		ALBEDO *= (1.0 - 0.14 * fields.z);
		if (clearcoat_val > 0.5) {
			ROUGHNESS = mix(ROUGHNESS, min(ROUGHNESS, 0.12), fields.z);
		}
	}
	if (clearcoat_val > 0.001) {
		CLEARCOAT = clearcoat_val;
		CLEARCOAT_ROUGHNESS = mix(clearcoat_rough, max(clearcoat_rough, 0.20), fields.z * 0.5);
	}
}
