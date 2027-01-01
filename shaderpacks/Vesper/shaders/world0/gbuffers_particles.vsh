#version 330 compatibility
out vec2 uv;
out vec2 lightUV;
out vec4 tint;
void main() {
    gl_Position = ftransform();
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lightUV = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
}
