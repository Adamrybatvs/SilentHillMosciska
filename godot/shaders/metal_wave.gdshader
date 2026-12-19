// Profiled steel sheet: sawtooth ribs every `pitch` metres along world X (metal_roof()).
// Upgraded with weathered zinc/paint roughness modulation, seam AO, and rain clearcoat.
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
	vec3 wn = normalize(wnormal);
	vec3 fields = surface_fields(wpos, wn);
	float u = fract(wpos.x / pitch);
	float rising = (u > ramp.x && u < ramp.y) ? 1.0 : 0.0;
	float dhdx = rising / ((ramp.y - ramp.x) * pitch);
	float resolved = 1.0 - smoothstep(0.12, 0.5, fwidth(wpos.x / pitch));
	vec3 grad = vec3(resolved * dhdx * bump, 0.0, 0.0);
	grad -= dot(grad, wn) * wn;
	vec3 nb = normalize(wn - grad);
	NORMAL = normalize((VIEW_MATRIX * vec4(nb, 0.0)).xyz);
	float edge = ramp2(u, ramp.y, ramp.y + 0.02) * (1.0 - ramp2(u, 0.96, 1.0));
	float grime = clamp(-fields.y, 0.0, 0.45);
	ALBEDO = color * (1.0 - 0.30 * edge * resolved) * (1.0 - 0.22 * grime);
	ROUGHNESS = clamp(roughness + grime * 0.24, 0.14, 0.92);
	METALLIC = clamp(metallic * (1.0 - grime * 0.35), 0.0, 1.0);
	SPECULAR = 0.58;
	finish_surface(fields, ALBEDO, ROUGHNESS);
	CLEARCOAT = fields.z * 0.22;
	CLEARCOAT_ROUGHNESS = 0.28;
	NORMAL = bump_surface(VERTEX, NORMAL, fields.x * 0.00045);
}
