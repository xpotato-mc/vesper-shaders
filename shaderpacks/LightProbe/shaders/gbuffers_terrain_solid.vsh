#version 330 compatibility

out vec2 probeLight;

void main() {
    gl_Position = ftransform();
    // The sixteen light levels lie at texel centers, not at the map edges.
    vec2 lightUV = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    probeLight = clamp((16.0 * lightUV - 0.5) / 15.0, 0.0, 1.0);
}
