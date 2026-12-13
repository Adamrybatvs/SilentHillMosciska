// Profiled steel sheet: sawtooth ribs every `pitch` metres along world X (metal_roof()).
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(0.04);
uniform float pitch = 0.2;
uniform vec2 ramp = vec2(0.65, 0.9);
uniform float bump = 0.024;
uniform float roughness = 0.45;
uniform float metallic = 0.55;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 fields = surface_fields(wpos, mat3(INV_VIEW_MATRIX) * NORMAL);
	float u = fract(wpos.x / pitch);
	float rising = (u > ramp.x && u < ramp.y) ? 1.0 : 0.0;
	float dhdx = rising / ((ramp.y - ramp.x) * pitch);
	vec3 n = normalize(wnormal);
	float resolved = 1.0 - smoothstep(0.12, 0.5, fwidth(wpos.x / pitch));
	vec3 grad = vec3(resolved * dhdx * bump, 0.0, 0.0);
	grad -= dot(grad, n) * n;
	vec3 nb = normalize(n - grad);
	NORMAL = normalize((VIEW_MATRIX * vec4(nb, 0.0)).xyz);
	float edge = ramp2(u, ramp.y, ramp.y + 0.02) * (1.0 - ramp2(u, 0.97, 1.0));
	ALBEDO = color * (1.0 - 0.25 * edge * resolved);
	ROUGHNESS = roughness;
	METALLIC = metallic;
	finish_surface(fields, ALBEDO, ROUGHNESS);
	NORMAL = bump_surface(VERTEX, NORMAL, fields.x * 0.0004);
}
