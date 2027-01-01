#version 330 compatibility
#include "/lib/options.glsl"
#ifdef VESPER_LOCAL_SHADOWS
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#define VESPER_GRID_ACTIVE
#define VESPER_GRID_READ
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
#include "/lib/hydrolight.glsl"
uniform vec3 vesperAmbienceWind;
#ifdef VESPER_GRID_ACTIVE
#include "/lib/grid.glsl"
#include "/lib/occlusion.glsl"
#endif
#include "/lib/beam.glsl"
vec3 filteredShadow(vec3 p,vec3 n) {
    // Orthographic shadow projection: transform the plane normal by the
    // inverse transpose of the diagonal projection after the view rotation.
    vec3 normal=mat3(shadowModelView)*n;
    vec2 scale=shadowProjection[2][2]/vec2(shadowProjection[0][0],shadowProjection[1][1]);
    float nz=normal.z;
    vec2 slope=-normal.xy*scale/(abs(nz)<.05 ? (nz<0. ? -.05 : .05) : nz);
    vec3 coord=shadowCoord(p);
#ifdef VESPER_SOFT
    vec3 soft=vec3(0.);
    for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++){
        float weight=float((2-abs(i))*(2-abs(j)));
        soft+=weight*sunlightAt(coord,vec2(i,j)*1.22/float(shadowMapResolution),slope,.00012);
    }
    return soft/16.;
#else
    vec2 d=vec2(.55,-.55)/float(shadowMapResolution);
    vec3 lit=sunlightAt(coord,d.xx,slope,.00012)+sunlightAt(coord,d.xy,slope,.00012)
             +sunlightAt(coord,d.yx,slope,.00012)+sunlightAt(coord,d.yy,slope,.00012);
    return .25*lit;
#endif
}

void main(){
    vec4 tex=texture(gtexture,uv)*tint;
    if (tex.a<alphaTestRef) discard;
    vec3 n=normalize(norm);
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    float day=smoothstep(.015,.18,sun.y)*(1.0-.85*rainStrength);
    vec3 passRGB=vec3(1.), fire=vec3(0.);
    vec3 cold=vec3(0.);
    bool camp=material==10007 || material==10008;
#ifdef VESPER_GRID_ACTIVE
    if(!camp && lm.x>.04 && material!=10005 && (material<10011 || material>10013) && material!=10004){
        bool plant=material>=10001 && material<=10003;
        passRGB=lampFilter(pos,plant ? vec3(0,1,0) : n,(material==10006 || material==10009) && abs(n.y)<.1,material==10009,fire,cold);
    }
#endif
    float visibility=max(passRGB.r,max(passRGB.g,passRGB.b));
    vec2 lightingUV=vec2(mix(.03125,lm.x,visibility),lm.y);
    float direct=day*(1.0-.7*smoothstep(.5,.97,lightingUV.x));
    float skyWeight=smoothstep(.12,.96,lm.y);
    vec3 light=texture(lightmap,lm).rgb;
    vec3 skyOnly=texture(lightmap,vec2(.03125,lm.y)).rgb;
    // Replace only the transmitted block-light fraction. Preserve sky,
    // colored glass, opaque blockers and the contribution of warm lamps.
    vec3 localLight=max(light-skyOnly,vec3(0.));
    light-=localLight*(1.-passRGB);
    float peak=max(localLight.r,max(localLight.g,localLight.b));
    light+=cold*(vec3(.32,.82,1.)*peak-localLight);
    float cosine=max(dot(n,sun),0.);
    vec3 lit=vec3(skyWeight);
#ifdef VESPER_SHADOWS
    lit=vec3(0.);
    if(lm.y>.065 && direct>.001 && (cosine>.0 || material==10004)){
        vec3 q=shadowCoord(pos);
        if(length(pos)<shadowDistance && all(lessThan(abs(q-.5),vec3(.498)))){
            lit=filteredShadow(pos,n);
            if(any(greaterThan(lit,vec3(0.))))lit=lit*cloudLight(pos,sun)*smoothstep(.15,.55,lm.y);
            lit*=mix(1.,skyWeight,smoothstep(.76,1.,length(pos)/shadowDistance));
        }
    }else lit=vec3(0.);
#endif
#ifdef VESPER_LIGHTING
    vec3 ambient=vec3(.64,.72,.84);
    vec3 beam=mix(vec3(1.,.55,.27),vec3(.78,.69,.54),smoothstep(0.,.52,sun.y));
    // Sky light is diffuse. Direct illumination uses the same solar visibility as air.
    light-=skyOnly*(1.-ambient)*direct*skyWeight;
    light+=beam*lit*cosine*direct*max(skyOnly,vec3(.65));
    float night=(1.-smoothstep(-.15,.08,sun.y))*(1.-smoothstep(.08,.72,lightingUV.x));
    light*=mix(vec3(1.),vec3(.80,.92,1.08)*VESPER_NIGHT,night* smoothstep(.08,.8,lm.y));
#else
    light*=mix(vec3(1),vec3(.64,.69,.76),direct*skyWeight);
    light+=vec3(.44,.37,.28)*lit*cosine*direct;
#endif
#ifdef VESPER_LEAVES
    if(material==10004){
        float back=pow(max(dot(normalize(pos),sun),0.),4.);
        light+=vec3(.47,.56,.19)*direct*skyWeight*(.25+.75*back)*(.38+.62*lit)*(1.-.7*cosine);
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
        float depth=surfaceDepth(pos+n*.04);
        if(depth>0. && depth<24.){
            vec2 slope=bentSun(sun);
            vec2 source=pos.xz+cameraPosition.xz+slope*depth;
            float fade=day*cosine*smoothstep(.05,.84,lm.y)*(1.-smoothstep(23.,54.,length(pos)));
            fade*=cloudLight(pos,sun)*exp(-.108*depth*sqrt(1.+dot(slope,slope)))*(1.-smoothstep(16.,24.,depth));
            float focus=focusedWater(source,frameTimeCounter,depth,vesperAmbienceWind,rainStrength);
            light+=vec3(.41,.58,.57)*fade*focus;
        }
    }
#endif
    light+=fire*max(vec3(.14),1.12-light);
    if(camp){
        vec3 hue=material==10008 ? vec3(.31,.85,1.) : vec3(1.,.68,.32);
        float flame=smoothstep(.46,.91,max(tex.r,tex.b));
        light=max(light,mix(.59*hue,vec3(1.32,1.24,1.16),flame));
    }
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

