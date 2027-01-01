#version 330 compatibility
uniform sampler2D gtexture,lightmap;
uniform int isEyeInWater;
uniform float alphaTestRef;
in vec2 uv,lightUV;
in vec4 tint;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;
void main(){
    vec4 base=texture(gtexture,uv)*tint;
    if(base.a<max(.001,alphaTestRef))discard;
    // Vanilla underwater suspended motes use an opaque blue-grey tint.
    // The composite pass already provides fine suspended particles.
    if(isEyeInWater==1 && all(lessThan(abs(tint.rgb-vec3(.4,.4,.7)),vec3(.006))) && tint.a>.99)
        discard;
    result=vec4(base.rgb*texture(lightmap,lightUV).rgb,base.a);
}
