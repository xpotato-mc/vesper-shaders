#version 330 compatibility
#include "/lib/shade.glsl"
#include "/lib/water.glsl"
uniform sampler2D gtexture, lightmap;
uniform vec3 cameraPosition, sunPosition, fogColor;
uniform mat4 gbufferModelViewInverse;
uniform float rainStrength, wetness, frameTimeCounter, far;
uniform int biome_precipitation;
uniform float alphaTestRef;
in vec2 uv, lm;
in vec4 tint;
in vec3 pos, norm;
flat in int material;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 color;

float filteredShadow(vec3 p,vec3 n) {
    vec3 coord=shadowCoord(p+n*(1.2*shadowDistance/float(shadowMapResolution)));
    vec2 d=vec2(.55,-.55)/float(shadowMapResolution);
    float lit=litAt(coord+vec3(d.xx,0),.00012)+litAt(coord+vec3(d.xy,0),.00012)
             +litAt(coord+vec3(d.yx,0),.00012)+litAt(coord+vec3(d.yy,0),.00012);
    return mix(.25*lit,1.0,smoothstep(.78,1.0,length(p)/shadowDistance));
}

void main(){
    vec4 tex=texture(gtexture,uv)*tint;
    if (tex.a<alphaTestRef) discard;
    vec3 n=normalize(norm);
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    float day=smoothstep(.015,.18,sun.y)*(1.0-.85*rainStrength);
    float direct=day*smoothstep(.42,.96,lm.y)*(1.0-.7*smoothstep(.5,.97,lm.x));
    vec3 rgb=tex.rgb*texture(lightmap,lm).rgb;
    if (direct>.001) {
        float light=filteredShadow(pos,n)*max(dot(n,sun),0.0);
        rgb*=mix(vec3(1),vec3(.64,.69,.76)+vec3(.44,.37,.28)*light,direct);
    }
    if (biome_precipitation==1 && wetness>.01 && n.y>.98 && lm.y>.90 && (material<10000 || material>10004)) {
        vec2 xz=pos.xz+cameraPosition.xz;
        float basin=sin(xz.x*1.6+sin(xz.y*1.8))+sin(xz.y*2.3+.7*xz.x)+.4*sin(dot(xz,vec2(3.8,-3.2)));
        float pool=smoothstep(1.85,2.2,basin+wetness*1.18)*smoothstep(.90,.965,lm.y)*wetness;
        vec3 wave=normalize(mix(n,vesperWave(xz,frameTimeCounter),.24));
        vec3 ray=normalize(pos);
        float edge=pow(1.0-clamp(dot(-ray,wave),0.0,1.0),4.0);
        rgb=mix(rgb*(1.0-.16*pool),vesperReflection(ray,wave,sun,rainStrength),pool*(.18+.54*edge));
    }
    color=vec4(mix(rgb,fogColor,smoothstep(.64,1.0,length(pos)/far)),tex.a);
}
