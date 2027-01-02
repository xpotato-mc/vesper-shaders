#version 330 compatibility
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform int biome_precipitation;
uniform int heightLimit;
uniform int logicalHeightLimit;
float vesperBase() {
    return heightLimit==2048 && logicalHeightLimit==2048 ? 800.0 : 192.0;
}
float vesperRainAt(float y) {
    return 1.0-smoothstep(vesperBase(),vesperBase()+46.0,y);
}
uniform vec3 cameraPosition;
in float dropY;
in vec2 uv;
in vec2 lightUV;
in vec4 tint;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;

void main() {
    vec4 drop = texture(gtexture, uv);
    drop.a *= vesperRainAt(dropY) * vesperRainAt(cameraPosition.y);
    if (drop.a < 0.004) discard;
    // White flakes keep more opacity than blue streaks near a biome boundary.
    float neutral = 1.0 - smoothstep(0.025, 0.20, abs(drop.b - drop.r));
    float snow = biome_precipitation==2 ? 1.0 : 0.42 * neutral;
    vec3 rain = mix(vec3(0.76, 0.86, 0.92), drop.rgb, 0.14);
    vec3 color = mix(rain, drop.rgb, snow) * texture(lightmap, lightUV).rgb;
    result = vec4(color, drop.a * mix(0.29, 1.0, snow)) * tint;
}
