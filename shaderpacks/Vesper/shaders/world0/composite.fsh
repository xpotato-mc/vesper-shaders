#version 330 compatibility
#define VESPER_SHAFT_STEPS 6 // [0 4 6 10 16]
#include "/lib/options.glsl"
#if defined(GL_ARB_derivative_control) && VESPER_SHAFT_STEPS >= 10
#extension GL_ARB_derivative_control : enable
#define VESPER_SHAFT_PAIRS
#endif
#define VESPER_CAVE_STRENGTH 1.0 // [0.0 0.5 0.75 1.0 1.25 1.5 2.0]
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
uniform vec3 cameraPosition;
uniform sampler2D shadowtex0, shadowcolor0;
#include "/lib/beam.glsl"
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
        // Refraction belongs at the water interface, not across the whole scene.
        color.rgb=mix(color.rgb,mix(haze,color.rgb,transmit),immersion);
        if(isEyeInWater==1) return;
    }
#ifdef VESPER_SHAFTS
#if VESPER_SHAFT_STEPS > 0
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    if (isEyeInWater!=0 || sun.y<=.025 || rainStrength>=1. || immersion>=1.) return;
    float depth=texture(depthtex0,uv).r;
    vec4 eye=gbufferProjectionInverse*vec4(vec3(uv,depth)*2.0-1.0,1.0);
    vec3 ray=mat3(gbufferModelViewInverse)*normalize(eye.xyz);
    float hitDistance=length(eye.xyz)/max(eye.w,1.e-6);
    float distanceToEnd=min(hitDistance-.055,min(shadowDistance*.76,88.));
#ifndef VESPER_SHAFT_PAIRS
    if(distanceToEnd<.5)return;
#endif
    vec3 origin=gbufferModelViewInverse[3].xyz;
    vec3 start=shadowCoord(origin);
    vec3 finish=shadowCoord(origin+ray*distanceToEnd);
    // Short indoor rays need fewer samples. Long rays through shade resolve narrow gaps.
    float shade=1.-smoothstep(32.,200.,float(eyeBrightnessSmooth.y));
    // Only background pixels viewed from a sunlit location can relax
    // receiver checks. Foreground geometry and caves keep the original test.
    float openAir=step(.999999,depth)*smoothstep(.0,.065,ray.y)*smoothstep(200.,236.,float(eyeBrightnessSmooth.y));
    int budget=VESPER_SHAFT_STEPS+int(float(VESPER_SHAFT_STEPS*2)*shade);
    int count=min(budget,max(3,int(ceil(distanceToEnd*1.35))));
    float stepSize=distanceToEnd/float(count);
    vec3 stride=(finish-start)/float(count);
    float jitter=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))));
    int first=0, spacing=1;
#ifdef VESPER_SHAFT_PAIRS
    // Adjacent outdoor pixels divide one full set of strata. Only pair
    // matching depths and visibility classes. Keep all lanes alive until
    // the final derivative, even for rays shorter than half a block.
    float parity=mod(floor(gl_FragCoord.x),2.);
    float orientation=dFdxFine(parity);
    float side=(1.-2.*parity)*orientation;
    vec4 state=vec4(distanceToEnd,float(count),openAir,step(.999999,depth));
    vec4 diff=abs(dFdxFine(state));
    bool paired=shade==0. && abs(orientation)==1. && count>=6
                && diff.x<.04 && diff.y==0. && diff.z==0. && diff.w==0.
                && (count&1)==0;
    if(paired){
        first=int(parity);
        spacing=2;
    }
#endif
    vec3 sum=vec3(0.);
    float meanSquare=0.;
    if(openAir==1.){
        for(int i=first;i<count;i+=spacing){
            float t=float(i)+jitter;
            vec3 flux=openSkyFlux(start+t*stride)*cloudLight(origin+ray*(t*stepSize),sun);
            sum+=flux;
            float luma=dot(flux,vec3(.21,.72,.07));
            meanSquare+=luma*luma;
        }
    }else for(int i=first;i<count;i+=spacing){
        float t=float(i)+jitter;
        vec3 q=start+t*stride;
        vec3 flux=solarFlux(q,shade,openAir);
        if(!any(greaterThan(flux,vec3(0.))))continue;
        flux*=cloudLight(origin+ray*(t*stepSize),sun);
        sum+=flux;
        float luma=dot(flux,vec3(.21,.72,.07));
        meanSquare+=luma*luma;
    }
#ifdef VESPER_SHAFT_PAIRS
    vec4 moments=vec4(sum,meanSquare);
    vec4 pairSum=2.*moments+side*dFdxFine(moments);
    if(distanceToEnd<.5)return;
    if(paired){
        sum=pairSum.rgb;
        meanSquare=pairSum.a;
    }
#endif
    float mean=dot(sum,vec3(.21,.72,.07))/float(count);
    if(mean<.00001)return;
    float contrast=clamp(4.*(meanSquare/float(count)-mean*mean),0.,1.);
    float phase=.21+.79*pow(max(dot(ray,sun),0.),5.);
    float day=smoothstep(.025,.14,sun.y)*(1.-rainStrength)*(1.-immersion);
    vec3 tint=mix(vec3(.47,.30,.16),vec3(.32,.31,.29),smoothstep(.05,.42,sun.y));
    float alignment=length(ray-sun);
    phase*=mix(1.,.18+.40*smoothstep(.025,.35,alignment),openAir);
    color.rgb+=tint*phase*(sum/float(count))*(1.-exp(-distanceToEnd*.048))
               *day*(1.15+.85*contrast);
    // The camera light level only adjusts scattering strength, never the path.
    float lengthLit=mean*distanceToEnd;
    vec3 hue=sum/max(.0001,max(sum.r,max(sum.g,sum.b)));
    color.rgb+=hue*tint*(.77*VESPER_CAVE_STRENGTH*shade*day)
               *(1.-exp(-.205*lengthLit))*(1.-smoothstep(.38,.93,mean));
#endif
#endif
}
