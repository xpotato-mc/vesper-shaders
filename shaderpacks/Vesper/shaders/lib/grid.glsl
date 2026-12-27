// The first 64 layers contain opaque blocks, the last 16 contain a lamp
// per 8 x 4 x 8 cell. Cell boundaries remain fixed in world coordinates.
layout(r32ui) coherent uniform uimage3D vesperGrid;
vec3 gridPos(vec3 rel){
    return rel+mod(cameraPosition,8.)+vec3(32.);
}
bool insideGrid(ivec3 v){
    return all(greaterThanEqual(v,ivec3(0))) && all(lessThan(v,ivec3(64)));
}
const ivec3 cellSize=ivec3(8,4,8);
const ivec3 lampBase=ivec3(0,64,0);
