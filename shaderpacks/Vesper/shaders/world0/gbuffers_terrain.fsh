#version 330 compatibility
#include "/lib/options.glsl"
#ifdef VESPER_LOCAL_SHADOWS
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#define VESPER_GRID_ACTIVE
#endif
#endif
#include "/lib/shade.glsl"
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
/* RENDERTARGETS: 0,2 */
layout(location=0) out vec4 color;
layout(location=1) out vec4 film;
uniform int isEyeInWater;

#include "/lib/light.glsl"
#ifdef VESPER_GRID_ACTIVE
#include "/lib/grid.glsl"
#include "/lib/occlusion.glsl"
#endif
float filteredShadow(vec3 p,vec3 n) {
    vec3 coord=shadowCoord(p+n*(1.2*shadowDistance/float(shadowMapResolution)));
#ifdef VESPER_SOFT
    float soft=0.;
    for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++){
        float weight=float((2-abs(i))*(2-abs(j)));
        soft+=weight*litAt(coord+vec3(vec2(i,j)*1.22/float(shadowMapResolution),0),.00012);
    }
    return mix(soft/16.,1.,smoothstep(.78,1.,length(p)/shadowDistance));
#else
    vec2 d=vec2(.55,-.55)/float(shadowMapResolution);
    float lit=litAt(coord+vec3(d.xx,0),.00012)+litAt(coord+vec3(d.xy,0),.00012)
             +litAt(coord+vec3(d.yx,0),.00012)+litAt(coord+vec3(d.yy,0),.00012);
    return mix(.25*lit,1.0,smoothstep(.78,1.0,length(p)/shadowDistance));
#endif
}

void main(){
    vec4 tex=texture(gtexture,uv)*tint;
    if (tex.a<alphaTestRef) discard;
    vec3 n=normalize(norm);
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    float day=smoothstep(.015,.18,sun.y)*(1.0-.85*rainStrength);
    float visibility=1.;
#ifdef VESPER_GRID_ACTIVE
    if(lm.x>.04 && material!=10005 && (material<10000 || material>10004))
        visibility=lampVisibility(pos,n);
#endif
    vec2 lightingUV=vec2(mix(.03125,lm.x,visibility),lm.y);
    float direct=day*smoothstep(.42,.96,lm.y)*(1.0-.7*smoothstep(.5,.97,lightingUV.x));
    vec3 light=texture(lightmap,lightingUV).rgb;
    float lit=1.;
#ifdef VESPER_SHADOWS
    if(direct>.001) lit=filteredShadow(pos,n);
#endif
    float cosine=max(dot(n,sun),0.);
#ifdef VESPER_LIGHTING
    vec3 ambient=vec3(.64,.72,.84);
    vec3 beam=mix(vec3(1.,.55,.27),vec3(.78,.69,.54),smoothstep(0.,.52,sun.y));
    light*=mix(vec3(1.),ambient+beam*lit*cosine,direct);
    float night=(1.-smoothstep(-.15,.08,sun.y))*(1.-smoothstep(.08,.72,lightingUV.x));
    light*=mix(vec3(1.),vec3(.80,.92,1.08)*VESPER_NIGHT,night* smoothstep(.08,.8,lm.y));
#else
    light*=mix(vec3(1),vec3(.64,.69,.76)+vec3(.44,.37,.28)*lit*cosine,direct);
#endif
#ifdef VESPER_LEAVES
    if(material==10004){
        float back=pow(max(dot(normalize(pos),sun),0.),4.);
        light+=vec3(.47,.56,.19)*direct*(.25+.75*back)*(.38+.62*lit)*(1.-.7*cosine);
    }
#endif
#ifdef VESPER_HAND
    if(dot(pos,pos)<156.){
        vec3 lamp=max(handLamp(heldItemId,heldBlockLightValue,pos,n,1.),
                      handLamp(heldItemId2,heldBlockLightValue2,pos,n,-1.));
        light+=lamp*max(vec3(0),1.07-light);
    }
#endif
#ifdef VESPER_CAUSTICS
    // The first shadow caster must be water. This works on either side of the surface.
    if(day>.01 && lm.y>.08 && cosine>.0 && length(pos)<min(64.,shadowDistance*.78)){
        vec3 s=shadowCoord(pos+n*.04);
        if(all(lessThan(abs(s-.5),vec3(.499))) && texture(shadowcolor0,s.xy).g>.5 &&
           texture(shadowtex0,s.xy).r<s.z-.00002 && litAt(s,.0003)>.5){
            float fade=day*cosine*smoothstep(.05,.84,lm.y)*(1.-smoothstep(42.,64.,length(pos)));
            light+=vec3(.41,.58,.57)*fade*causticLace(pos+cameraPosition,sun);
        }
    }
#endif
    vec3 rgb=tex.rgb*light;
    film=vec4(0);
    if (biome_precipitation==1 && isEyeInWater==0 && wetness>.001 && n.y>.98 && lm.y>.88 && (material<10000 || material>10004)) {
        float wet=smoothstep(.88,.965,lm.y)*smoothstep(.0,.78,wetness);
        float meters=min(254.99,length(pos));
        film=vec4(wet,floor(meters)/255.0,fract(meters),1);
    }
    color=vec4(aerial(rgb,pos,sun),tex.a);
#if VESPER_DIAGNOSTIC == 1
    color.rgb=vec3(clamp((lm.x-.03125)/.9375,0.,1.));
#elif VESPER_DIAGNOSTIC == 2
    color.rgb=vec3(clamp((lm.y-.03125)/.9375,0.,1.));
#elif VESPER_DIAGNOSTIC == 3
    color.rgb=vec3(1.-visibility,visibility*.35,0.);
#endif
}
