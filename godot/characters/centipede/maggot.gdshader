// Maggots (build_centipede.py): COLOR.rgb = square root of the colour, UV2.x = each one's own time, UV2.y = 0 where it sits in the
// flesh and 1 at the free end.
shader_type spatial;

void vertex() {
	float t = TIME * (3.2 + 3.0 * UV2.x) + UV2.x * 40.0;
	float bend = UV2.y * UV2.y;
	VERTEX += vec3(sin(t), 0.35 * sin(t * 1.7), cos(t * 0.83 + 1.0)) * bend * 0.0055;
	VERTEX += NORMAL * 0.0004 * sin(t * 2.0 - UV2.y * 9.0);                       // it squeezes itself along
}

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb;
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
	BACKLIGHT = vec3(0.10, 0.07, 0.03);
}
