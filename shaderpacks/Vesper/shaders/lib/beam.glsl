#define VESPER_CLOUD_PROJECTION
#include "/lib/clouds.glsl"
vec3 sunlightAt(vec3 receiver,vec2 offset,vec2 slope,float bias){
    vec3 q=receiver+vec3(offset,0.);
    if(any(greaterThan(abs(q-.5),vec3(.499))))return vec3(0.);
    ivec2 pixel=ivec2(q.xy*vec2(textureSize(shadowtex0,0)));
    // Compare against the receiver plane at the fetched texel centre, not
    // the centre of the PCF kernel. Include the sub-texel rounding offset.
    vec2 centre=(vec2(pixel)+.5)/vec2(textureSize(shadowtex0,0));
    q.z+=dot(slope,centre-receiver.xy);
    float blocker=texelFetch(shadowtex1,pixel,0).r;
    if(blocker>=.999999 || blocker<q.z-bias)return vec3(0.);
    if(texelFetch(shadowtex0,pixel,0).r<q.z-bias){
        vec3 filterRGB=texelFetch(shadowcolor0,pixel,0).rgb;
        if(filterRGB.r>.05)return filterRGB;
    }
    return vec3(1.);
}
// In a cave require a real receiver
// with sky exposure and reject isolated cracks in the shadow projection.
float skyEvidence(float sky){
    return smoothstep(.065,.30,sky);
}
float supportedDepth(ivec2 pixel,float z){
    float d=texelFetch(shadowtex1,pixel,0).r;
    return float(d>=z && d<.999999);
}

// The combined depth already includes opaque casters. Only a nearer
// fragment can require a second depth lookup or a glass colour.
vec3 openSkyFlux(vec3 q){
    if(any(greaterThan(abs(q-.5),vec3(.499))))return vec3(0.);
    ivec2 pixel=ivec2(q.xy*vec2(textureSize(shadowtex0,0)));
    if(texelFetch(shadowtex0,pixel,0).r>=q.z)return vec3(1.);
    if(texelFetch(shadowtex1,pixel,0).r<q.z)return vec3(0.);
    vec3 filterRGB=texelFetch(shadowcolor0,pixel,0).rgb;
    return filterRGB.r>.05 ? filterRGB : vec3(1.);
}
vec3 solarFlux(vec3 q,float support,float openAir){
    if(any(greaterThan(abs(q-.5),vec3(.499))))return vec3(0.);
    ivec2 size=textureSize(shadowtex1,0);
    ivec2 pixel=ivec2(q.xy*vec2(size));
    float d=texelFetch(shadowtex1,pixel,0).r;
    if(d<q.z)return vec3(0.);
    if(d>=.999999 && openAir<=0.)return vec3(0.);
    vec4 caster=texelFetch(shadowcolor0,pixel,0);
    // In open sky a missing or dark receiver behind the sample cannot
    // cast a shadow. The nearer opaque blocker test above still applies.
    float confidence=mix(d>=.999999 ? 0. : skyEvidence(caster.a),1.,openAir);
    if(confidence<=0.)return vec3(0.);
    if(support>.1){
        if(any(lessThan(pixel,ivec2(1))) || any(greaterThanEqual(pixel,size-1)))return vec3(0.);
        float horizontal=supportedDepth(pixel+ivec2(1,0),q.z)+supportedDepth(pixel-ivec2(1,0),q.z);
        if(horizontal==0.)return vec3(0.);
        float vertical=supportedDepth(pixel+ivec2(0,1),q.z)+supportedDepth(pixel-ivec2(0,1),q.z);
        confidence*=min(1.,min(horizontal,vertical))*(horizontal+vertical)*.25;
    }
    if(confidence<=0.)return vec3(0.);
    vec3 pass=vec3(1.);
    if(caster.r>.05 && texelFetch(shadowtex0,pixel,0).r<q.z)pass=caster.rgb;
    return confidence*pass;
}
float cloudLight(vec3 p,vec3 sun){
#if defined(VESPER_SKY) && VESPER_CLOUD_STEPS > 0
    float y=cameraPosition.y+p.y;
    float baseY=vesperBase(); if(y>=baseY+46. || sun.y<.055)return 1.;
    vec2 q=(mod(cameraPosition.xz,8192.)+p.xz+max(baseY+23.-y,0.)*sun.xz/sun.y)/128.
         -vec2(64.,-64.)*(frameTimeCounter/3600.);
    float cloud=smoothstep(.48,.66,vesperCloudBody(q)+.24*rainStrength);
    return 1.-.82*cloud*smoothstep(.055,.30,sun.y)*(1.-smoothstep(baseY,baseY+46.,y));
#else
    return 1.;
#endif
}
