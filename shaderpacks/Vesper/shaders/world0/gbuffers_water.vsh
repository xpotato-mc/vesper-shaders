#version 330 compatibility
in vec4 mc_Entity;
uniform mat4 gbufferModelViewInverse;
out vec2 uv;
out vec2 lightUV;
out vec4 tint;
out vec3 relativePos;
out vec3 worldNormal;
flat out int material;

void main() {
    gl_Position = ftransform();
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lightUV = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    relativePos = (gbufferModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).xyz;
    worldNormal = mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal);
    material = int(mc_Entity.x);
}
