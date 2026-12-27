uniform int heldBlockLightValue, heldBlockLightValue2, heldItemId, heldItemId2;
uniform sampler2D shadowcolor0, shadowtex0;
vec3 handLamp(int id,int power,vec3 p,vec3 n,float side){
    float level=float(power);
    vec3 hue=vec3(1.,.72,.42);
    if(id==11001) level=max(level,14.);
    if(id==11002){level=max(level,10.); hue=vec3(.32,.82,1.);}
    if(id==11003){level=max(level,14.); hue=vec3(.78,.96,1.);}
    if(level<1.) return vec3(0.);
    vec3 d=(gbufferModelViewInverse*vec4(.32*side,-.27,-.38,1.)).xyz-p;
    float r=length(d);
    float wrap=.38+.62*max(dot(n,d/max(r,.001)),0.);
    return hue*wrap*(level/15.)*(1.-smoothstep(.35,1.,r/max(1.,level*.78)))/(1.+.073*r*r);
}
float causticLace(vec3 w,vec3 sun){
    vec2 q=(w.xz-.48*sun.xz*w.y)*3.5;
    float t=frameTimeCounter*.81;
    q+=.72*sin(q.yx*1.31+vec2(t,-t))+.29*cos(q*2.1-t);
    float a=sin(q.x+t)+sin(q.y-t)+.72*cos(dot(q,vec2(.79,1.17))+t);
    float b=sin(q.x*1.56-t)+cos(q.y*1.23+t);
    return exp2(-18.*a*a)+.48*exp2(-32.*b*b);
}
vec3 aerial(vec3 c,vec3 p,vec3 sun){
    float d=length(p);
    float endFog=smoothstep(.64,1.,d/far);
#ifdef VESPER_HAZE
    if(isEyeInWater==0){
        vec3 ray=p/max(d,.001);
        float day=smoothstep(-.15,.16,sun.y);
        float forward=pow(max(0.,dot(ray,sun)),8.)*(1.-rainStrength);
        float density=(.0023+.004*rainStrength)*exp2(-max(p.y,0.)*.015);
        float fog=1.-exp(-max(0.,d-4.)*density);
        vec3 haze=fogColor*mix(vec3(.77,.83,.96),vec3(1.),day)+vec3(.23,.16,.085)*forward*day;
        c=mix(c,haze,fog*smoothstep(.28,.87,lm.y));
    }
#endif
    return mix(c,fogColor,endFog);
}
