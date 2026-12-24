// Luna's eyes: wet and dark, with the glint of a window high up. The glint is drawn where the cornea would mirror
// a light above the viewer's right shoulder, so it stays alive in the dim hall, where nothing bright is reflected.
shader_type spatial;

uniform sampler2D iris : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float glint : hint_range(0.0, 2.0) = 0.45;

varying vec3 up;

void vertex() {
	up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	ALBEDO = texture(iris, UV).rgb;
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
	vec3 r = reflect(-VIEW, normalize(NORMAL));
	vec3 window = normalize(normalize(up) * 0.75 + vec3(0.42, 0.0, 0.0) + VIEW * 0.75);
	float g = smoothstep(0.945, 0.975, dot(r, window));
	vec3 low = normalize(normalize(up) * -0.55 + VIEW * 0.85);
	float rim = smoothstep(0.80, 1.0, dot(r, low)) * 0.05;
	EMISSION = vec3(0.86, 0.93, 1.0) * (g + rim) * glint;
}
