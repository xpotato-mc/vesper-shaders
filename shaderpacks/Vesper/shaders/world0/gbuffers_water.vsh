#version 330 compatibility
#include "/lib/options.glsl"
#if defined(VESPER_LOCAL_SHADOWS) && defined(IRIS_FEATURE_CUSTOM_IMAGES) && defined(VESPER_FALL_FOAM)
#extension GL_ARB_shader_image_load_store : require
#define VESPER_FALL_GRID
#define VESPER_GRID_READ
#endif
#include "/lib/water.glsl"
in vec4 mc_Entity;
uniform mat4 gbufferModelView;
uniform int isEyeInWater;
uniform vec3 cameraPosition,vesperAmbienceWind;
uniform float frameTimeCounter,rainStrength;
out vec3 restPos;
out float impact;
flat out float fallTop;
#ifdef VESPER_FALL_GRID
in vec4 at_midBlock;
#include "/lib/grid.glsl"
bool hasFall(ivec3 p){
    return insideGrid(p) && (imageLoad(vesperGrid,blockTexel(p)).r & (fallVoxel<<blockShift(p)))!=0u;
}
// Count contiguous falling water only. Missing columns use simple foam.
float findTop(vec3 center){
    ivec3 v=ivec3(floor(gridPos(center)));
    if(!hasFall(v))return -1024.;
    int count=1;
    for(int i=1;i<=16;i++){
        if(!hasFall(v+ivec3(0,i,0)))break;
        count++;
    }
    if(v.y+count>=gridExtent.y)count=17; // Hidden lip: assume developed flow.
    return floor(center.y+cameraPosition.y)+float(count);
}
#endif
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
    restPos=relativePos;
    impact=0.;
    fallTop=-1024.;
#ifdef VESPER_FALL_GRID
    if(material==10014)fallTop=findTop(restPos+at_midBlock.xyz/64.);
    // Test the four columns sharing an exposed surface corner. Interpolate
    // into the adjacent water, without sampling the grid per fragment.
    if(isEyeInWater==0 && material==10000 && length(restPos)<48.){
        ivec3 q=ivec3(floor(gridPos(restPos)+vec3(.5,.6,.5)));
        if(hasFall(q) || hasFall(q-ivec3(1,0,0)) ||
           hasFall(q-ivec3(0,0,1)) || hasFall(q-ivec3(1,0,1)))
            impact=1.-smoothstep(36.,48.,length(restPos));
    }
#endif
#ifdef VESPER_WATER
#ifdef VESPER_SWELL
    if(material==10000 || material==10014){
        relativePos.y+=swellOffset(restPos,cameraPosition,frameTimeCounter,vesperAmbienceWind,rainStrength);
        gl_Position=gl_ProjectionMatrix*gbufferModelView*vec4(relativePos,1.);
    }
#endif
#endif
}
