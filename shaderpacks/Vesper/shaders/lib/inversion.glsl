// Broken inversion layer. The upper deck remains the precipitation source.
#define VESPER_CLOUD_PROJECTION
#include "/lib/clouds.glsl"
uniform vec3 cameraPosition, sunPosition;
uniform float rainStrength;

vec2 inversionSegment(float y, float dy, float limit) {
    if(abs(dy)<.00001) return vec2(0.,y>272. && y<344. ? limit : 0.);
    vec2 t=(vec2(272.,344.)-y)/dy;
    return clamp(vec2(min(t.x,t.y),max(t.x,t.y)),0.,limit);
}

vec3 inversionSky(vec3 scene, vec2 coord) {
#if defined(VESPER_SKY) && VESPER_CLOUD_STEPS > 0
    if(vesperBase()<700. || isEyeInWater!=0)return scene;
    vec3 delta=mat3(gbufferModelViewInverse)*heatViewPoint(coord);
    float dist=max(length(delta),.001);
    vec3 ray=delta/dist;
    float limit=textureLod(depthtex0,coord,0.).r>=1. ? 1600. : min(dist,1600.);
    vec2 span=inversionSegment(cameraPosition.y,ray.y,limit);
    if(span.y<=span.x)return scene;
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    float day=smoothstep(-.14,.22,sun.y);
    vec3 tint=mix(vec3(.065,.086,.14),vec3(.89,.935,1.),day);
    tint+=vec3(.28,.085,-.12)*exp2(-70.*sun.y*sun.y)*(.5+.5*dot(ray,sun));
    tint*=1.-.34*rainStrength;
    vec2 origin=mod(cameraPosition.xz,8192.)/128.-vec2(64.,-64.)*(frameTimeCounter/3600.);
    const int count=min(8,VESPER_CLOUD_STEPS+2);
    float stride=(span.y-span.x)/float(count);
    float trans=1.;
    vec3 light=vec3(0.);
    for(int i=0;i<count;i++){
        float t=span.x+(float(i)+.5)*stride;
        vec2 p=origin+ray.xz*(t/128.);
        float h=(cameraPosition.y+ray.y*t-272.)/72.;
        float body=vesperCloudBody(p);
        float edge=body+.11*rainStrength+.08*(vesperCloudNoise(6.*p+h)-.5);
        float density=smoothstep(.29,.55,edge-.68*(h-.45)*(h-.45));
        density*=smoothstep(0.,.14,h)*(1.-smoothstep(.81,1.,h));
        density*=1.-smoothstep(850.,1600.,t);
        float alpha=1.-exp2(-min(stride,42.)*.109*density);
        float shade=.59+.51*h+.24*(body-.5);
        light+=trans*alpha*tint*shade;
        trans*=1.-alpha;
        if(trans<.015)break;
    }
    return scene*trans+light;
#else
    return scene;
#endif
}