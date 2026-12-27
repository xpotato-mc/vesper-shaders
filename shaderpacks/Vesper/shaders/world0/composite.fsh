#version 330 compatibility
#define VESPER_SHAFT_STEPS 6 // [0 4 6 10 16]
#include "/lib/shade.glsl"
uniform sampler2D colortex0, depthtex0;
uniform mat4 gbufferProjectionInverse, gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform float rainStrength;
uniform int isEyeInWater;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 color;
void main(){
    color=texture(colortex0,uv);
#if VESPER_SHAFT_STEPS > 0
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    if (isEyeInWater!=0 || sun.y<.025) return;
    float depth=texture(depthtex0,uv).r;
    vec4 eye=gbufferProjectionInverse*vec4(vec3(uv,depth)*2.0-1.0,1.0);
    vec3 ray=mat3(gbufferModelViewInverse)*normalize(eye.xyz);
    float distanceToEnd=min(length(eye.xyz)/max(eye.w,1.e-6),min(shadowDistance*.75,64.0));
    float phase=pow(max(dot(ray,sun),0.0),5.0);
    if (phase<.003 || distanceToEnd<.5) return;
    // Orthographic shadow projection lets us walk a ray with a single vector increment.
    vec3 start=shadowCoord(vec3(0));
    vec3 stride=(shadowCoord(ray*distanceToEnd)-start)/float(VESPER_SHAFT_STEPS);
    float jitter=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))));
    float sum=0.0;
    for(int i=0;i<VESPER_SHAFT_STEPS;i++) sum+=litAt(start+(float(i)+jitter)*stride,.00002);
    float energy=phase*(sum/float(VESPER_SHAFT_STEPS))*smoothstep(.025,.14,sun.y)
                 *(1.0-exp(-distanceToEnd*.048))*(1.0-rainStrength);
    color.rgb+=vec3(.122,.107,.078)*energy;
#endif
}
