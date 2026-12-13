// Two-colour noise (noisy() in build_house.py).
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform vec3 c1 = vec3(0.2);
uniform vec3 c2 = vec3(0.3);
uniform float scale = 3.0;
uniform vec2 transition = vec2(0.25, 0.75);
uniform float roughness = 0.8;
uniform float metallic = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 fields = surface_fields(wpos, mat3(INV_VIEW_MATRIX) * NORMAL);
	float n = fbm(to_blender(wpos) * scale, 5);
	ALBEDO = mix(c1, c2, clamp((n - transition.x) / max(0.001, transition.y - transition.x), 0.0, 1.0));
	ROUGHNESS = roughness;
	METALLIC = metallic;
	finish_surface(fields, ALBEDO, ROUGHNESS);
	NORMAL = bump_surface(VERTEX, NORMAL, fields.x * 0.0024 * relief);
}
