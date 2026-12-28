const int shadowMapResolution = 2048; // [1024 2048 4096]
// 96 cells, snapped every 8 blocks: max reach 52 plus a 4-block margin.
#ifdef VESPER_FAR_CULLING
#ifdef IRIS_FEATURE_REVERSED_CULLING
const float voxelDistance = 56.0;
#endif
#endif
const float shadowDistance = 96.0; // [64.0 96.0 128.0 160.0]
uniform mat4 shadowProjection;
uniform mat4 shadowModelView;
uniform sampler2D shadowtex1;

vec3 shadowCoord(vec3 pos) {
    vec4 clip=shadowProjection*(shadowModelView*vec4(pos,1.0));
    return .5+.5*clip.xyz/clip.w;
}
float litAt(vec3 uv,float bias) {
    if (any(greaterThan(abs(uv-.5),vec3(.499)))) return 1.0;
    return step(uv.z-bias,texture(shadowtex1,uv.xy).r);
}
