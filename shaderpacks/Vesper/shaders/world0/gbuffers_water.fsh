#version 330 compatibility
#include "/lib/water.glsl"

#include "/lib/options.glsl"
#define VESPER_STAR_LAYERS 2 // [1 2 3 4]
#define VESPER_SKY_SAMPLES 2 // [1 2 4 8]
#include "/lib/sky.glsl"
uniform float rainStrength;
uniform int worldDay, worldTime;
uniform float vesperImmersion;
vec3 nightGlints(vec3 ray,vec3 sun){
    float night=(1.-smoothstep(-.19,.02,sun.y))*smoothstep(.02,.14,ray.y);
    if(night<.001)return vec3(0.);
    vec3 moon=vesperMoon(sun,worldDay,worldTime);
    float radius=vesperMoonRadius*VESPER_MOON_SCALE;
    float dist=length(ray-moon);
    float phase=clamp(.5-.5*dot(moon,sun),0.,1.);
    float disc=1.-smoothstep(.72*radius,1.45*radius,dist);
    float sheen=exp2(-130.*dist*dist);
    vec3 stars=vesperStars(vesperToStars(sun)*ray,.0034);
    return night*(1.-rainStrength)*(stars*1.65+vec3(.64,.81,1.)*
           (3.8*disc+.32*sheen)*phase*smoothstep(.0,.09,moon.y));
}
uniform sampler2D colortex4;
uniform mat4 gbufferProjection,gbufferModelView;
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D depthtex1;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;

uniform int isEyeInWater;
uniform vec3 fogColor;
uniform float far;

in vec2 uv;
in vec2 lightUV;
in vec4 tint;
in vec3 relativePos;
in vec3 worldNormal;
flat in int material;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;

vec3 waterTrace(vec3 start,vec3 dir,vec3 env){
#ifdef VESPER_WATER_SSR
    if(any(notEqual(textureSize(colortex4,0),textureSize(depthtex1,0))))return env;
    float lo=0.;
    for(int i=1;i<=18;i++){
        float hi=.09*float(i*i)+.12*float(i);
        vec2 hit=vec2(0.);
        float error=100.;
        for(int j=0;j<5;j++){
            float t=j==0?hi:(hi+lo)*.5;
            vec3 p=start+t*dir;
            vec4 clip=gbufferProjection*vec4(p,1.);
            if(clip.w<=.01) return env;
            vec2 q=.5+.5*clip.xy/clip.w;
            if(any(greaterThan(abs(q-.5),vec2(.499)))) return env;
            vec4 b=gbufferProjectionInverse*vec4(2.*q-1.,textureLod(depthtex1,q,0.).r*2.-1.,1.);
            float delta=b.z/max(1e-6,b.w)-p.z;
            if(delta>0.){hi=t;hit=q;error=delta;}
            else {lo=t; if(j==0)break;}
        }
        if(error<100.){
            float edge=max(abs(hit.x-.5),abs(hit.y-.5));
            float weight=(1.-smoothstep(.40,.5,edge))*(1.-smoothstep(.12,.54,error));
            vec4 reflected=textureLod(colortex4,hit,0.);
            if(!(reflected.a<-.99) || any(isnan(reflected.rgb)) || any(isinf(reflected.rgb))) return env;
            return mix(env,reflected.rgb,weight);
        }
    }
#endif
    return env;
}
void main() {
    vec3 face=cross(dFdx(relativePos),dFdy(relativePos));
    vec3 light=texture(lightmap,lightUV).rgb;
    float d=length(relativePos);
    if(material!=10000){
        vec4 base=texture(gtexture,uv)*tint;
        if(base.a<.004) discard;
        result=vec4(base.rgb*light,base.a);
    }else{
        // The rasterized plane follows sloped streams and both sides of waterfalls.
        vec3 view=relativePos/max(d,.00001);
        vec3 n=normalize(dot(face,face)>1e-20 ? face : worldNormal);
        if(dot(n,view)>0.) n=-n;
        vec3 world=cameraPosition+relativePos;
        float side=1.-smoothstep(.20,.85,abs(n.y));
        vec3 top=vesperWave(world.xz,frameTimeCounter);
        vec2 wallUV=vec2(dot(world.xz,vec2(n.z,-n.x)),world.y+frameTimeCounter*1.32);
        vec3 wall=vesperWave(wallUV,frameTimeCounter*.28);
        vec3 tilt=mix(vec3(top.x,0.,top.z),
                      vec3(n.z*wall.x,wall.z,-n.x*wall.x)*1.35,side);
        vec3 normal=normalize(n+tilt*(1.-smoothstep(16.,68.,d)));
        float cosI=clamp(dot(-view,normal),0.,1.);
        vec2 screen=gl_FragCoord.xy/vec2(textureSize(depthtex1,0));
        float depth=textureLod(depthtex1,screen,0.).r;
        vec4 bottom=gbufferProjectionInverse*vec4(vec3(screen,depth)*2.-1.,1.);
        float path=max(0.,length(bottom.xyz)/max(abs(bottom.w),.00001)-d);
        float absorption=.065+.65*(1.-exp(-.103*path));
        vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
        vec3 ray=reflect(view,normal);
        float fresnel=.18;
#ifdef VESPER_FRESNEL
        fresnel=.045+.91*pow(1.-cosI,5.);
#endif
        float reflection=0.;
        vec3 sky=vec3(0.);
#ifdef VESPER_WATER
        float openSky=smoothstep(.58,.97,lightUV.y);
        reflection=fresnel*openSky;
        if(reflection>.001 && isEyeInWater==0){
            sky=vesperReflection(view,normal,sun,rainStrength)*smoothstep(-.28,.08,ray.y);
            sky+=nightGlints(ray,sun);
            vec3 p=(gbufferModelView*vec4(relativePos+n*.035,1.)).xyz;
            sky=waterTrace(p,mat3(gbufferModelView)*ray,sky);
        }
#endif
        // Biome tint only. No animated atlas color or alpha on any water face.
        vec3 body=mix(vec3(.064,.355,.51),tint.rgb,.24)*light;
        float inside=isEyeInWater==1 ? 1. : clamp(vesperImmersion,0.,1.);
        float internal=1.-smoothstep(.63,.70,cosI);
        float alpha=reflection+(1.-reflection)*absorption;
        vec3 premul=sky*reflection+body*(1.-reflection)*absorption;
        float innerAlpha=mix(.06,.76,internal);
        vec3 inner=mix(vec3(.22,.53,.67),vec3(.035,.24,.33),internal)*light;
        result.a=mix(alpha,innerAlpha,inside);
        result.rgb=mix(premul,inner*innerAlpha,inside)/max(result.a,.001);
    }
    result.rgb=mix(result.rgb,fogColor,smoothstep(.72*far,far,d));
}
