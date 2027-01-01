#define VESPER_SHAFT_STEPS 6 // [0 4 6 10 16]
#include "/lib/options.glsl"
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
#include "/lib/immersion.glsl"
#include "/lib/hydrolight.glsl"
#include "/lib/submerged.glsl"
in vec2 uv;

#ifdef VESPER_SHAFT_PREFILTER
const int colortex5Format = RGBA16F;
#else
uniform sampler2D colortex5;
// Reject neighbours on the far side of a foreground edge. If no matching
// footprint remains, the caller traces the original full-resolution ray.
bool waterField(vec2 coord,float reach,out vec3 flux){
    ivec2 size=textureSize(colortex5,0);
    vec2 p=coord*vec2(size)-.5;
    ivec2 base=ivec2(floor(p));
    vec2 f=fract(p);
    vec3 sum=vec3(0.);
    float total=0.;
    float tolerance=clamp(.018*reach,.045,.22);
    for(int y=0;y<2;y++)for(int x=0;x<2;x++){
        ivec2 cell=clamp(base+ivec2(x,y),ivec2(0),size-1);
        vec4 tap=texelFetch(colortex5,cell,0);
        vec2 w=mix(1.-f,f,vec2(x,y));
        float weight=w.x*w.y*(1.-smoothstep(.012,tolerance,abs(tap.a-reach)));
        sum+=tap.rgb*weight;
        total+=weight;
    }
    flux=sum/max(total,.001);
    return total>.10;
}
#endif
layout(location=0) out vec4 color;

