#ifndef VESPER_WATER_GLSL
#define VESPER_WATER_GLSL

// Three crossing wave trains. Only normals move, keeping water against shorelines.
vec3 vesperWaveBands(vec2 worldXZ, float time, vec3 gain) {
    vec3 phase = vec3(dot(worldXZ, vec2(1.47, 0.73)),
                      dot(worldXZ, vec2(-2.25, 3.14)),
                      dot(worldXZ, vec2(5.36, 4.71))) - time * vec3(1.52, 2.43, 3.39);
    vec3 slope = cos(phase)*gain;
    vec2 tilt = vec2(dot(slope, vec3(0.034, -0.017, 0.012)),
                     dot(slope, vec3(0.017,  0.024, 0.011)));
    return normalize(vec3(-tilt.x, 1.0, -tilt.y));
}

vec3 vesperWave(vec2 worldXZ, float time) {
    return vesperWaveBands(worldXZ,time,vec3(1.));
}

// A grazing pixel can span a substantial fraction of a wavelength.
// Suppress the short trains first, before they steer the reflection ray.
// Use the geometric incidence so the waves do not modulate their own gain.
vec3 vesperSurfaceWave(vec2 xz, float time, float incidence, float footprint) {
    vec3 gain = mix(vec3(.24,.07,.02),vec3(1.),
                    smoothstep(vec3(.015,.045,.075),vec3(.24,.32,.40),vec3(incidence)));
    vec3 phaseSpan = footprint*vec3(1.642,3.863,7.136);
    gain *= 1.-smoothstep(vec3(.65),vec3(3.14),phaseSpan);
    return vesperWaveBands(xz,time,gain);
}

// Approximate distant sky radiance. Surface materials supply their own Fresnel weight.
vec3 vesperReflection(vec3 eyeToSurface, vec3 normal, vec3 sun, float rain) {
    vec3 ray = reflect(eyeToSurface, normal);
    float day = smoothstep(-0.15, 0.13, sun.y);
    float sunset = exp2(-52.0 * sun.y * sun.y);
    float alignment = clamp(dot(ray, sun), 0.0, 1.0);
    float horizon = pow(1.0 - clamp(ray.y, 0.0, 1.0), 3.0);
    vec3 sky = mix(vec3(0.19, 0.46, 0.77), vec3(0.77, 0.86, 0.93), horizon);
    sky = mix(vec3(0.018, 0.037, 0.083), sky, day);
    sky += vec3(0.57, 0.26, 0.10) * sunset * alignment * horizon;
    sky = mix(sky, vec3(0.46, 0.51, 0.58) * (0.13 + 0.87 * day), rain);
    float disk = 2.6 * pow(alignment, 950.0) + 0.42 * pow(alignment, 48.0);
    vec3 sunlight = mix(vec3(1.0, 0.54, 0.25), vec3(1.0, 0.98, 0.91), smoothstep(0.0, 0.4, sun.y));
    return sky + sunlight * disk * smoothstep(0.0, 0.06, sun.y) * (1.0 - rain);
}
#endif
