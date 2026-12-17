shader_type spatial;
instance uniform float travel = 0.0;
instance uniform float gape = 1.0;
instance uniform bool cervical = false;
instance uniform vec3 chin = vec3(0.0);
instance uniform vec3 arch = vec3(0.0);
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	VERTEX.y += UV.x * travel * (1.0-gape);
	if (cervical) {
		float t = clamp(VERTEX.y,0.0,1.0);
		float u = 1.0-t;
		vec3 root = vec3(0.0,1.96,-0.46);
		vec3 shoulder = root + vec3(0.44,1.02,-0.58);
		vec3 a = mix(root,shoulder,t);
		vec3 b = mix(shoulder,arch,t);
		vec3 c = mix(arch,chin,t);
		vec3 start = mix(a,b,t);
		vec3 end = mix(b,c,t);
		vec3 axis = normalize(end-start);
		vec3 z = normalize(cross(vec3(1.0,0.0,0.0),axis));
		mat3 frame = mat3(cross(axis,z),axis,z);
		VERTEX = mix(start,end,t)+frame*vec3(VERTEX.x,0.0,VERTEX.z);
		NORMAL = frame*NORMAL;
	}
}

void fragment() {
	vec3 p = rest*vec3(73.0,64.0,89.0);
	float stain = sin(p.x+sin(p.z))*sin(p.y+sin(p.x*1.6));
	float pore = sin(17.0*p.x+sin(11.0*p.y))*sin(19.0*p.z+8.0*p.y);
	float vein = abs(sin(1.72*p.x+sin(p.y*1.39+sin(p.z))+0.43*stain+0.12*pore));
	vec3 pigment = COLOR.rgb*(0.94+0.19*stain+0.06*pore);
	ALBEDO = pigment*mix(vec3(0.61,0.41,0.48),vec3(1.0),smoothstep(0.0,0.115,vein));
	// glTF flips Blender's V coordinate on export.
	float wet = 1.0-UV.y;
	ROUGHNESS = clamp(0.59-wet*0.33+0.075*stain,0.21,0.85);
	SPECULAR = 0.21+0.25*wet;
}
