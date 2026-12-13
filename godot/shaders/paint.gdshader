shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);
uniform float roughness = 0.6;
uniform float metallic = 0.0;
uniform float specular = 0.5;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 fields = surface_fields(wpos, mat3(INV_VIEW_MATRIX) * NORMAL);
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	finish_surface(fields, ALBEDO, ROUGHNESS);
	NORMAL = bump_surface(VERTEX, NORMAL, fields.x * relief * 0.0007);
}
