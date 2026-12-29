// The village as a model: what is around it.
precision highp float;
varying vec2 v_place;
uniform vec4 u_view;    // width, height, seconds, how dark it is
uniform vec4 u_turn;    // which way the camera looks
uniform vec3 u_top;
uniform vec3 u_low;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
    float s = noise(p) * 0.5;
    s += noise(p * 2.1 + 5.0) * 0.27;
    s += noise(p * 4.3 + 9.0) * 0.15;
    s += noise(p * 8.7 + 2.0) * 0.08;
    return s;
}

void main() {
    vec2 p = v_place / u_view.xy;
    vec3 c = mix(u_top, u_low, smoothstep(0.0, 1.0, p.y));
    vec2 q = vec2(p.x * u_view.x / u_view.y + u_turn.x * 1.6, p.y - u_turn.y);
    float far = 0.35 + p.y * 1.1;
    float m = cloud(vec2(q.x / far * 2.2 + u_view.z * 0.03, 6.0 / far + u_view.z * 0.02));
    vec3 white = mix(u_low, vec3(1.0), 0.45) * (1.0 - u_view.w * 0.55);
    c = mix(c, white, smoothstep(0.46, 0.74, m) * (0.25 + 0.4 * p.y));
    vec2 star = floor(vec2(q.x, p.y) * 190.0);
    float s = step(0.9965, hash(star)) * (0.4 + 0.6 * sin(u_view.z * 2.0 + hash(star + 3.0) * 40.0));
    c += max(0.0, s) * u_view.w * smoothstep(0.75, 0.2, p.y) * (1.0 - smoothstep(0.4, 0.6, m));
    gl_FragColor = vec4(c, 1.0);
}
