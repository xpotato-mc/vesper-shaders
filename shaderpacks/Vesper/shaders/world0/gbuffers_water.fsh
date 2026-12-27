#version 330 compatibility
#include "/lib/water.glsl"

#include "/lib/options.glsl"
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
uniform float rainStrength;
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
    vec4 albedo = texture(gtexture, uv) * tint;
    if (albedo.a < 0.004) discard;
    vec3 light = texture(lightmap, lightUV).rgb;
    float distanceToEye = length(relativePos);
    result = vec4(albedo.rgb * light, albedo.a);
    if (material == 10000 && isEyeInWater == 1 && abs(worldNormal.y) > .8) {
        vec3 wave=vesperWave(cameraPosition.xz+relativePos.xz,frameTimeCounter);
        float cosI=clamp(dot(normalize(relativePos),wave),0.0,1.0);
        float internal=1.0-smoothstep(.63,.70,cosI);
        result.rgb=mix(vec3(.45,.87,.94),vec3(.045,.31,.36),internal)*light;
        result.a=mix(.12,.87,internal);
    }
    if (material == 10000 && isEyeInWater == 0 && worldNormal.y > 0.8) {
        vec2 screen = gl_FragCoord.xy / vec2(textureSize(depthtex1, 0));
        float depth = texture(depthtex1, screen).r;
        vec4 bottom = gbufferProjectionInverse * vec4(vec3(screen, depth) * 2.0 - 1.0, 1.0);
        float path = max(0.0, length(bottom.xyz) / max(abs(bottom.w), 0.00001) - distanceToEye);
        float absorption = 0.16 + 0.70 * (1.0 - exp(-0.18 * path));

        vec3 view = normalize(relativePos);
        vec3 sun = normalize(mat3(gbufferModelViewInverse) * sunPosition);
        vec3 wave = vesperWave(cameraPosition.xz + relativePos.xz, frameTimeCounter);
        vec3 normal = normalize(mix(wave, vec3(0.0, 1.0, 0.0), smoothstep(18.0, 72.0, distanceToEye)));
        float fresnel=.18;
#ifdef VESPER_FRESNEL
        fresnel = 0.045 + 0.91 * pow(1.0 - clamp(dot(-view, normal), 0.0, 1.0), 5.0);
#endif
        float reflection = fresnel * smoothstep(0.58, 0.97, lightUV.y);
        vec3 sky = vesperReflection(view, normal, sun, rainStrength);
#ifdef VESPER_WATER
        if(reflection>.025){
            vec3 p=(gbufferModelView*vec4(relativePos+vec3(0,.035,0),1.)).xyz;
            sky=waterTrace(p,mat3(gbufferModelView)*reflect(view,normal),sky);
        }
#else
        reflection=0.;
#endif
        vec3 body = mix(vec3(0.035, 0.35, 0.38), albedo.rgb, 0.45) * light;
        // Straight alpha blending transmits the scene behind the water only once.
        result.a = reflection + (1.0 - reflection) * absorption;
        result.rgb = (sky * reflection + body * (1.0 - reflection) * absorption) / result.a;
    }
    result.rgb = mix(result.rgb, fogColor, smoothstep(0.72 * far, far, distanceToEye));
}
