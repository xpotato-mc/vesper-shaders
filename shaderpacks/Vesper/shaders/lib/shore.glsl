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
    ivec3 v=ivec3(floor(shorePoint(p+at_midBlock.xyz/64.)));
    if(!shoreBounds(v))return;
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
    for(int i=0;i<32;i++){
        int axis=edge.x<edge.z?0:2;
        if(edge.y<edge[axis])axis=1;
        travel=edge[axis];
        if(travel>=17.)break;
        cell[axis]+=stepDir[axis];
        if(!shoreBounds(cell))break;
        edge[axis]+=stride[axis];
        uint code=imageLoad(vesperShore,shoreSlot(cell,axis==1)).r;
        if(code==0u)continue;
        vec3 point=start+ray*travel;
        vec2 face=axis==1?point.xz:vec2(axis==0?point.z:point.x,-point.y);
        vec2 center=vec2(code&4095u,(code>>12u)&4095u)/4096.;
        vec2 extent=exp2(-vec2((code>>24u)&15u,code>>28u));
        vec2 st=clamp(fract(face)*2.-1.,vec2(-.93),vec2(.93));
        vec4 tex=textureLod(gtexture,center+extent*st,0.);
        if(tex.a<.5)return 0.;
        albedo=tex.rgb*(axis==1?.93:axis==0?.61:.72);
        vec3 margin=min(point,vec3(shoreExtent)-point);
        return smoothstep(.4,2.,min(min(margin.x,margin.y),margin.z))*(1.-smoothstep(13.,17.,travel));
    }
    return 0.;
}
#endif
