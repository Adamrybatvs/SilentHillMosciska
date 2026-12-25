shader_type spatial;
render_mode cull_disabled;
// Hair made of locks. The normals point away from the head on both sides of a lock: the usual flip on the back side
// lit single locks from behind and the hair glittered.
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = texture(colour, UV).rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.18;
}
