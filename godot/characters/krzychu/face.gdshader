shader_type spatial;
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 local;
void vertex() {
    local = VERTEX;
}
void fragment() {
    float mask = smoothstep(.015,.068,local.z);
    mask *= 1.0-smoothstep(.055,.078,abs(local.x));
    mask *= 1.0-smoothstep(.17,.198,local.y);
    vec3 skin = vec3(.43,.197,.126);
    vec3 detail = texture(portrait,UV).rgb;
    // Soften the daylight baked into the left cheek in the source frame.
    detail *= mix(.74,1.36,smoothstep(.21,.64,UV.x));
    ALBEDO = mix(skin,detail*.93+.07*skin,mask);
    ROUGHNESS = .81;
    SPECULAR = .2;
}
