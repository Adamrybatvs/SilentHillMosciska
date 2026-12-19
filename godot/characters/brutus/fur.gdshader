// Silky alpha-cutout fur card shader for Brutus (black shaggy mutt).
// UV.y = 0 at root, 1 at wispy tip. COLOR.rgb carries linear root-to-tip AO & subtle markings.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_opaque;

uniform sampler2D fur_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_scissor : hint_range(0.05, 0.9) = 0.32;
uniform float dampness = 0.0;
uniform float wind_time = 0.0;
uniform float run_flutter = 0.0;

varying float tip_v;
varying vec3 wpos;

void vertex() {
	tip_v = 1.0 - UV.y; // glTF flips V coordinate on export: 0 at root -> 1 at tip
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = tip_v * tip_v;
	float gust = sin(wind_time * 3.8 + wp.x * 7.5 + wp.z * 6.2) * 0.0045;
	float stride = sin(wind_time * 16.0 + wp.z * 12.0 + wp.y * 8.0) * 0.011 * run_flutter;
	VERTEX.x += (gust + stride) * w;
	VERTEX.y -= (abs(gust) * 0.35) * w;
	wpos = wp;
}

void fragment() {
	// Keep raw unflipped glTF UV orientation matching fur_tuft.png (root at bottom, tips at top).
	vec4 tex = texture(fur_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.4);

	// Rich jet-black velvety coat modulated subtly by individual strand sheen from fur_tuft.rgb
	vec3 coat = COLOR.rgb * mix(0.32, 0.72, tex.r) * 0.58;
	// Wet rain / fog darkens and slicks the coat slightly
	coat *= (1.0 - 0.28 * dampness);

	// Soft subtle velvet edge sheen so black fur reads in 3D without turning silvery-grey in sun!
	vec3 sheen_col = mix(vec3(0.022, 0.022, 0.028), vec3(0.055, 0.060, 0.072), dampness);
	ALBEDO = coat + sheen_col * rim * (0.25 + 0.75 * tip_v);

	ROUGHNESS = mix(0.78 - 0.10 * tip_v, 0.34, dampness * 0.75);
	SPECULAR = mix(0.22, 0.55, dampness);
	// Clearcoat only when damp/wet so dry black fur never catches giant white sky glare patches.
	CLEARCOAT = dampness * 0.38;
	CLEARCOAT_ROUGHNESS = mix(0.45, 0.16, dampness);
	// Faint warm dark-espresso translucency when sunlight filters through wispy hair tips from behind
	BACKLIGHT = vec3(0.045, 0.030, 0.018) * tip_v * (1.0 - 0.5 * dampness);
}
