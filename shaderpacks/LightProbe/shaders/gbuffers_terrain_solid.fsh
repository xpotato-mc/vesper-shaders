#version 330 compatibility

#define PROBE_CHANNEL 0 // [0 1 2]

in vec2 probeLight;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 probeColor;

void main() {
#if PROBE_CHANNEL == 1
    vec3 channels = vec3(probeLight.x);
#elif PROBE_CHANNEL == 2
    vec3 channels = vec3(probeLight.y);
#else
    vec3 channels = vec3(probeLight.x, 0.0, probeLight.y);
#endif
    probeColor = vec4(channels, 1.0);
}
