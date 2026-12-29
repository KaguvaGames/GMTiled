// The village as a model: snowflakes, leaves, fireflies, smoke and the light around lamps.
precision highp float;
varying vec2 v_corner;
varying vec4 v_look;
uniform vec4 u_kind;    // what, brightness
uniform vec3 u_colour;

void main() {
    float l = length(v_corner);
    if (l > 1.0) discard;
    float soft = (1.0 - l) * (1.0 - l);
    if (u_kind.x < 0.5) gl_FragColor = vec4(u_colour, smoothstep(1.0, 0.4, l) * u_kind.y);
    else if (u_kind.x < 1.5) {
        if (max(abs(v_corner.x), abs(v_corner.y) * 1.7) > 0.75) discard;
        gl_FragColor = vec4(mix(vec3(0.85, 0.32, 0.10), vec3(0.95, 0.72, 0.18), v_look.x) * u_colour, u_kind.y);
    }
    else if (u_kind.x < 3.5 && u_kind.x > 2.5) gl_FragColor = vec4(u_colour, soft * v_look.a * u_kind.y);
    else gl_FragColor = vec4(u_colour * (soft * soft + 0.6 * smoothstep(0.22, 0.05, l) * step(u_kind.x, 2.5)) * v_look.a * u_kind.y, 1.0);
}
