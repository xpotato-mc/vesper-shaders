#version 330 compatibility
#include "/lib/water.glsl"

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

void main() {
    vec4 albedo = texture(gtexture, uv) * tint;
    if (albedo.a < 0.004) discard;
    vec3 light = texture(lightmap, lightUV).rgb;
    float distanceToEye = length(relativePos);
    result = vec4(albedo.rgb * light, albedo.a);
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
        float fresnel = 0.045 + 0.91 * pow(1.0 - clamp(dot(-view, normal), 0.0, 1.0), 5.0);
        float reflection = fresnel * smoothstep(0.58, 0.97, lightUV.y);
        vec3 sky = vesperReflection(view, normal, sun, rainStrength);
        vec3 body = mix(vec3(0.035, 0.35, 0.38), albedo.rgb, 0.45) * light;
        // Straight alpha blending transmits the scene behind the water only once.
        result.a = reflection + (1.0 - reflection) * absorption;
        result.rgb = (sky * reflection + body * (1.0 - reflection) * absorption) / result.a;
    }
    result.rgb = mix(result.rgb, fogColor, smoothstep(0.72 * far, far, distanceToEye));
}
