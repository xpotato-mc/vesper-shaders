#include "/lib/glass.glsl"
// The first 96 layers contain opaque blocks, the last 24 contain two lamp slots, a fire slot and occupancy bits
// per 8 x 4 x 8 cell. Cell boundaries remain fixed in world coordinates.
// Only the shadow pass updates cells. Terrain can use read-only loads.
#ifdef VESPER_GRID_READ
layout(r32ui) readonly restrict uniform uimage3D vesperGrid;
#else
layout(r32ui) coherent uniform uimage3D vesperGrid;
#endif
vec3 gridPos(vec3 rel){
    return rel+mod(cameraPosition+4.,8.)+vec3(44.);
}
bool insideGrid(ivec3 v){
    return all(greaterThanEqual(v,ivec3(0))) && all(lessThan(v,ivec3(96)));
}
const ivec3 cellSize=ivec3(8,4,8);
const ivec3 lampBase=ivec3(0,96,0);
ivec3 columnMask(ivec2 xz){ return ivec3(36+xz.x,96,xz.y); }
