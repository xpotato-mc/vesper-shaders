// XYZ in camera-relative world space. Unbound uniforms have zero intensity.
uniform vec4 vesperFirefly0,vesperFirefly1,vesperFirefly2,vesperFirefly3,vesperFirefly4;
float fireflyRay(vec4 emitter,vec3 pos,vec3 ray){
    if(emitter.w<=.001)return 0.;
    vec3 delta=emitter.xyz-pos;
    float travel=dot(delta,ray);
    if(delta.y<=.01 || travel<=0. || travel>14.)return 0.;
    vec3 miss=delta-travel*ray;
    float radius=.039+.019*travel;
    float q=dot(miss,miss)/(radius*radius);
    if(q>8.)return 0.;
    // Only depth-test candidate highlights. Reject an opaque bank between the eye and the insect.
    vec4 clip=gbufferProjection*gbufferModelView*vec4(emitter.xyz,1.);
    if(clip.w<=0.)return 0.;
    vec3 ndc=clip.xyz/clip.w;
    if(all(lessThan(abs(ndc.xy),vec2(1.)))){
        float z=textureLod(depthtex1,ndc.xy*.5+.5,0.).r;
        if(z+.00025<ndc.z*.5+.5)return 0.;
    }
    return emitter.w*(exp2(-4.*q)+.19*exp2(-.86*q))/(1.+.068*travel*travel);
}
vec3 fireflyWater(vec3 pos,vec3 ray,float fresnel){
    float intensity=fireflyRay(vesperFirefly0,pos,ray)+fireflyRay(vesperFirefly1,pos,ray)
        +fireflyRay(vesperFirefly2,pos,ray)+fireflyRay(vesperFirefly3,pos,ray)+fireflyRay(vesperFirefly4,pos,ray);
    return vec3(.73,1.,.13)*intensity*(.24+.52*fresnel);
}
