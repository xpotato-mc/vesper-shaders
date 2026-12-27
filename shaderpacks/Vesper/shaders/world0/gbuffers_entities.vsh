#version 330 compatibility
out vec2 uv, lightUV;
out vec4 tint;
out vec3 entityNormal;
out float dist;
uniform mat4 gbufferModelViewInverse;
void main(){
    vec4 view=gl_ModelViewMatrix*gl_Vertex;
    gl_Position=gl_ProjectionMatrix*view;
    dist=length(view.xyz);
    entityNormal=mat3(gbufferModelViewInverse)*gl_NormalMatrix*gl_Normal;
    tint=gl_Color;
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    lightUV=clamp((gl_TextureMatrix[1]*gl_MultiTexCoord1).xy,.03125,.96875);
}
