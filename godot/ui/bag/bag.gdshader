// The shop's plastic bag lying flat (bag.gd). The plane is pushed up by the height that make_bag.py drew,
// the normals come from the same height, and the alpha cuts out the handles.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D print_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D height_map : filter_linear_mipmap;
uniform float height = 0.034;

void vertex() {
	VERTEX.y += textureLod(height_map, UV, 1.0).r * height;
}

void fragment() {
	vec4 c = texture(print_map, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 0.42;
	SPECULAR = 0.4;
}
