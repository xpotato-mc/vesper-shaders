#version 330 compatibility
#include "/lib/options.glsl"
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#ifdef VESPER_LOCAL_SHADOWS
#define VESPER_GRID_ACTIVE
#endif
#endif
#include "/lib/wind.glsl"
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowModelView;
out vec2 uv;
out float casterSky;
#include "/lib/glass.glsl"
flat out int caster;
#ifdef VESPER_GRID_ACTIVE
in vec4 at_midBlock;
#include "/lib/grid.glsl"

void recordBlock(vec3 p,int id){
    ivec3 v=ivec3(floor(gridPos(p+at_midBlock.xyz/64.)));
    if(!insideGrid(v))return;
    if(stained(id)) imageAtomicOr(vesperGrid,blockTexel(v),uint(id-10098)<<blockShift(v));
    if(id==10006 || id==10009) imageAtomicOr(vesperGrid,blockTexel(v),1u<<blockShift(v));
    if(id==10005 || id==10007 || id==10008){
        ivec3 index=v/cellSize;
        imageAtomicOr(vesperGrid,columnMask(index.xz),1u<<index.y);
        uint code=packLamp(v);
        if(id!=10005){
            imageAtomicMax(vesperGrid,lampBase+index+ivec3(48,0,0),code|(id==10008?soulFlag:0u));
            return;
        }
        imageAtomicMax(vesperGrid,lampBase+index,code);
        // Store both extrema without races between duplicated mesh vertices.
        imageAtomicMax(vesperGrid,lampBase+v/cellSize+ivec3(24,0,0),code^lampMask);
    }
}
#endif
void main() {
    casterSky=clamp((gl_TextureMatrix[1]*gl_MultiTexCoord1).y,0.,1.);
    caster=int(mc_Entity.x);
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    vec3 p=(shadowModelViewInverse*gl_ModelViewMatrix*gl_Vertex).xyz;
#ifdef VESPER_GRID_ACTIVE
    recordBlock(p,int(mc_Entity.x));
#endif
    gl_Position=gl_ProjectionMatrix*shadowModelView*vec4(sway(p),1.0);
}
