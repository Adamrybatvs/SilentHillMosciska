// Granda's coat: hair cards from build_granda.py. COLOR = colour of the hair at its root (linear),
// UV.x picks one of four tufts of fur.png, UV.y = 1 at the root and 0 at the tip.
// The strands run along BINORMAL; light() gives them the moving highlight of combed hair.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, alpha_to_coverage;

uniform sampler2D fur : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float dampness = 0.0;
uniform float motion = 0.0;
uniform float shade : hint_range(0.0, 1.0) = 1.0;       // 0 for the short hair of the face and the legs

varying vec3 nrm;
varying vec3 strand;

void vertex() {
	float tip = 1.0 - UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 2.3 + w.x * 5.0 + w.z * 4.0) + 0.5 * sin(TIME * 5.1 + w.x * 11.0);
	VERTEX += vec3(0.0022, -0.0008, 0.0016) * gust * tip * tip * (1.0 + 2.0 * motion);
	nrm = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	strand = (MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(fur, UV);
	float tip = 1.0 - UV.y;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.30;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(fur, 0));
	NORMAL = normalize(nrm);                    // the lay of the coat, never flipped on the back of a card
	float deep = mix(mix(0.97, 0.42, shade), 1.0, smoothstep(0.0, 0.55, tip));   // roots sit in the shade of the coat
	vec3 c = COLOR.rgb * mix(0.90, 1.0, shade) * deep * mix(mix(0.92, 0.62, shade), mix(1.04, 1.12, shade), t.r);
	float dark = 1.0 - smoothstep(0.02, 0.20, max(c.r, max(c.g, c.b)));
	c += vec3(0.010, 0.0062, 0.0040) * dark * smoothstep(0.55, 1.0, tip);        // sun-bleached black tips
	ALBEDO = c * (1.0 - 0.35 * dampness);
	AO = deep;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.62, 0.38, dampness);
	SPECULAR = 0.26;                              // the sky glints on black hair even in the shade
	BACKLIGHT = c * 0.35 * tip;
}

void light() {
	vec3 n = normalize(nrm);
	vec3 s = normalize(strand + n * 0.12);
	float ndl = dot(n, LIGHT);
	float wrap = clamp((ndl + 0.32) / 1.32, 0.0, 1.0);
	float along = dot(s, LIGHT);
	float hair = sqrt(max(0.0, 1.0 - along * along));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * mix(1.0, hair, 0.45) / PI;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * BACKLIGHT * clamp(-ndl, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float th = dot(s, h);
	float shine = pow(sqrt(max(0.0, 1.0 - th * th)), mix(46.0, 90.0, dampness));
	float dark = 1.0 - smoothstep(0.02, 0.25, max(ALBEDO.r, ALBEDO.g));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * shine * clamp(ndl * 1.4 + 0.1, 0.0, 1.0)
			* mix(0.012, 0.011, dark) * (1.0 + 2.0 * dampness);
}
