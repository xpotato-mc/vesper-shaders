#version 330 compatibility
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
out float dropY;
out vec2 uv;
out vec2 lightUV;
out vec4 tint;
void main() {
    gl_Position = ftransform();
    dropY = cameraPosition.y + (gbufferModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).y;
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lightUV = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
}
