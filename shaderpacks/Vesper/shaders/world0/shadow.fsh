#version 330 compatibility
uniform sampler2D gtexture;
in vec2 uv;
flat in int isWater;
layout(location=0) out vec4 color;
void main() {
    color=texture(gtexture,uv);
    if (isWater==0 && color.a<.15) discard;
    color=vec4(0.,float(isWater),0.,1.);
}
