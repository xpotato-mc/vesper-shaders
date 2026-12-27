#version 330 compatibility
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform int biome_precipitation;
in vec2 uv;
in vec2 lightUV;
in vec4 tint;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;

void main() {
    vec4 drop = texture(gtexture, uv);
    if (drop.a < 0.004) discard;
    // White flakes keep more opacity than blue streaks near a biome boundary.
    float neutral = 1.0 - smoothstep(0.025, 0.20, abs(drop.b - drop.r));
    float snow = biome_precipitation==2 ? 1.0 : 0.42 * neutral;
    vec3 rain = mix(vec3(0.76, 0.86, 0.92), drop.rgb, 0.14);
    vec3 color = mix(rain, drop.rgb, snow) * texture(lightmap, lightUV).rgb;
    result = vec4(color, drop.a * mix(0.29, 1.0, snow)) * tint;
}
