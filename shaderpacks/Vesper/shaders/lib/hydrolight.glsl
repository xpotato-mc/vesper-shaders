#ifndef VESPER_HYDROLIGHT
#define VESPER_HYDROLIGHT
#include "/lib/water.glsl"
// The shadow depth interval is a distance along the light, not vertical
// depth. Convert back through the orthographic projection and light basis.
float surfaceDepth(vec3 pos){
    vec3 q=shadowCoord(pos);
    if(any(greaterThan(abs(q-.5),vec3(.498))))return -1.;
    ivec2 px=ivec2(q.xy*vec2(textureSize(shadowtex0,0)));
    vec3 tag=texelFetch(shadowcolor0,px,0).rgb;
    if(tag.g<.95 || max(tag.r,tag.b)>.01)return -1.;
    float top=texelFetch(shadowtex0,px,0).r;
    float opaque=texelFetch(shadowtex1,px,0).r;
    if(top>=q.z || opaque<q.z-.00012)return -1.;
    return (q.z-top)*2.*abs(shadowModelView[1].z)/max(.00001,abs(shadowProjection[2].z));
}
vec2 bentSun(vec3 sun){
    vec2 slope=sun.xz/1.333;
    return slope*inversesqrt(max(.01,1.-dot(slope,slope)));
}
// Phase-lock the projected pattern to the actual short and long surface waves.
float focusedWater(vec2 surface,float t,float depth,vec3 wind,float rain){
    vec2 bend=vesperWave(surface,t).xz+vesperSwell(surface,t,1.,0.,wind,rain);
    vec2 q=surface*3.15+bend*(6.+min(depth,7.)*1.8);
    q+=.55*sin(q.yx*1.2+vec2(.68,-.76)*t);
    float a=sin(q.x+.72*t)+sin(q.y-.64*t)+.68*cos(dot(q,vec2(.79,1.17))+t);
    float b=sin(q.x*1.56-.52*t)+cos(q.y*1.23+.6*t);
    return exp2(-15.*a*a)+.46*exp2(-26.*b*b);
}
#endif
