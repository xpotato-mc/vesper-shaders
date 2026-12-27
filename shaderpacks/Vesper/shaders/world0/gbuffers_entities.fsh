#version 330 compatibility
#include "/lib/options.glsl"
uniform sampler2D gtexture,lightmap;
uniform float alphaTestRef, far;
uniform int isEyeInWater,entityId;
uniform vec3 fogColor,sunPosition;
uniform vec4 entityColor;
uniform mat4 gbufferModelViewInverse;
in vec2 uv, lightUV;
in vec4 tint;
in vec3 entityNormal;
in float dist;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;
void main(){
    vec4 albedo=texture(gtexture,uv)*tint;
    if(albedo.a<alphaTestRef)discard;
    vec3 base=mix(albedo.rgb,entityColor.rgb,entityColor.a);
    vec3 lit=base*texture(lightmap,lightUV).rgb;
    // Submerged views receive distance absorption in composite. Avoid adding
    // the vanilla entity fog on top of the common water column.
    if(isEyeInWater==1 || entityId==12001){
        vec3 n=entityNormal*inversesqrt(max(dot(entityNormal,entityNormal),.00001));
        vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
        float diffuse=.70+.16*max(n.y,0.)+.12*max(dot(n,sun),0.)*max(sun.y,0.);
        float natural=1.-smoothstep(.66,.96,lightUV.x);
        vec3 shade=vec3(.85,.95,1.)*diffuse;
#ifdef VESPER_LIGHTING
        shade*=mix(VESPER_NIGHT,1.,smoothstep(-.15,.08,sun.y)*.85+.15);
#endif
        lit*=mix(vec3(1.),shade,natural);
    }
    if(isEyeInWater!=1){
        float fogEnd=isEyeInWater==0 ? far : (isEyeInWater==2 ? 3. : 2.);
        lit=mix(lit,fogColor,smoothstep(.64*fogEnd,fogEnd,dist));
    }
    result=vec4(lit,albedo.a);
}
