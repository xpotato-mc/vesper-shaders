#version 330 compatibility
#define VESPER_SHAFT_STEPS 6 // [0 4 6 10 16]
#include "/lib/options.glsl"
#include "/lib/shade.glsl"
// Iris reads the symbolic format. The GLSL compiler also needs a declaration.
#ifndef RGBA16F
const int RGBA16F = 34842; // GL_RGBA16F
#endif
const int colortex0Format = RGBA16F;
uniform sampler2D colortex0, depthtex0;
uniform mat4 gbufferProjectionInverse, gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform float rainStrength;
uniform int isEyeInWater;
uniform float vesperImmersion;
uniform float frameTimeCounter;
uniform ivec2 eyeBrightnessSmooth;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 color;
void main(){
    color=texture(colortex0,uv);
#if VESPER_DIAGNOSTIC != 0
    return;
#endif
    float immersion=isEyeInWater<=1 ? clamp(vesperImmersion,0.,1.) : 0.;
    if(immersion>.001 || isEyeInWater==1){
        float z=texture(depthtex0,uv).r;
        vec4 p=gbufferProjectionInverse*vec4(vec3(uv,z)*2.0-1.0,1.0);
        float d=min(72.0,length(p.xyz)/max(p.w,.00001));
        vec3 dir=mat3(gbufferModelViewInverse)*normalize(p.xyz);
        vec3 lightDir=normalize(mat3(gbufferModelViewInverse)*sunPosition);
        float daylight=smoothstep(-.12,.25,lightDir.y)*(1.0-.58*rainStrength);
        float sky=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
        vec3 transmit=exp(-vec3(.107,.043,.029)*max(0.0,d-.6));
        float up=smoothstep(-.45,1.0,dir.y);
        vec3 haze=mix(vec3(.012,.105,.16),vec3(.12,.52,.61),up)*(.1+.9*daylight)*(.14+.86*sky);
        haze+=vec3(.15,.18,.16)*pow(max(dot(dir,lightDir),0.0),12.0)*daylight*sky;
        vec2 drift=sin(uv.yx*vec2(42,31)+frameTimeCounter*vec2(1.1,.85))*.0012*immersion;
        vec2 q=clamp(uv+drift*smoothstep(1.0,6.0,d),.001,.999);
        if(abs(texture(depthtex0,q).r-z)<.001) color.rgb=texture(colortex0,q).rgb;
        color.rgb=mix(color.rgb,mix(haze,color.rgb,transmit),immersion);
        if(isEyeInWater==1) return;
    }
#ifdef VESPER_SHAFTS
#if VESPER_SHAFT_STEPS > 0
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    if (isEyeInWater!=0 || sun.y<.025) return;
    float depth=texture(depthtex0,uv).r;
    vec4 eye=gbufferProjectionInverse*vec4(vec3(uv,depth)*2.0-1.0,1.0);
    vec3 ray=mat3(gbufferModelViewInverse)*normalize(eye.xyz);
    float distanceToEnd=min(length(eye.xyz)/max(eye.w,1.e-6),min(shadowDistance*.75,64.0));
    float phase=.105+.895*pow(max(dot(ray,sun),0.0),5.0);
    if (phase<.003 || distanceToEnd<.5) return;
    // Orthographic shadow projection lets us walk a ray with a single vector increment.
    vec3 start=shadowCoord(vec3(0));
    vec3 stride=(shadowCoord(ray*distanceToEnd)-start)/float(VESPER_SHAFT_STEPS);
    float jitter=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))));
    float sum=0.0;
    for(int i=0;i<VESPER_SHAFT_STEPS;i++) sum+=litAt(start+(float(i)+jitter)*stride,.00002);
    float energy=phase*(sum/float(VESPER_SHAFT_STEPS))*smoothstep(.025,.14,sun.y)
                 *(1.0-exp(-distanceToEnd*.048))*(1.0-rainStrength)*(1.-immersion);
    color.rgb+=vec3(.21,.188,.146)*energy;
#endif
#endif
}
