#version 330 compatibility
uniform sampler2D gtexture;
in vec2 uv;
layout(location=0) out vec4 color;
void main() {
    color=texture(gtexture,uv);
    if (color.a<.15) discard;
}
