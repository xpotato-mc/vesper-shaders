#version 330 compatibility
#include "/lib/glass.glsl"
uniform sampler2D gtexture;
in vec2 uv;
in float casterSky;
flat in int caster;
layout(location=0) out vec4 color;
void main(){
    if(stained(caster)){
        color=vec4(glassRGB[caster-10100],casterSky);
        return;
    }
    if(caster!=10000 && texture(gtexture,uv).a<.15)discard;
    color=vec4(0.,caster==10000 ? 1. : 0.,0.,casterSky);
}
