// The spiders' skin and shell (build_spider.py). COLOR.rgb = square root of the linear colour, COLOR.a = 1 in the open and 0 deep
// in a fold, UV = (wetness, how much it is shell and not skin), UV2 = (share of the jaw's turn, share of the push from inside).
// Heads are modelled with the mouth wide open; gape 0 turns the jaw shut.
// Included by skin.gdshader and by ../stork/neck_skin.gdshader, which bends it first (NECK).

uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;       // RG slope, B height
uniform float grain = 26.0;                                                       // tiles of detail per metre
uniform vec3 hinge = vec3(0.058, -0.018, 0.012);
uniform float pitch = 0.0;
uniform float yaw = 0.0;                                                          // the halves of a split jaw swing apart
uniform float roll = 0.0;                                                         // the halves of a back that opens lengthways (the centipede)
uniform vec3 shift = vec3(0.0);
uniform float push = 0.0;                                                         // metres the face in the abdomen heaves
instance uniform float gape = 0.0;
instance uniform float beat = 0.0;                                                // each spider in its own time

varying vec3 rest;
varying vec3 rest_n;

void vertex() {
	rest = VERTEX;
	rest_n = NORMAL;
	float w = UV2.x * (1.0 - gape);
	if (w > 0.0) {
		float side = sign(VERTEX.x);
		vec3 at = vec3(side * hinge.x, hinge.yz);
		vec3 p = VERTEX - shift * w - at;
		float a = -yaw * side * w;
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));               // (x, z)
		p.xz = r * p.xz;
		NORMAL.xz = r * NORMAL.xz;
		a = pitch * w;
		r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));                    // (y, z)
		p.yz = r * p.yz;
		NORMAL.yz = r * NORMAL.yz;
		a = roll * side * w;
		r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));                    // (x, y)
		p.xy = r * p.xy;
		NORMAL.xy = r * NORMAL.xy;
		VERTEX = p + at;
	}
	float heave = 0.6 * sin(TIME * 1.7 + beat) + 0.4 * sin(TIME * 4.3 + beat * 2.0 + VERTEX.x * 20.0);
	VERTEX += NORMAL * UV2.y * push * heave;
#ifdef NECK
	bend(VERTEX, NORMAL, BINORMAL);
#endif
}

void fragment() {
	vec3 k = pow(abs(normalize(rest_n)), vec3(4.0));
	k /= k.x + k.y + k.z;
	vec3 q = rest * grain;
	vec3 tx = texture(detail, q.zy).rgb;
	vec3 ty = texture(detail, q.xz).rgb;
	vec3 tz = texture(detail, q.xy).rgb;
	float height = tx.b * k.x + ty.b * k.y + tz.b * k.z;
	vec3 slope = vec3(0.0, tx.g - 0.5, tx.r - 0.5) * k.x + vec3(ty.r - 0.5, 0.0, ty.g - 0.5) * k.y + vec3(tz.r - 0.5, tz.g - 0.5, 0.0) * k.z;
	float shell = UV.y;
	float wet = UV.x;
	float open = COLOR.a;
	NORMAL = normalize(NORMAL - mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * slope * mix(1.15, 0.75, shell));
	vec3 c = COLOR.rgb * COLOR.rgb;
	c *= mix(0.72, 1.22, height);
	c = mix(c, c * vec3(0.80, 0.52, 0.55), (1.0 - shell) * (1.0 - smoothstep(0.28, 0.50, height)) * 0.35);       // dirt and blood in the pores
	ALBEDO = c;
	ROUGHNESS = clamp(mix(0.66, 0.24, wet) + (0.5 - height) * 0.30, 0.10, 1.0);
	SPECULAR = mix(0.38, 0.55, wet) * mix(0.35, 1.0, open);
	AO = mix(0.25, 1.0, open);
	AO_LIGHT_AFFECT = 0.45;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	BACKLIGHT = vec3(0.045, 0.012, 0.008) * (1.0 - shell) * (0.4 + rim);
}
