// Use ambient sky access rather than absolute sea level. Both high mountain
// lakes and ocean shallows can be sunlit. Do not brighten caves or night.
vec3 immersedScene(vec3 scene,float d,float up,float towardSun,float daylight,float sky,float immersion){
    float access=smoothstep(.32,.94,sky)*daylight;
    vec3 extinction=mix(vec3(.107,.043,.029),vec3(.069,.028,.020),access);
    vec3 transmit=exp(-extinction*max(0.,d-.6));
    vec3 haze=mix(vec3(.012,.105,.16),vec3(.12,.52,.61),up)*(.1+.9*daylight)*(.14+.86*sky);
    haze+=vec3(.15,.18,.16)*pow(max(towardSun,0.),12.)*daylight*sky;
    haze+=vec3(.046,.115,.118)*access*(1.-.65*up);
    vec3 wet=mix(haze,scene,transmit);
    // A small midtone lift preserves highlights and fades in deep water.
    wet+=.13*access*wet*(1.-clamp(wet,0.,1.))*(1.-smoothstep(5.,32.,d));
    return mix(scene,wet,clamp(immersion,0.,1.));
}

// Attenuate reds preferentially only below the shallow entry zone.
vec3 depthTint(float depth,float immersion){
    float deep=smoothstep(2.,27.,depth);
    return mix(vec3(1.),vec3(.40,.77,.98),deep*immersion);
}
