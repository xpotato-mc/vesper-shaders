#version 330 compatibility
#include "/lib/options.glsl"
uniform sampler2D colortex0;
#include "/lib/heat.glsl"
#include "/lib/inversion.glsl"
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 color;
flat in float solarExposure;
vec3 bright(vec2 q){
    vec3 v=textureLod(colortex0,clamp(q,.001,.999),0.).rgb;
    return v*smoothstep(.78,1.06,dot(v,vec3(.27,.62,.11)));
}
void main(){
#if VESPER_DIAGNOSTIC != 0
    color=texture(colortex0,uv);
    return;
#endif
    vec2 sourceUV=heatCoord(uv);
    color=textureLod(colortex0,sourceUV,0.);
    vec3 c=inversionSky(max(color.rgb,vec3(0.)),sourceUV);
#ifdef VESPER_BLOOM
    vec2 size=vec2(textureSize(colortex0,0));
    vec2 texel=vec2(size.y/1080.)/size;
    vec2 dir=vec2(1.,0.);
    vec3 halo=vec3(0.);
    for(int i=0;i<8;i++){
        halo+=bright(sourceUV+dir*texel*2.4)*.64+bright(sourceUV+dir*texel*7.)*.36;
        dir=mat2(.707107,.707107,-.707107,.707107)*dir;
    }
    c+=halo*(.17/8.);
#endif
    c*=solarExposure;
#ifdef VESPER_TONE
    // Vesper's inputs are display RGB. Roll off highlights in luminance space.
    float y=dot(c,vec3(.2126,.7152,.0722));
    float l=y*y;
    float mapped=l*(1.16+.48*l)/(1.+.94*l);
    c*=sqrt(max(mapped,0.)/max(l,.000001));
    float peak=max(c.r,max(c.g,c.b));
    if(peak>.81)c*=(.81+.19*(1.-exp(-5.26316*(peak-.81))))/peak;
#endif
    color.rgb=c;
}
