#version 330 compatibility
#include "/lib/wind.glsl"
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
out vec2 uv, lm;
out vec4 tint;
out vec3 pos, norm;
flat out int material;
void main() {
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    lm=(gl_TextureMatrix[1]*gl_MultiTexCoord1).xy;
    tint=gl_Color;
    material=int(mc_Entity.x);
    norm=mat3(gbufferModelViewInverse)*gl_NormalMatrix*gl_Normal;
    pos=sway((gbufferModelViewInverse*gl_ModelViewMatrix*gl_Vertex).xyz);
    gl_Position=gl_ProjectionMatrix*gbufferModelView*vec4(pos,1.0);
}
