#ifndef VESPER_SUBMERGED
#define VESPER_SUBMERGED
#include "/lib/hydrolight.glsl"
// cloudLight is supplied by beam.glsl in the shaft pass.
// Trace only to the first visible surface. Shadow maps distinguish a sunlit
// water interface from a solid roof, stained glass, and dry surroundings.
vec3 submergedLight(vec3 eye,vec3 ray,float distanceToHit,vec3 sun,float sky){
    vec3 sum=vec3(0.);
#if defined(VESPER_SHADOWS) && defined(VESPER_SHAFTS) && VESPER_SHAFT_STEPS > 0
    float beam=smoothstep(.025,.24,sun.y)*(1.-rainStrength)*smoothstep(.05,.7,sky);
    float reach=min(26.,distanceToHit);
    if(beam<.001 || reach<.12)return sum;
    int count=min(8,max(3,VESPER_SHAFT_STEPS-2));
    float stride=reach/float(count);
    vec2 slope=bentSun(sun);
    float pathFactor=sqrt(1.+dot(slope,slope));
    float flux=0.;
    for(int i=0;i<count;i++){
        float travel=(float(i)+.5)*stride;
        vec3 pos=eye+ray*travel;
        float depth=surfaceDepth(pos);
        if(depth<=0. || depth>=30.)continue;
        vec2 source=pos.xz+cameraPosition.xz+slope*depth;
        vec3 phase=swellPhase(source,frameTimeCounter);
        float bands=.5+.5*sin(phase.z*2.2+1.7*sin(phase.x)+.83*sin(phase.y));
        flux+=bands*bands*exp(-.083*depth*pathFactor-.064*travel);
    }
    float facing=max(0.,dot(ray,normalize(vec3(slope.x,1.,slope.y))));
    float phase=.26+.74*pow(facing,6.);
    sum=vec3(.052,.126,.155)*phase*flux*stride*.25*beam*cloudLight(eye,sun);
#endif
    return sum;
}

// Three sets of moving world-space planes with sparse point centres.
// Each centre is clipped at the scene depth and softly fades at the eye.
float suspendedLayer(vec3 origin,vec3 dir,float limit,float t){
    float weight=smoothstep(.32,.80,abs(dir.z));
    if(weight<=0.)return 0.;
    float value=0.;
    float stepZ=sign(dir.z);
    float first=floor(origin.z)+step(.0,dir.z);
    for(int i=0;i<5;i++){
        float z=first+stepZ*float(i);
        float travel=(z-origin.z)/dir.z;
        if(travel>=limit || travel>=5.)break;
        vec2 p=origin.xy+dir.xy*travel;
        vec3 cell=vec3(floor(p),z);
        vec3 h=fract(cell*vec3(.1031,.1030,.0973));
        h+=dot(h,h.yzx+33.33);
        vec2 seed=fract((h.xx+h.yz)*h.zy);
        vec2 center=.16+.68*seed+.09*sin(t*vec2(.41,.58)+seed.yx*6.28);
        float r=.0026+.0015*travel;
        vec2 delta=fract(p)-center;
        float mote=1.-smoothstep(.0,r*r,dot(delta,delta));
        value+=mote*smoothstep(.24,.85,travel)*(1.-smoothstep(2.6,5.,travel))*smoothstep(0.,.12,limit-travel);
    }
    return weight*value;
}
float suspendedMatter(vec3 origin,vec3 dir,float limit,float t){
    vec3 p=origin+vec3(.2,.5,.8);
    return suspendedLayer(p,dir,limit,t)+suspendedLayer(p.yzx,dir.yzx,limit,t)+suspendedLayer(p.zxy,dir.zxy,limit,t);
}
#endif
