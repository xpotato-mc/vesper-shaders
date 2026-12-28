#version 430 compatibility
layout(local_size_x=8,local_size_y=8) in;
#include "/lib/options.glsl"
// Build once on load/resize. Only the periodic body is cached. Wind, detail,
// cloud lighting and weather continue to change at render time.
#if defined(VESPER_CLOUD_CACHE) && defined(IRIS_FEATURE_CUSTOM_IMAGES) && defined(IRIS_FEATURE_COMPUTE_SHADERS)
const ivec3 workGroups = ivec3(513,513,1);
layout(r16) writeonly uniform image2D vesperBodyMap;
float vesperCloudNoise(vec2 p) {
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    vec4 cells = mod(floor(p).xxyy + vec4(0, 1, 0, 1), 64.0);
    vec4 n = cells.xyxy + cells.zzww * 71.0;
    n = fract(n * 0.1031);
    n *= n + 33.33;
    n = fract(n * (n + n));
    return mix(mix(n.x, n.y, f.x), mix(n.z, n.w, f.x), f.y);
}

float vesperCloudBody(vec2 p) {
    return 0.57 * vesperCloudNoise(p) +
           0.26 * vesperCloudNoise(vec2(2*p.x-p.y, p.x+2*p.y) + 11.3) +
           0.17 * vesperCloudNoise(5.0*p + 7.7);
}


void main(){
    ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
    if(any(greaterThan(pixel,ivec2(4096))))return;
    vec2 p=vec2(pixel & ivec2(4095))*(64./4096.);
    imageStore(vesperBodyMap,pixel,vec4(vesperCloudBody(p)));
}
#else
const ivec3 workGroups = ivec3(1,1,1);
void main(){}
#endif
