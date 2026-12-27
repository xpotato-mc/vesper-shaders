#version 330 compatibility
#include "/lib/options.glsl"
#ifdef VESPER_LOCAL_SHADOWS
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#define VESPER_GRID_ACTIVE
#endif
#endif
#include "/lib/wind.glsl"
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowModelView;
out vec2 uv;
flat out int isWater;
#ifdef VESPER_GRID_ACTIVE
#include "/lib/grid.glsl"
in vec4 at_midBlock;
void recordBlock(vec3 p,int id){
    ivec3 v=ivec3(floor(gridPos(p+at_midBlock.xyz/64.)));
    if(!insideGrid(v))return;
    if(id==10006) imageAtomicMax(vesperGrid,v,1u);
    if(id==10005){
        uint code=0x200000u|uint(v.x)|uint(v.y<<7)|uint(v.z<<14);
        imageAtomicMax(vesperGrid,lampBase+v/cellSize,code);
    }
}
#endif
void main() {
    isWater=int(mc_Entity.x)==10000 ? 1 : 0;
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    vec3 p=(shadowModelViewInverse*gl_ModelViewMatrix*gl_Vertex).xyz;
#ifdef VESPER_GRID_ACTIVE
    recordBlock(p,int(mc_Entity.x));
#endif
    gl_Position=gl_ProjectionMatrix*shadowModelView*vec4(sway(p),1.0);
}
