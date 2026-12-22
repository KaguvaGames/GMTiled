// GMTiled: tiles and pictures of a map.
precision highp float;   // phones: 16-bit numbers put texture places on the wrong pixel at tile edges (iPhone 13)
varying vec2 v_place;
varying vec4 v_colour;

uniform vec4 u_tiled_key;    // rgb: a colour that isn't drawn when w is 2 or 3. When w is 1 or 3 the colour is multiplied with its alpha

void main() {
    vec4 c = texture2D(gm_BaseTexture, v_place);
    if (u_tiled_key.w > 1.5) {
        vec3 d = abs(c.rgb - u_tiled_key.rgb);
        if (d.r + d.g + d.b < 0.006) c.a = 0.0;
    }
    c *= v_colour;
    if ((u_tiled_key.w > 0.5 && u_tiled_key.w < 1.5) || u_tiled_key.w > 2.5) c.rgb *= c.a;
    gl_FragColor = c;
}
