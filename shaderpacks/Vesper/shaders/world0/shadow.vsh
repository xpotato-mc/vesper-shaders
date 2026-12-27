#version 330 compatibility
#include "/lib/wind.glsl"
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowModelView;
out vec2 uv;
flat out int isWater;
void main() {
    isWater=int(mc_Entity.x)==10000 ? 1 : 0;
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    vec3 p=(shadowModelViewInverse*gl_ModelViewMatrix*gl_Vertex).xyz;
    gl_Position=gl_ProjectionMatrix*shadowModelView*vec4(sway(p),1.0);
}
