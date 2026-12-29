#include "/lib/glass.glsl"
// The first 96 layers contain opaque blocks, the last 24 contain two lamp slots, a fire slot and occupancy bits
// per 8 x 4 x 8 cell. Cell boundaries remain fixed in world coordinates.
// Only the shadow pass updates cells. Terrain can use read-only loads.
#ifdef VESPER_GRID_READ
layout(r32ui) readonly restrict uniform uimage3D vesperGrid;
#else
layout(r32ui) coherent uniform uimage3D vesperGrid;
#endif
// x=72..95 is outside all three lamp slots. Layer 96 holds exact
// column bits, 97 the union of the nine surrounding columns.
ivec3 vicinity(ivec2 c){return ivec3(72+c.x,97,c.y);}
// Four independent bytes per R32UI texel. Atomic OR is idempotent for
// repeated vertices of a block and preserves the three neighboring cells.
const ivec3 gridExtent=ivec3(192,96,192);
ivec3 blockTexel(ivec3 v){ return ivec3(v.x>>1,v.y,v.z>>1); }
uint blockShift(ivec3 v){ return uint((v.x&1)*8+(v.z&1)*16); }
// 8 bits X, 7 bits Y, 8 bits Z, followed by presence and soul-fire flags.
const uint lampMask=0x7fffffu, lampFlag=0x800000u, soulFlag=0x1000000u;
uint packLamp(ivec3 v){ return lampFlag|uint(v.x)|uint(v.y<<8)|uint(v.z<<15); }
ivec3 unpackLamp(uint code){ return ivec3(code&255u,(code>>8)&127u,(code>>15)&255u); }
vec3 gridPos(vec3 rel){
    return rel+mod(cameraPosition+4.,8.)+vec3(92.,44.,92.);
}
bool insideGrid(ivec3 v){
    return all(greaterThanEqual(v,ivec3(0))) && all(lessThan(v,gridExtent));
}
const ivec3 cellSize=ivec3(8,4,8);
// z=0..23 stores normal lamps and fires. Soul lamps have independent
// extrema in z=24..47 so they never evict an ordinary lamp in the same cell.
const ivec3 soulOffset=ivec3(0,0,24);
const ivec3 lampBase=ivec3(0,96,0);
ivec3 columnMask(ivec2 xz){ return ivec3(72+xz.x,96,xz.y); }
