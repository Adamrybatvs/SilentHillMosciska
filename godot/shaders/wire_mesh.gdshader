// Chain-link / welded wire mesh on a flat panel: wires along the joints of a (rotated) grid,
// holes see-through. Far away the wires fade to their average coverage instead of shimmering.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;
#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(0.3);
uniform vec2 cell = vec2(0.055);
uniform float wire = 0.005;
uniform float rotation = 45.0;
uniform float metallic = 0.6;
uniform float roughness = 0.5;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 fields = surface_fields(wpos, mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 b = to_blender(wpos);
	// A fence running diagonally the other way would have x + y almost constant and its wires stretched.
	vec3 n = to_blender(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec2 p = vec2(n.x * n.y > 0.09 ? b.x - b.y : b.x + b.y, b.z);
	float a = radians(rotation);
	p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	vec3 k = brick(p, cell, 0.0, wire);
	float aa = max(fwidth(p.x) + fwidth(p.y), 1e-5);
	float sharp = clamp((wire - k.z) / aa + 0.5, 0.0, 1.0);
	float avg = clamp(2.0 * wire / cell.x + 2.0 * wire / cell.y, 0.0, 1.0);
	float far = clamp(aa / (min(cell.x, cell.y) * 0.5), 0.0, 1.0);
	ALPHA = mix(sharp, avg * 0.9, far);
	// Cylindrical highlight along the center of each wire.
	ALBEDO = color * (1.0 + (1.0 - far) * (0.28 - 0.52 * k.z / wire));
	METALLIC = metallic;
	ROUGHNESS = clamp(roughness - (1.0 - far) * 0.08, 0.15, 0.95);
	SPECULAR = 0.58;
	finish_surface(vec3(fields.x * 0.4, fields.y * 0.4, fields.z), ALBEDO, ROUGHNESS);
}
