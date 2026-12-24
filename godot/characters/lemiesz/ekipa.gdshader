// The players (build_lemiesz.py): COLOR.rgb their colour, COLOR.a the mud, UV2.x roughness, UV2.y how open the place is.
// UV points into the shirts' print; where UV.x is -1, UV.y is the distance in decimetres into the white piping.
shader_type spatial;

uniform sampler2D stroje : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ziarno : filter_linear_mipmap, repeat_enable;

const vec3 PIPING = vec3(0.86, 0.85, 0.81);
const vec3 MUD = vec3(0.095, 0.052, 0.024);

varying vec3 place;
varying vec3 side;

void vertex() {
	place = VERTEX * 4.0;
	side = abs(NORMAL);
}

void fragment() {
	vec3 w = side * side * side;
	w /= max(w.x + w.y + w.z, 0.0001);
	vec2 g = texture(ziarno, place.zy).rg * w.x + texture(ziarno, place.xz).rg * w.y + texture(ziarno, place.xy).rg * w.z;
	vec3 colour = pow(max(COLOR.rgb, 0.0), vec3(2.2));   // at a triangle's edge MSAA can read below black
	vec3 print = texture(stroje, UV).rgb;
	float edge = fwidth(UV.y);
	if (UV.x > -0.5) {
		colour = print;
	} else {
		colour = mix(colour, PIPING, smoothstep(-edge, edge, UV.y));
	}
	float mud = smoothstep(0.30, 1.05, COLOR.a + (g.g - 0.5) * 1.3) * clamp(COLOR.a * 4.0, 0.0, 1.0);
	colour = mix(colour, MUD * (0.55 + 0.9 * g.r), mud * 0.88);
	ALBEDO = max(colour * (0.88 + 0.24 * g.r) * UV2.y, 0.0);
	ROUGHNESS = clamp(mix(UV2.x, 0.92, mud), 0.05, 1.0);
	SPECULAR = 0.42;
}
