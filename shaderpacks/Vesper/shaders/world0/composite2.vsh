#version 330 compatibility
#include "/lib/options.glsl"
out vec2 uv;
flat out float solarExposure;
#if defined(VESPER_SKY) && defined(VESPER_LIGHTING)
#ifdef VESPER_BACKLIGHT
uniform mat4 gbufferProjection,gbufferModelViewInverse;
uniform sampler2D depthtex0,colortex0;
uniform float vesperImmersion;
uniform int isEyeInWater;
uniform vec3 sunPosition;
uniform float rainStrength;
float exposureAtSun(){
    vec3 eyeSun=normalize(sunPosition);
    float elevation=(mat3(gbufferModelViewInverse)*eyeSun).y;
    if(elevation<=0. || eyeSun.z>=-.001 || isEyeInWater!=0 || rainStrength>=.55)return 1.;
    vec4 clip=gbufferProjection*vec4(eyeSun,0.);
    vec2 center=.5+.5*clip.xy/max(clip.w,.0001);
    float border=max(abs(center.x-.5),abs(center.y-.5));
    if(border>=.5)return 1.;
    // Coherent samples at the same sky positions for the entire frame.
    // Occluded views do not dim just because the camera faces the sun.
    vec2 radius=.0033*vec2(gbufferProjection[0][0],gbufferProjection[1][1]);
    float signal=0.;
    for(int i=0;i<49;i++){
        vec2 q=clamp(center+radius*vec2(i%7-3,i/7-3),.001,.999);
        float open=step(.999999,textureLod(depthtex0,q,0.).r);
        vec3 scene=textureLod(colortex0,q,0.).rgb;
        signal+=open*smoothstep(.78,1.28,dot(scene,vec3(.25,.65,.10)));
    }
    float facing=1.-smoothstep(.08,.5,border);
    return 1.-.11*facing*(signal/49.)*smoothstep(0.,.12,elevation)*
           (1.-smoothstep(.0,.55,rainStrength))*(1.-clamp(vesperImmersion,0.,1.));
}
#endif
#endif

void main(){
    solarExposure=1.;
#if defined(VESPER_SKY) && defined(VESPER_LIGHTING)
#ifdef VESPER_BACKLIGHT
    solarExposure=exposureAtSun();
#endif
#endif
    uv=gl_MultiTexCoord0.xy;
    gl_Position=ftransform();
}
