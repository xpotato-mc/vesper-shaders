#version 330 compatibility
#define VESPER_SKY
#define VESPER_STAR_LAYERS 2 // [1 2 3 4]
#define VESPER_SKY_SAMPLES 2 // [1 2 4 8]

uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 fogColor;
uniform float rainStrength;
uniform float viewWidth;
uniform float viewHeight;
uniform int isEyeInWater;
uniform int worldDay;
uniform int worldTime;

/* RENDERTARGETS: 0 */
layout(location=0) out vec4 skyColor;

#include "/lib/sky.glsl"

void main() {
#ifdef VESPER_SKY
    vec2 ndc = 2.0 * gl_FragCoord.xy / vec2(viewWidth, viewHeight) - 1.0;
    vec4 eye = gbufferProjectionInverse * vec4(ndc, 0.0, 1.0);
    mat3 toWorld = mat3(gbufferModelViewInverse);
    vec3 ray = normalize(toWorld * eye.xyz);
    vec3 sun = normalize(toWorld * sunPosition);
    vec3 color = vesperSky(ray, sun, worldDay, worldTime, rainStrength);
    float visible = isEyeInWater == 0 ? smoothstep(-0.035, 0.025, ray.y) : 0.0;
    skyColor = vec4(mix(fogColor, color, visible), 1.0);
#else
    // The program is disabled in shaders.properties when another sky owns the pass.
    skyColor = vec4(fogColor, 1.0);
#endif
}
