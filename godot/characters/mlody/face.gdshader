shader_type spatial;
uniform sampler2D face : source_color, repeat_disable, filter_linear_mipmap;
varying vec3 p;
void vertex(){ p = VERTEX; }
void fragment(){
    float d = .121 - p.y;
    vec2 uv = (vec2(150.,175.) + vec2(1320.,-627.)*p.x + vec2(593.,1260.)*d)/vec2(323.,341.);
    float mask = smoothstep(.015,.072,p.z)*(1.-smoothstep(.056,.078,abs(p.x)));
    mask *= smoothstep(-.003,.018,p.y)*(1.-smoothstep(.177,.215,p.y));
    vec3 base = mix(vec3(.54,.278,.19),vec3(.09,.046,.032),smoothstep(.173,.21,p.y));
    vec3 detail = texture(face,uv).rgb * mix(.58,1.56,smoothstep(-.05,.05,p.x));
    ALBEDO = mix(base, detail, mask*.95);
    ROUGHNESS = .78;
}
