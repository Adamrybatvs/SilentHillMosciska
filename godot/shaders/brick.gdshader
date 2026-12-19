// Brick / plank / solar cell pattern. mode 0: world (x+y, z) for walls, 1: world (x, y) for floors,
// 2: mesh UVs in metres (PV modules). Upgraded with bevelled joint normals & crisp solar cell glass.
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
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 fields = surface_fields(wpos, wn);
	vec3 b = to_blender(wpos);
	vec2 p = mode == 0 ? vec2(b.x + b.y, b.z) : (mode == 1 ? b.xy : UV);
	vec3 k = brick(p, cell, offset, mortar);
	float aa = max(fwidth(p.x) + fwidth(p.y), 1e-6);
	float joint = clamp((mortar - k.z) / aa + 0.5, 0.0, 1.0);
	float bevel = smoothstep(mortar, mortar + 0.008, k.z);

	vec3 c = mix(mix(c1, c2, k.y), mortar_color, joint);
	if (mode == 2) {
		// Photovoltaic wafer: deep blue silicon cells with crisp subtle silver busbar lines.
		float sub = smoothstep(0.0012, 0.0004, abs(fract(p.x * 16.0) - 0.5));
		c = mix(c, vec3(0.55, 0.60, 0.66), sub * (1.0 - joint) * 0.45);
		ALBEDO = c * (1.0 - 0.10 * fields.z);
		ROUGHNESS = mix(0.08, 0.28, joint);
		METALLIC = mix(0.35, 0.85, max(joint, sub * 0.6));
		SPECULAR = 0.72;
		CLEARCOAT = 0.92;
		CLEARCOAT_ROUGHNESS = mix(0.05, 0.14, fields.z);
	} else {
		float n = fbm(b * 1.2, 4);
		c *= mix(vec3(1.0 - dirt), vec3(1.0), ramp2(n, 0.35, 0.7));
		// Mortar crevices darken softly and sit rougher than fired brick/painted gate panels.
		ALBEDO = c * (1.0 - 0.22 * joint) * (0.90 + 0.10 * bevel);
		ROUGHNESS = mix(clamp(roughness + (k.y - 0.5) * 0.12, 0.15, 1.0), min(1.0, roughness + 0.18), joint);
		SPECULAR = specular;
		finish_surface(fields, ALBEDO, ROUGHNESS);
		float h = fields.x * 0.0011 - joint * min(mortar, 0.0038) + bevel * 0.0012;
		NORMAL = bump_surface(VERTEX, NORMAL, h);
	}
}
