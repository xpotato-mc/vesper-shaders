#include "/lib/options.glsl"
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#ifdef VESPER_LOCAL_SHADOWS
#define VESPER_GRID_ACTIVE
#endif
#endif
#include "/lib/wind.glsl"
#include "/lib/water.glsl"
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowModelView;
out vec2 uv;
out vec3 bedTint;
out float casterSky;
#include "/lib/glass.glsl"
flat out int caster;
#ifdef VESPER_GRID_ACTIVE
in vec4 at_midBlock;
#include "/lib/grid.glsl"
#ifdef VESPER_BED
#define VESPER_SHORE_WRITE
#include "/lib/shore.glsl"
#endif

void recordBlock(vec3 p,int id){
    // Test material before computing a block coordinate for every leaf.
    // Hanging state changes motion, not the lamp's color or the fire slot.
    if(id==10014){
        ivec3 water=ivec3(floor(gridPos(p+at_midBlock.xyz/64.)));
        if(insideGrid(water))imageAtomicOr(vesperGrid,blockTexel(water),fallVoxel<<blockShift(water));
        return;
    }
    if(id==10010)return; // vertical chain
    if(id==10013)id=10005;
    if(id==10011)id=10012;
    if((id<10005 || id>10012) && !stained(id))return;
    ivec3 v=ivec3(floor(gridPos(p+at_midBlock.xyz/64.)));
    if(!insideGrid(v))return;
    if(stained(id)) imageAtomicOr(vesperGrid,blockTexel(v),uint(id-10098)<<blockShift(v));
    if(id==10006 || id==10009) imageAtomicOr(vesperGrid,blockTexel(v),1u<<blockShift(v));
    if(id==10005 || id==10012 || id==10007 || id==10008){
        ivec3 index=v/cellSize;
        uint bit=1u<<index.y;
        uint prior=imageAtomicOr(vesperGrid,columnMask(index.xz),bit);
        // Only the first vertex in each occupied cell publishes its halo.
        if((prior&bit)==0u){
            for(int z=-1;z<=1;z++)for(int x=-1;x<=1;x++){
                ivec2 c=index.xz+ivec2(x,z);
                if(all(greaterThanEqual(c,ivec2(0))) && all(lessThan(c,gridExtent.xz/cellSize.xz)))
                    imageAtomicOr(vesperGrid,vicinity(c),bit);
            }
        }
        uint code=packLamp(v);
        if(id==10007 || id==10008){
            imageAtomicMax(vesperGrid,lampBase+index+ivec3(48,0,0),code|(id==10008?soulFlag:0u));
            return;
        }
        ivec3 local=v-index*cellSize;
        uint sliceBit=1u<<local.z;
        ivec3 summary=lampBase+index;
        if(id==10012){
            summary+=soulOffset;
            imageAtomicOr(vesperGrid,blockTexel(v),coldVoxel<<blockShift(v));
        }
        imageAtomicOr(vesperGrid,summary,sliceBit);
        imageAtomicOr(vesperGrid,lampSlice(index,local.z),1u<<(local.y*8+local.x));
    }
}
#endif
void main() {
    bedTint=gl_Color.rgb;
    casterSky=clamp((gl_TextureMatrix[1]*gl_MultiTexCoord1).y,0.,1.);
    caster=int(mc_Entity.x);
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    vec3 p=(shadowModelViewInverse*gl_ModelViewMatrix*gl_Vertex).xyz;
#ifdef VESPER_GRID_ACTIVE
    // Cube vertices share one cell. Elect one corner per complete quad
    // using its centre offset. Keep arbitrary geometry on the general path.
    vec3 cornerOffset=at_midBlock.xyz;
    bool cube=(caster==10006 || caster==10009) &&
              all(lessThan(abs(abs(cornerOffset)-vec3(32.)),vec3(.5)));
    // Each of the six faces contains exactly one of the two opposite
    // corners (+,+,+) and (-,-,-), independent of face UV orientation.
    if(!cube || abs(dot(sign(cornerOffset),vec3(1.)))>2.)recordBlock(p,caster);
#ifdef VESPER_BED
    cacheShore(p,caster,uv);
#endif
#endif
#ifdef VESPER_WATER
#ifdef VESPER_SWELL
    if(caster==10000 || caster==10014)
        p.y+=swellOffset(p,cameraPosition,frameTimeCounter,vesperAmbienceWind,rainStrength);
#endif
#endif
    gl_Position=gl_ProjectionMatrix*shadowModelView*vec4(sway(p),1.0);
}
