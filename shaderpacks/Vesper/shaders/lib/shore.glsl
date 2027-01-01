// A camera-relative block cache. Side and top use separate atlas sprites.
// Full opaque cubes only. Missing or out-of-range cells defer to normal optics.
const ivec3 shoreExtent=ivec3(48,32,48);
vec3 shorePoint(vec3 p){return p+fract(cameraPosition)+vec3(24.,12.,24.);}
bool shoreBounds(ivec3 v){return all(greaterThanEqual(v,ivec3(0))) && all(lessThan(v,shoreExtent));}
ivec3 shoreSlot(ivec3 v,bool top){return ivec3(2*v.x+int(top),v.yz);}
#ifdef VESPER_SHORE_WRITE
layout(r32ui) coherent uniform uimage3D vesperShore;
uniform int isEyeInWater;
void cacheShore(vec3 p,int id,vec2 corner){
    if(isEyeInWater!=1 || (id!=10006 && id!=10009))return;
    // Use a single UV corner per full face. All four vertices would
    // otherwise compute and atomically submit the same sprite.
    if(any(greaterThanEqual(corner,mc_midTexCoord)))return;
    ivec3 v=ivec3(floor(shorePoint(p+at_midBlock.xyz/64.)));
    // Refracted rays start above the eye. Leave two layers below it
    // for tilted wave normals and grazing rays along the waterline.
    if(v.y<10 || !shoreBounds(v))return;
    vec2 halfUV=abs(mc_midTexCoord-corner);
    if(any(lessThan(halfUV,vec2(.000125))) || any(greaterThan(halfUV,vec2(.125))))return;
    uvec2 size=uvec2(round(-log2(halfUV)));
    uvec2 center=uvec2(round(mc_midTexCoord*4096.));
    if(any(greaterThanEqual(center,uvec2(4096))))return;
    uint code=center.x|(center.y<<12u)|(size.x<<24u)|(size.y<<28u);
    // Transform the submitted face normal back into world space.
    float up=(mat3(shadowModelViewInverse)*gl_NormalMatrix*gl_Normal).y;
    if(up<-.5)return;
    imageAtomicMax(vesperShore,shoreSlot(v,up>.5),code);
}
#else
layout(r32ui) readonly restrict uniform uimage3D vesperShore;
float nearShore(vec3 p,vec3 ray,out vec3 albedo,out float travel){
    albedo=vec3(0.);travel=0.;
    vec3 start=shorePoint(p);
    ivec3 cell=ivec3(floor(start));
    if(!shoreBounds(cell))return 0.;
    ivec3 stepDir=ivec3(sign(ray));
    vec3 stride=1./max(abs(ray),vec3(.000001));
    vec3 edge=mix(fract(start),1.-fract(start),greaterThanEqual(ray,vec3(0.)))*stride;
    // Walk using scalar distances to avoid dynamically indexing a
    // vector on every crossed cell. Keep Z before X before Y on ties.
    for(int i=0;i<32;i++){
        bool xFirst=edge.x<edge.z;
        bool top=edge.y<min(edge.x,edge.z);
        travel=min(edge.y,min(edge.x,edge.z));
        if(travel>=17.)break;
        ivec3 mask=top?ivec3(0,1,0):xFirst?ivec3(1,0,0):ivec3(0,0,1);
        cell+=stepDir*mask;
        if(!shoreBounds(cell))break;
        edge+=stride*vec3(mask);
        uint code=imageLoad(vesperShore,shoreSlot(cell,top)).r;
        if(code==0u)continue;
        vec3 point=start+ray*travel;
        vec2 face=top?point.xz:vec2(xFirst?point.z:point.x,-point.y);
        vec2 center=vec2(code&4095u,(code>>12u)&4095u)/4096.;
        vec2 extent=exp2(-vec2((code>>24u)&15u,code>>28u));
        vec2 st=clamp(fract(face)*2.-1.,vec2(-.93),vec2(.93));
        vec4 tex=textureLod(gtexture,center+extent*st,0.);
        if(tex.a<.5)return 0.;
        albedo=tex.rgb*(top?.93:xFirst?.61:.72);
        vec3 margin=min(point,vec3(shoreExtent)-point);
        return smoothstep(.4,2.,min(min(margin.x,margin.y),margin.z))*(1.-smoothstep(13.,17.,travel));
    }
    return 0.;
}
#endif
