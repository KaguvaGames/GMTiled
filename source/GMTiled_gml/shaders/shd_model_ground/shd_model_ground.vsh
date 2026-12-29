// The village as a model: the ground, which is the map itself, and the sides of the piece of land.
attribute vec3 in_Position;
varying vec3 v_world;
varying vec4 v_screen;
varying float v_far;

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

void main() {
    vec4 c = see(in_Position);
    gl_Position = c;
    v_world = in_Position;
    v_screen = vec4(c.x, c.y * u_flip, c.w, 0.0);
    v_far = c.w;
}
