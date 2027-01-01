#version 330 compatibility
#include "/lib/glass.glsl"
uniform sampler2D gtexture;
in vec2 uv;
in float casterSky;
flat in int caster;
in vec3 bedTint;
/* RENDERTARGETS: 0,1 */
layout(location=1) out vec4 terrain;
const vec4 shadowcolor1ClearColor=vec4(0.,0.,0.,0.);
layout(location=0) out vec4 color;
void main(){
    // The translucent shadow_water pass leaves this attachment untouched.
    vec4 base=texture(gtexture,uv);
    terrain=vec4(base.rgb*bedTint,1.);
    if(stained(caster)){
        color=vec4(glassRGB[caster-10100],casterSky);
        return;
    }
    // Foliage, cutouts and unknown materials keep their alpha test.
    if(caster!=10000 && caster!=10014 && caster!=10006 && caster!=10009){
        if(base.a<.15)discard;
    }
    color=vec4(0.,(caster==10000 || caster==10014) ? 1. : 0.,0.,casterSky);
}
