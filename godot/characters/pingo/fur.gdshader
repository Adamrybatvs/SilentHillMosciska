// Pingo's coat: hair cards from build_pingo.py, the picture of the hair is Granda's fur.png.
// COLOR = colour of the hair at its root (linear), UV.x picks one of four tufts, UV.y = 1 at the root and 0 at the tip.
// A sleek coat: the cards lie flat, so they differ little in tone, and black hair answers the sky with a cool sheen
// that runs across the strands (BINORMAL).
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
	VERTEX += vec3(0.0016, -0.0006, 0.0012) * gust * tip * tip * (1.0 + 2.0 * motion);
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
	NORMAL = normalize(nrm);
	float black = 1.0 - smoothstep(0.02, 0.16, max(COLOR.r, max(COLOR.g, COLOR.b)));
	float deep = mix(mix(0.97, 0.84, shade), 1.0, smoothstep(0.0, 0.5, tip));
	ALBEDO = COLOR.rgb * deep * mix(mix(0.92, 0.88, shade), 1.04, t.r) * (1.0 - 0.35 * dampness);
	AO = deep;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(0.60, 0.38, dampness);
	SPECULAR = mix(0.22, 0.13, black);
	BACKLIGHT = ALBEDO * 0.35 * tip;
}

void light() {
	vec3 n = normalize(nrm);
	vec3 s = normalize(strand + n * 0.10);
	float ndl = dot(n, LIGHT);
	float wrap = clamp((ndl + 0.32) / 1.32, 0.0, 1.0);
	float along = dot(s, LIGHT);
	float hair = sqrt(max(0.0, 1.0 - along * along));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * mix(1.0, hair, 0.45) / PI;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * BACKLIGHT * clamp(-ndl, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float th = dot(s, h);
	float across = sqrt(max(0.0, 1.0 - th * th));
	float black = 1.0 - smoothstep(0.02, 0.20, max(ALBEDO.r, ALBEDO.g));
	vec3 sheen = pow(across, 70.0) * 0.0045 * (1.0 - 0.4 * black) + pow(across, 10.0) * 0.0040 * black * vec3(0.72, 0.90, 1.25);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sheen * clamp(ndl * 1.4 + 0.1, 0.0, 1.0) * (1.0 + 2.0 * dampness);
}
