// Brick / plank / cell pattern. mode 0: world (x+y, z) for walls, 1: world (x, y) for floors,
// 2: mesh UVs in metres (PV modules).
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform int mode = 0;
uniform vec3 c1 = vec3(0.3, 0.1, 0.06);
uniform vec3 c2 = vec3(0.35, 0.12, 0.07);
uniform vec3 mortar_color = vec3(0.25);
uniform vec2 cell = vec2(0.26, 0.077);
uniform float offset = 0.5;
uniform float mortar = 0.011;
uniform float dirt = 0.0;
uniform float roughness = 0.9;
uniform float specular = 0.5;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 fields = surface_fields(wpos, mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 b = to_blender(wpos);
	vec2 p = mode == 0 ? vec2(b.x + b.y, b.z) : (mode == 1 ? b.xy : UV);
	vec3 k = brick(p, cell, offset, mortar);
	float aa = max(fwidth(p.x) + fwidth(p.y), 1e-6);
	float joint = clamp((mortar - k.z) / aa + 0.5, 0.0, 1.0);          // antialiased joint
	vec3 c = mix(mix(c1, c2, k.y), mortar_color, joint);
	float n = fbm(b * 1.2, 4);
	c *= mix(vec3(1.0 - dirt), vec3(1.0), ramp2(n, 0.35, 0.7));
	ALBEDO = c * (1.0 - 0.15 * joint);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	finish_surface(fields, ALBEDO, ROUGHNESS);
	NORMAL = bump_surface(VERTEX, NORMAL, fields.x * 0.001 - joint * min(mortar, 0.003));
}
