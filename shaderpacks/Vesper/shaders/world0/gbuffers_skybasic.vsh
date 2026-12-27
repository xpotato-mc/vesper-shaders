#version 330 compatibility
out vec4 skyVertexColor;
void main() {
    skyVertexColor = gl_Color;
    gl_Position = ftransform();
}
