shader_type spatial;
// Jacek's face: the portrait cropped from the video, faded into plain skin outside the face.
// The head mesh is turned round (faces -Z), so "local" is (-x, height, y) of build_jacek.py.
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 local;
void vertex() {
    local = VERTEX;
}
void fragment() {
    float mask = smoothstep(.015,.068,-local.z);
    mask *= 1.0-smoothstep(.046,.064,abs(local.x));
    // above the brows the photo shows the fringe, which the modelled hair covers anyway
    mask *= 1.0-smoothstep(.14,.165,local.y);
    // below the chin the photo shows the collar: fade to plain skin
    mask *= smoothstep(.0,.02,local.y);
    vec3 skin = vec3(.25,.098,.072);
    // the video frame is in hard sunlight with a red cast: take the shading from its luminance
    // (relative to the cheeks, about .11) on the skin colour, and only a quarter of its own colour
    vec3 photo = texture(portrait,UV).rgb;
    float lum = dot(photo, vec3(.2126,.7152,.0722));
    vec3 detail = mix(skin * clamp(lum / .11, .08, 2.6), photo * vec3(1.1,1.5,1.3), .25);
    ALBEDO = mix(skin,detail,mask);
    ROUGHNESS = .78;
    SPECULAR = .22;
}
