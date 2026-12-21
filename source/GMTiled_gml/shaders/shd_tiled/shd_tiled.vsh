// GMTiled: tiles and pictures of a map.
attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;

varying vec2 v_place;
varying vec4 v_colour;

uniform vec4 u_tiled_tint;   // the layer's tint and opacity

void main() {
    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(in_Position, 1.0);
    v_colour = in_Colour * u_tiled_tint;
    v_place = in_TextureCoord;
}
