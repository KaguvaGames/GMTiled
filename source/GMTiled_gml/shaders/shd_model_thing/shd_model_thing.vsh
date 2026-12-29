// The village as a model: a tile that stands up. Slices of its picture, one behind the other, make it round.
attribute vec3 in_Position;        // where it stands, and how thick it is
attribute vec4 in_Colour;          // two random numbers, how far the wind moves it
attribute vec2 in_TextureCoord0;   // its place in the atlas
attribute vec2 in_TextureCoord1;   // to the right and up from where it stands
attribute vec2 in_TextureCoord2;   // which slice, what it is
varying vec2 v_atlas;
varying vec3 v_world;
varying vec4 v_kind;               // slice, what it is, thickness, how far it stands up
varying vec4 v_random;

uniform vec3 u_eye;
uniform vec3 u_right;
uniform vec3 u_up;
uniform vec3 u_ahead;
uniform vec4 u_lens;    // zoom x, zoom y, near, far
uniform float u_flip;   // surfaces lie the other way up in Direct3D and OpenGL

vec4 see(vec3 p) {
    vec3 d = p - u_eye;
    float w = dot(d, u_ahead);
    float k = u_lens.w / (u_lens.w - u_lens.z);
    return vec4(dot(d, u_right) * u_lens.x, dot(d, u_up) * u_lens.y * u_flip, k * (w - u_lens.z), w);
}

uniform vec4 u_way;     // 0: seen, 1: its shadow on the map; mirrored in the water: -1; map width, height
uniform vec4 u_rise;    // seconds since the model began to stand up, from where (x, y), seconds for the wind
uniform vec3 u_sun_way;

void main() {
    float slow = distance(in_Position.xy, u_rise.yz) / 300.0;
    float t = clamp((u_rise.x - slow - in_Colour.r * 0.25) / 0.75, 0.0, 1.0);
    float b = t - 1.0;
    float s = t <= 0.0 ? 0.0 : 1.0 + 2.7 * b * b * b + 1.7 * b * b;
    float turn = s * 1.5707963;
    float up = in_TextureCoord1.y;
    float slice = in_TextureCoord2.x * clamp(s, 0.0, 1.0);
    float wind = sin(u_rise.w * 1.7 + in_Position.x * 0.021 + in_Position.y * 0.013 + in_Colour.g * 3.0) + 0.4 * sin(u_rise.w * 4.1 + in_Colour.r * 40.0);
    float sway = wind * in_Colour.b * up * up * 0.0022 * clamp(s, 0.0, 1.0);
    vec3 p = vec3(in_Position.x + in_TextureCoord1.x + sway, in_Position.y - up * cos(turn) + slice * sin(turn), up * sin(turn) + slice * cos(turn));
    p.z += (1.0 - clamp(s, 0.0, 1.0)) * (0.3 + in_Position.y * 0.002);
    v_atlas = in_TextureCoord0;
    v_kind = vec4(in_TextureCoord2.x, in_TextureCoord2.y, in_Position.z, clamp(s, 0.0, 1.0));
    v_random = in_Colour;
    v_world = p;
    if (u_way.x > 0.5) {
        vec2 ground = p.xy - u_sun_way.xy / max(0.18, u_sun_way.z) * max(0.0, p.z) * step(0.01, s);
        gl_Position = vec4(ground.x / u_way.z * 2.0 - 1.0, (1.0 - ground.y / u_way.w * 2.0) * u_flip, 0.5, 1.0);
    }
    else gl_Position = see(vec3(p.xy, p.z * u_way.y));
}