void main(){
#ifdef VESPER_SHAFT_PREFILTER
    color=vec4(0.);
#else
    color=texture(colortex0,uv);
#endif
#if VESPER_DIAGNOSTIC != 0
    return;
#endif
    float immersion=isEyeInWater<=1 ? clamp(vesperImmersion,0.,1.) : 0.;
#ifdef VESPER_SHAFT_PREFILTER
#if defined(VESPER_SUBRAYS) && defined(VESPER_SHAFTS) && defined(VESPER_SHADOWS) && VESPER_SHAFT_STEPS >= 6
    // Reuse the otherwise idle half-size shaft field while submerged.
    // Store ray length, not view Z, so grazing samples remain comparable.
    if(isEyeInWater==1){
        vec3 sunDir=normalize(mat3(gbufferModelViewInverse)*sunPosition);
        float sky=clamp(float(eyeBrightnessSmooth.y)/240.,0.,1.);
        float z=textureLod(depthtex0,uv,0.).r;
        vec4 p=gbufferProjectionInverse*vec4(vec3(uv,z)*2.-1.,1.);
        float reach=min(26.,length(p.xyz)/max(p.w,.00001));
        vec3 dir=mat3(gbufferModelViewInverse)*normalize(p.xyz);
        color=vec4(submergedLight(gbufferModelViewInverse[3].xyz,dir,reach,sunDir,sky),reach);
        return;
    }
#endif
#else
    if(immersion>.001 || isEyeInWater==1){
        float z=texture(depthtex0,uv).r;
        vec4 p=gbufferProjectionInverse*vec4(vec3(uv,z)*2.0-1.0,1.0);
        float d=min(72.0,length(p.xyz)/max(p.w,.00001));
        vec3 dir=mat3(gbufferModelViewInverse)*normalize(p.xyz);
        vec3 lightDir=normalize(mat3(gbufferModelViewInverse)*sunPosition);
        float daylight=smoothstep(-.12,.25,lightDir.y)*(1.0-.58*rainStrength);
        float sky=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
        float up=smoothstep(-.45,1.0,dir.y);
        color.rgb=immersedScene(color.rgb,d,up,dot(dir,lightDir),daylight,sky,immersion);
        if(isEyeInWater==1){
            vec3 eye=gbufferModelViewInverse[3].xyz;
#ifdef VESPER_WATER_DEPTH
            float depth=surfaceDepth(eye);
            if(depth>0.)color.rgb*=depthTint(depth,immersion);
#endif
#ifdef VESPER_SUBRAYS
#if defined(VESPER_SHAFTS) && defined(VESPER_SHADOWS) && VESPER_SHAFT_STEPS >= 6
            if(lightDir.y>.025 && sky>.05 && rainStrength<1. && d>.12){
                vec3 flux;
                if(!waterField(uv,min(26.,d),flux))
                    flux=submergedLight(eye,dir,d,lightDir,sky);
                color.rgb+=immersion*flux;
            }
#else
            color.rgb+=immersion*submergedLight(eye,dir,d,lightDir,sky);
#endif
#endif
#ifdef VESPER_MOTES
            float light=max(daylight*sky,float(eyeBrightnessSmooth.x)/300.);
            if(light>.025 && d>.25)
                color.rgb+=vec3(.25,.36,.38)*immersion*light*suspendedMatter(cameraPosition+eye,dir,d,frameTimeCounter);
#endif
            return;
        }
    }
#endif
#ifdef VESPER_SHAFTS
#if VESPER_SHAFT_STEPS > 0
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    if (isEyeInWater!=0 || sun.y<=.025 || rainStrength>=1. || immersion>=1.) return;
    // Use the same receiver checks in shade. Keep immersion transitions at native resolution.
    bool useField=VESPER_SHAFT_STEPS>=10 && immersion<=.001;
#ifdef VESPER_SHAFT_PREFILTER
    if(!useField)return;
#endif
    float depth=texture(depthtex0,uv).r;
    vec4 eye=gbufferProjectionInverse*vec4(vec3(uv,depth)*2.0-1.0,1.0);
    vec3 ray=mat3(gbufferModelViewInverse)*normalize(eye.xyz);
    float hitDistance=length(eye.xyz)/max(eye.w,1.e-6);
    float distanceToEnd=min(hitDistance-.055,min(shadowDistance*.76,88.));
    if(distanceToEnd<.5)return;
    // Signed distance keeps sky and geometry disjoint even past the march cap.
    float key=depth>=.999999 ? -distanceToEnd : hitDistance;
#ifdef VESPER_SHAFT_PREFILTER
    color.a=key;
#else
    if(useField){
        ivec2 size=textureSize(colortex5,0);
        vec2 at=uv*vec2(size)-.5;
        ivec2 base=ivec2(floor(at));
        vec2 f=fract(at);
        // Widen only the sky reconstruction. Keep depth and sky rejection
        // unchanged so that sky light cannot bleed across foliage.
        if(key<0.)f+=1.25*f*(1.-f)*(.5-f);
        vec3 light=vec3(0.);
        float total=0.;
        for(int y=0;y<=1;y++)for(int x=0;x<=1;x++){
            ivec2 q=clamp(base+ivec2(x,y),ivec2(0),size-1);
            vec4 tap=texelFetch(colortex5,q,0);
            vec2 w=mix(1.-f,f,vec2(x,y));
            // For steep slopes allow a nearer ray, never extend a ray behind a wall.
            float gap=key-tap.a;
            float tolerance=clamp(.018*distanceToEnd,.16,1.25);
            float weight=w.x*w.y*(1.-smoothstep(.06,gap>0. ? tolerance : .16,abs(gap)));
            if(tap.a*key<=0.)weight=0.;
            total+=weight;
            light+=weight*tap.rgb;
        }
        // At silhouettes with no matching sample, trace the original ray.
        if(total>.01){
            color.rgb+=light/total;
            return;
        }
    }
#endif
    vec3 origin=gbufferModelViewInverse[3].xyz;
    vec3 start=shadowCoord(origin);
    vec3 finish=shadowCoord(origin+ray*distanceToEnd);
    // Short indoor rays need fewer samples. Long rays through shade resolve narrow gaps.
    float shade=1.-smoothstep(32.,200.,float(eyeBrightnessSmooth.y));
    // Only background pixels viewed from a sunlit location can relax
    // receiver checks. Foreground geometry and caves keep the original test.
    float openAir=step(.999999,depth)*smoothstep(.0,.065,ray.y)*smoothstep(200.,236.,float(eyeBrightnessSmooth.y));
    // The camera may be outdoors while the receiver is inside a cave.
    float support=max(shade,depth<.999999 ? 1. : 0.);
    int budget=VESPER_SHAFT_STEPS+int(float(VESPER_SHAFT_STEPS*2)*shade);
    int count=min(budget,max(3,int(ceil(distanceToEnd*1.35))));
    float stepSize=distanceToEnd/float(count);
    vec3 stride=(finish-start)/float(count);
    float jitter=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))));
    vec3 sum=vec3(0.);
    float meanSquare=0.;
    if(openAir==1.){
        for(int i=0;i<count;i++){
            float t=float(i)+jitter;
            vec3 flux=openSkyFlux(start+t*stride)*cloudLight(origin+ray*(t*stepSize),sun);
            sum+=flux;
            float luma=dot(flux,vec3(.21,.72,.07));
            meanSquare+=luma*luma;
        }
    }else for(int i=0;i<count;i++){
        float t=float(i)+jitter;
        vec3 q=start+t*stride;
        // Occlude each segment in light space. A displaced screen-depth
        // lookup would project an unrelated silhouette onto the entire ray.
        vec3 flux=solarFlux(q,support,openAir);
        if(!any(greaterThan(flux,vec3(0.))))continue;
        flux*=cloudLight(origin+ray*(t*stepSize),sun);
        sum+=flux;
        float luma=dot(flux,vec3(.21,.72,.07));
        meanSquare+=luma*luma;
    }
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
