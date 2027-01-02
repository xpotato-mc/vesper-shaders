#version 330 compatibility
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
#extension GL_ARB_shader_image_load_store : require
#endif
#include "/lib/water.glsl"

#include "/lib/options.glsl"
#define VESPER_STAR_LAYERS 2 // [1 2 3 4]
#define VESPER_SKY_SAMPLES 2 // [1 2 4 8]
#define VESPER_WATER_RAY
#include "/lib/sky.glsl"
uniform float rainStrength;
uniform vec3 vesperAmbienceWind;
uniform int worldDay, worldTime;
uniform float vesperImmersion;
#include "/lib/clouds.glsl"
uniform sampler2D colortex4;
#include "/lib/shade.glsl"
uniform sampler2D shadowcolor1;
uniform mat4 gbufferProjection,gbufferModelView;
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D depthtex1;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;

uniform int isEyeInWater;
uniform vec3 fogColor;
uniform float far;
#if defined(IRIS_FEATURE_CUSTOM_IMAGES) && defined(VESPER_LOCAL_SHADOWS) && defined(VESPER_BED)
#define VESPER_NEAR_SHORE
#include "/lib/shore.glsl"
#endif

in vec2 uv;
in vec2 lightUV;
in vec4 tint;
in vec3 relativePos;
in vec3 restPos;
in float impact;
flat in float fallTop;
in vec3 worldNormal;
flat in int material;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;

// Use the same phase, eclipse and cloud slab as the visible sky.
vec3 waterSky(vec3 ray,vec3 sun,vec3 surface,float glitter){
#ifdef VESPER_SKY
    float visibility=solarVisibility(ray,sun,(rainStrength*vesperRainAt(surface.y)));
    if(visibility<=0.)return fogColor;
    vec3 moon=vesperMoon(sun,worldDay,worldTime);
    vec3 c=vesperSkyTimed(ray,sun,moon,vesperToStars(sun),(rainStrength*vesperRainAt(surface.y)),worldDay,worldTime);
#ifdef VESPER_GLITTER
    c+=glitter*vesperGlitter(ray,sun,(rainStrength*vesperRainAt(surface.y)),vesperSolarCoverage(sun,moon))
       *solarTransmission(sun.y)*(1.-smoothstep(.0,.55,(rainStrength*vesperRainAt(surface.y))));
#endif
#if VESPER_CLOUD_STEPS > 0
    c=vesperClouds(c,ray,sun,vesperSolarCoverage(sun,moon),surface,frameTimeCounter,rainStrength);
#endif
#ifdef VESPER_LIGHTING
    c*=mix(VESPER_NIGHT,1.,max(smoothstep(-.16,.08,sun.y),smoothstep(.18,.65,max(c.b,c.r))));
#endif
    return mix(fogColor,c,visibility);
#else
    return fogColor;
#endif
}
// Low-pass the reflected scene only. Keep sky emission, transmission
// and the SSR validity marker out of the colour filter.
vec3 waterScene(vec2 hit, vec3 center, float distanceToHit, float ripple){
    float blur = clamp(.25+.54*smoothstep(3.,36.,distanceToHit)+.25*ripple,0.,1.);
    vec2 size = vec2(textureSize(colortex4,0));
    // A rotated footprint avoids resampling the same checkerboard parity.
    vec2 u=vec2(1.,.5)/size, v=vec2(-.5,1.)/size;
    vec4 a=textureLod(colortex4,hit+u,0.);
    vec4 b=textureLod(colortex4,hit-u,0.);
    vec4 c=textureLod(colortex4,hit+v,0.);
    vec4 d=textureLod(colortex4,hit-v,0.);
    vec3 mean=(a.rgb+b.rgb+c.rgb+d.rgb)*.25;
    if(max(max(a.a,b.a),max(c.a,d.a))>=-.99 || any(isnan(mean)) || any(isinf(mean)))return center;
    return mix(center,mean,.65*blur);
}
vec3 waterHit(vec3 start,vec3 dir,vec3 env,float ripple,out float confidence,bool cave){
    confidence=0.;
#ifdef VESPER_WATER_SSR
    if(any(notEqual(textureSize(colortex4,0),textureSize(depthtex1,0))))return env;
    // Project a line once; each trial only changes its scalar parameter.
    vec4 clipStart=gbufferProjection*vec4(start,1.);
    vec4 clipStep=gbufferProjection*vec4(dir,0.);
    float lo=0.;
    for(int i=1;i<=18;i++){
        if(cave && i>7)break;
        float hi=.09*float(i*i)+.12*float(i);
        // March once per coarse step. Enter the dependent bisection loop
        // only after crossing the scene depth.
        vec3 probe=start+hi*dir;
        vec4 projected=clipStart+hi*clipStep;
        if(projected.w<=.01)return env;
        vec2 hit=.5+.5*projected.xy/projected.w;
        if(any(greaterThan(abs(hit-.5),vec2(.499))))return env;
        vec4 samplePos=gbufferProjectionInverse*vec4(2.*hit-1.,textureLod(depthtex1,hit,0.).r*2.-1.,1.);
        float sceneZ=samplePos.z/max(1e-6,samplePos.w);
        // A ray heading away from the camera cannot strike an object
        // nearer than its origin. Continue beyond foreground silhouettes.
        if(dir.z<=0. && sceneZ>start.z+.06){lo=hi;continue;}
        float error=sceneZ-probe.z;
        if(!(error>0.)){lo=hi;continue;}
        for(int j=0;j<4;j++){
            float t=(hi+lo)*.5;
            vec3 p=start+t*dir;
            vec4 clip=clipStart+t*clipStep;
            if(clip.w<=.01)return env;
            vec2 q=.5+.5*clip.xy/clip.w;
            if(any(greaterThan(abs(q-.5),vec2(.499))))return env;
            // q and hit are the midpoint and upper end of this bracket.
            // Their separation bounds the remaining projected correction.
            if(j==3 && hi-lo<.06 && error<.06){
                vec2 gap=abs(q-hit)*vec2(textureSize(depthtex1,0));
                if(max(gap.x,gap.y)<.25)break;
            }
            vec4 b=gbufferProjectionInverse*vec4(2.*q-1.,textureLod(depthtex1,q,0.).r*2.-1.,1.);
            float z=b.z/max(1e-6,b.w);
            if(dir.z<=0. && z>start.z+.06){lo=t;continue;}
            float delta=z-p.z;
            if(delta>0.){hi=t;hit=q;error=delta;}
            else lo=t;
        }
        if(error<100.){
            float edge=max(abs(hit.x-.5),abs(hit.y-.5));
            // A submerged ray leaves the viewport quickly. Crossfade before
            // the last few screen rows so the bank does not acquire a dark seam.
            float innerEdge=isEyeInWater==1?.32:.40;
            float weight=(1.-smoothstep(innerEdge,.5,edge))*(1.-smoothstep(.12,.54,error));
            if(weight<=0.)return env;
            vec4 reflected=textureLod(colortex4,hit,0.);
            if(!(reflected.a<-.99) || any(isnan(reflected.rgb)) || any(isinf(reflected.rgb))) return env;
            confidence=weight;
            return waterScene(hit,reflected.rgb,length(start)+hi,ripple);
        }
    }
#endif
    return env;
}
vec3 waterTrace(vec3 start,vec3 dir,vec3 env){
    float w;
    vec3 hit=waterHit(start,dir,env,0.,w,false);
    return mix(env,hit,w);
}
// Search the opaque shadow field beyond the camera frustum. Distances
// along the reflected ray are in blocks. Reject large discontinuities
// rather than wrapping the colour of a foreground cliff across the water.
vec3 bedReflection(vec3 start,vec3 dir,vec3 ambient,vec3 light,float day){
#ifdef VESPER_BED
#ifdef VESPER_SHADOWS
    if(dir.y>=-.035 || length(start)>shadowDistance*.8)return ambient;
    vec3 origin=shadowCoord(start);
    vec3 delta=shadowCoord(start+dir)-origin;
    if(abs(delta.z)<1e-7)return ambient;
    float lo=0.;
    float previousGap=-1e5;
    float unit=abs(shadowProjection[2].z)*.5;

    for(int i=0;i<=11;i++){
        float hi=.06+.205*float(i*i);
        vec3 q=origin+delta*hi;
        if(any(greaterThan(abs(q-.5),vec3(.498))))break;
        float depth=textureLod(shadowtex1,q.xy,0.).r;
        float gap=(q.z-depth)/max(unit,1e-6);
        if(i==0 && gap>0.)return ambient;
        if(gap>0.){
            // Keep refining at steep banks. Stop on smooth beds only
            // when both endpoints lie inside the full-confidence band.
            float lowerGap=previousGap;
            for(int j=0;j<11;j++){
                if(j>=5 && gap<.12 && lowerGap>-.12)break;
                float mid=.5*(lo+hi);
                vec3 m=origin+delta*mid;
                float z=textureLod(shadowtex1,m.xy,0.).r;
                if(m.z>z){hi=mid;q=m;gap=(m.z-z)/max(unit,1e-6);}
                else {lo=mid;lowerGap=(m.z-z)/max(unit,1e-6);}
            }
            vec4 sampleBed=textureLod(shadowcolor1,q.xy,0.);
            float border=max(abs(q.x-.5),abs(q.y-.5));
            float confidence=(1.-smoothstep(.16,1.65,gap))*(1.-smoothstep(.42,.495,border));
            confidence*=(1.-smoothstep(shadowDistance*.63,shadowDistance*.8,length(start)))*smoothstep(.75,.99,sampleBed.a)*(1.-smoothstep(15.,25.,hi));
            vec3 hit=start+dir*hi;
            // A vertical bank collapses to a line in the light's depth map.
            // Estimate height above the lower ledge, then unfold the bank
            // material along that axis instead of stretching a single texel.
            vec2 stepUV=delta.xy/max(length(delta.xy),1e-7)/float(shadowMapResolution);
            float low=textureLod(shadowtex1,q.xy-1.3*stepUV,0.).r;
            float high=textureLod(shadowtex1,q.xy+1.3*stepUV,0.).r;
            float scale=abs(shadowModelView[1].z)/max(unit,1e-6);
            float wall=smoothstep(.48,1.35,(low-high)*scale);
            float rise=max(0.,(low-q.z)*scale);
            wall*=smoothstep(.0,.35,rise)*(1.-smoothstep(.45,.499,border));
            if(wall>.001 && low<.99999){
                float texels=.5*abs(shadowProjection[0].x)*float(shadowMapResolution);
                float fold=.5-.5*cos(3.141593*rise);
                vec2 bankUV=q.xy+stepUV*(1.4+.65*texels*fold);
                if(all(lessThan(abs(bankUV-.5),vec2(.498)))){
                    vec4 bank=textureLod(shadowcolor1,bankUV,0.);
                    float z=textureLod(shadowtex1,bankUV,0.).r;
                    float trust=smoothstep(.8,.99,bank.a)*(1.-smoothstep(.25,.85,abs(z-high)*scale));
                    vec3 edge=textureLod(shadowcolor1,q.xy-1.3*stepUV,0.).rgb;
                    sampleBed.rgb=mix(sampleBed.rgb,mix(edge,bank.rgb,.76*trust)*.86,wall);
                }
            }
            vec2 xz=hit.xz+cameraPosition.xz;
            vec2 slope=vesperWave(xz+vec2(.81,.42)*rise*wall,frameTimeCounter).xz;
            float glimmer=pow(clamp(.52+dot(slope,vec2(5.1,4.6)),0.,1.),3.);
            vec3 lit=sampleBed.rgb*light*(.55+.38*day+.55*day*glimmer);
            vec3 path=exp(-vec3(.153,.066,.048)*hi);
            return mix(ambient,lit,confidence*path);
        }
        lo=hi;previousGap=gap;
    }
#endif
#endif
    return ambient;
}
// Reproject finite geometry from the exit point, not from the eye.
// Each depth sample updates the distance along the outgoing view-space ray.
// A low bank hides the foot of distant objects in the camera depth buffer.
// Probe the waterline for a real foreground edge before filling this gap.
// Bound the fill by the angle hidden behind that edge, leaving open sea alone.
float shoreLip(vec3 pos,vec3 outgoing,out vec3 lip){
    lip=vec3(0.);
    if(outgoing.y>.36 || dot(outgoing.xz,outgoing.xz)<.25)return 0.;
    if(any(notEqual(textureSize(colortex4,0),textureSize(depthtex1,0))))return 0.;
    vec3 flatRay=normalize(vec3(outgoing.x,0.,outgoing.z));
    vec3 start=(gbufferModelView*vec4(pos,1.)).xyz;
    vec3 ray=mat3(gbufferModelView)*flatRay;
    if(ray.z>=-.025)return 0.;
    float t=1.2;
    vec4 baseClip=gbufferProjection*vec4(start,1.);
    vec4 clipStep=gbufferProjection*vec4(ray,0.);
    for(int i=0;i<7;i++){
        vec4 clip=baseClip+t*clipStep;
        if(clip.w<.01)return 0.;
        vec2 uv=.5+.5*clip.xy/clip.w;
        float border=max(abs(uv.x-.5),abs(uv.y-.5));
        if(border>.498)return 0.;
        float d=textureLod(depthtex1,uv,0.).r;
        if(d<.999999){
            vec4 v=gbufferProjectionInverse*vec4(uv*2.-1.,d*2.-1.,1.);
            vec3 hit=(gbufferModelViewInverse*vec4(v.xyz/max(v.w,.00001),1.)).xyz;
            float reach=dot(hit.xz-pos.xz,flatRay.xz);
            if(reach<.03)return 0.;
            float h=hit.y-pos.y;
            if(h<.22){
                if(h<-.18 && i<6){t=reach+.075;continue;}
                vec4 c=textureLod(colortex4,uv,0.);
                if(c.a>=-.99 || any(isnan(c)) || any(isinf(c)))return 0.;
                lip=c.rgb;
                float angle=clamp(pos.y/max(length(hit.xz),.1),.04,.36);
                return (1.-smoothstep(angle*.44,angle,outgoing.y))*
                       (1.-smoothstep(.18,.5,abs(h)))*(1.-smoothstep(.43,.498,border));
            }
        }
        t=t*1.85+.3;
    }
    return 0.;
}
float shoreHit(vec3 pos,vec3 outgoing,out vec3 shore){
    shore=vec3(0.);
    if(any(notEqual(textureSize(colortex4,0),textureSize(depthtex1,0))))return 0.;
    vec3 start=(gbufferModelView*vec4(pos,1.)).xyz;
    vec3 dir=mat3(gbufferModelView)*outgoing;
    if(dir.z>=-.015)return 0.;
    // Start near the interface. A sky sample at one projected distance
    // does not imply that the whole outgoing ray is clear.
    float travel=1.;
    float lastClear=0.;
    vec4 baseClip=gbufferProjection*vec4(start,1.);
    vec4 clipStep=gbufferProjection*vec4(dir,0.);
    for(int i=0;i<9;i++){
        vec3 point=start+travel*dir;
        vec4 clip=baseClip+travel*clipStep;
        if(clip.w<=.001)return 0.;
        vec2 q=.5+.5*clip.xy/clip.w;
        float border=max(abs(q.x-.5),abs(q.y-.5));
        if(border>=.499)return 0.;
        float z=textureLod(depthtex1,q,0.).r;
        if(z>=.999999){
            if(i==0 && outgoing.y>.55){travel=48.;continue;}
            if(travel<45.){lastClear=travel;travel=travel*1.85+.45;continue;}
            return 0.;
        }
        vec4 b=gbufferProjectionInverse*vec4(q*2.-1.,z*2.-1.,1.);
        vec3 hit=b.xyz/max(b.w,.00001);
        float next=(hit.z-start.z)/dir.z;
        if(next<=.01)return 0.;
        float error=length(hit-point)/max(1.,next);
        if(next<lastClear-.06 && error>.012){
            travel=.5*(lastClear+travel);
            continue;
        }
        if(error<.004 || i==8){
            float height=(gbufferModelViewInverse*vec4(hit,1.)).y-pos.y;
            if(height<-.24)return 0.;
            vec4 scene=textureLod(colortex4,q,0.);
            if(!(scene.a<-.99) || any(isnan(scene.rgb)) || any(isinf(scene.rgb)))return 0.;
            shore=scene.rgb;
            return smoothstep(-.24,-.04,height)*(1.-smoothstep(.44,.499,border))*(1.-smoothstep(.006,.08,error));
        }
        travel=next;
    }
    return 0.;
}
#ifdef VESPER_WATER
#include "/lib/fireflies.glsl"
#endif
void main() {
    vec3 dx=dFdx(relativePos), dy=dFdy(relativePos);
    vec3 face=cross(dFdx(restPos),dFdy(restPos));
    vec3 light=texture(lightmap,lightUV).rgb;
    float d=length(relativePos);
    if(material!=10000 && material!=10014){
        vec4 base=texture(gtexture,uv)*tint;
        if(base.a<.004) discard;
        result=vec4(base.rgb*light,base.a);
    }else{
        // The rasterized plane follows sloped streams and both sides of waterfalls.
        vec3 view=relativePos/max(d,.00001);
        vec3 n=normalize(dot(face,face)>1e-20 ? face : worldNormal);
        if(dot(n,view)>0.) n=-n;
        vec3 world=cameraPosition+relativePos;
        float side=1.-smoothstep(.20,.85,abs(n.y));
        float footprint=sqrt(max(dot(dx.xz,dx.xz),dot(dy.xz,dy.xz)));
        float span=sqrt(max(dot(dx,dx),dot(dy,dy)));
        float incidence=abs(dot(view,n));
        float foam=0.;
        bool falling=material==10014;
#ifdef VESPER_FALL_SIDES
        falling=true;
#endif
        vec3 tilt=vec3(0.);
        float nearGain=1.-smoothstep(16.,68.,d);
        if(side<1.){
            vec2 slope=vec2(0.);
            if(d<68.){
                vec2 flow=n.xz*sign(n.y);
                vec2 axis=flow/max(.001,length(flow));
                float current=smoothstep(.018,.18,length(flow));
                vec3 top=vesperSurfaceWave(world.xz,frameTimeCounter,incidence,footprint);
                slope=top.xz*nearGain;
                float ripple=sin(dot(world.xz,axis)*7.-frameTimeCounter*5.);
                slope+=axis*(.028*current*ripple*nearGain*(1.-smoothstep(.08,.38,footprint)));
            }
#ifdef VESPER_WATER
            float exposure=smoothstep(.55,.96,lightUV.y)*smoothstep(.94,1.,abs(n.y));
#ifdef VESPER_WHITECAPS
            if(isEyeInWater==0 && n.y>.94)
                foam=exposure*vesperWhitecap(world.xz,frameTimeCounter,vesperAmbienceWind,rainStrength,footprint);
#endif
            slope+=exposure*vesperSwell(world.xz,frameTimeCounter,incidence,footprint,
                                       vesperAmbienceWind,rainStrength);
#endif
            tilt=vec3(slope.x,0.,slope.y)*sign(n.y);
        }
        if(side>0.){
            vec3 wallTilt=vec3(0.);
            if(falling){
                vec2 wallUV=vec2(world.x+world.z,world.y+frameTimeCounter*2.7);
                vec3 wall=vesperWave(wallUV,frameTimeCounter*.28);
                wallTilt=vec3(abs(n.z)*wall.x,wall.z,abs(n.x)*wall.x)*1.35*nearGain;
#ifdef VESPER_WATER
#ifdef VESPER_FALL_FOAM
                vec3 sheet=world;
                float density=1.;
                if(fallTop> -1000.){
                    float drop=max(0.,fallTop-cameraPosition.y-restPos.y);
                    // Retard the phase near the lip. Speed reaches its limit
                    // at 16m; the saturated phase is independent of the cap.
                    sheet.y+=.033*pow(max(0.,16.-drop),2.);
                    density=mix(.38,1.32,smoothstep(0.,10.,drop));
                }
                foam=side*min(.96,density*vesperFoam(sheet,frameTimeCounter,span))*(isEyeInWater==0 ? 1. : 0.);
#endif
#endif
            }
            tilt=mix(tilt,wallTilt,side);
        }
#ifdef VESPER_WATER
        if(impact>.001 && n.y>.6 && isEyeInWater==0){
            float churn=vesperChurn(world.xz,frameTimeCounter,span);
            foam=max(foam,smoothstep(.01,.86,impact)*(.36+.62*churn));
        }
#endif
        vec3 normal=normalize(n+tilt);
        float cosI=clamp(dot(-view,normal),0.,1.);
        vec2 screen=gl_FragCoord.xy/vec2(textureSize(depthtex1,0));
        float depth=textureLod(depthtex1,screen,0.).r;
        vec4 bottom=gbufferProjectionInverse*vec4(vec3(screen,depth)*2.-1.,1.);
        float path=max(0.,length(bottom.xyz)/max(abs(bottom.w),.00001)-d);
        float absorption=.065+.65*(1.-exp(-.103*path));
        // Air behind a falling sheet is not water. Mix in diffuse bubbles
        // before both the sheltered and open-water compositing paths.
        if(falling) absorption=mix(absorption,.18,side);
        float opacity=absorption+(1.-absorption)*foam;
        vec3 body=mix(vec3(.064,.355,.51),tint.rgb,.24)*light;
        body=mix(body,light*vec3(.82,.93,.98),foam/max(.001,opacity));
        absorption=opacity;
        vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
        vec3 ray=reflect(view,normal);
        float fresnel=.18;
#ifdef VESPER_FRESNEL
        fresnel=.045+.91*pow(1.-cosI,5.);
#endif
#ifdef VESPER_WATER
        fresnel*=1.-.86*foam;
        // Below ground, resolve nearby geometry without invoking the celestial sky.
        // Keep this path independent of the expensive outdoor / underwater passes.
        float shelter=(1.-smoothstep(.25,.58,lightUV.y))*(1.-smoothstep(12.,28.,d));
        if(shelter>0. && isEyeInWater==0 && vesperImmersion<=.001){
            vec2 flow=n.xz*sign(n.y);
            float speed=length(flow);
            vec2 axis=flow/max(.001,speed);
            float strength=smoothstep(.012,.11,speed)*(1.-side);
            float phase=dot(mod(world.xz,vec2(4096.)),axis)*9.-frameTimeCounter*5.;
            float ripple=sin(phase)*strength;
            vec3 waterN=normalize(normal+vec3(axis.x,0.,axis.y)*(.024*ripple));
            vec3 reflected=reflect(view,waterN);
            float glint=clamp(length(waterN-n)*16.,0.,1.);
            vec3 env=light*vec3(.28,.36,.43)*(.48+.48*glint);
#ifdef VESPER_WATER_SSR
            vec3 start=(gbufferModelView*vec4(relativePos+n*.035,1.)).xyz;
            float confidence;
            vec3 nearby=waterHit(start,mat3(gbufferModelView)*reflected,env,glint,confidence,true);
            env=mix(env,nearby,confidence);
#endif
            float crest=.5*(ripple+strength);

            body+=shelter*light*vec3(.07,.18,.25)*(.34+.52*glint+.28*crest);
            absorption+=shelter*(.095+.055*crest)*(1.-absorption);
            float f=fresnel*shelter;
            float a=f+(1.-f)*absorption;
            vec3 rgb=f*env+(1.-f)*absorption*body;
            // Refract only valid opaque pixels behind the water surface.
            vec2 shift=(mat3(gbufferModelView)*(waterN-n)).xy;
            vec2 q=screen+shift*min(.10,path*.18)*vec2(gbufferProjection[0][0],gbufferProjection[1][1]);
            if(all(lessThan(abs(q-.5),vec2(.499))) && all(equal(textureSize(colortex4,0),textureSize(depthtex1,0)))){
                float z=textureLod(depthtex1,q,0.).r;
                vec4 src=textureLod(colortex4,q,0.);
                if(src.a<-.99 && z<1. && z>gl_FragCoord.z && !any(isnan(src.rgb)) && !any(isinf(src.rgb))){
                    float weight=(1.-a)*shelter*.55*smoothstep(.015,.16,path);
                    rgb+=weight*src.rgb;
                    a+=weight;
                }
            }
            result=vec4(mix(rgb/a,fogColor,smoothstep(.72*far,far,d)),a);
            return;
        }
#endif
        float reflection=0.;
        vec3 sky=vec3(0.);
        vec3 skyRay=ray;
        float skyWeight=0.,exitWeight=0.;
#ifdef VESPER_WATER
        float openSky=smoothstep(.58,.97,lightUV.y);
        reflection=fresnel*openSky;
        if(reflection>.001 && isEyeInWater==0){
            vec3 p=(gbufferModelView*vec4(relativePos+n*.035,1.)).xyz;
            float confidence;
            vec3 scene=waterHit(p,mat3(gbufferModelView)*ray,vec3(0.),clamp(length(normal-n)*24.,0.,1.),confidence,false);
            if(confidence<1.){
#ifdef VESPER_SKY
                skyWeight=1.-confidence;
#else
                sky=vesperReflection(view,normal,sun,rainStrength)*smoothstep(-.28,.08,ray.y);
#endif
            }
            sky=mix(sky,scene,confidence);
        }
#endif
        // Biome tint only. No animated atlas color or alpha on any water face.
        float inside=isEyeInWater==1 ? smoothstep(0.,.8,vesperImmersion) : 0.;
        float internal=filteredInternal(cosI,clamp(.002+.05*footprint,.002,.025));
        float alpha=reflection+(1.-reflection)*absorption;
        vec3 premul=sky*reflection+body*(1.-reflection)*absorption;
#ifdef VESPER_WATER
#ifdef VESPER_WATER_DEPTH
        // Only replace the opaque background at a verified, same-pixel hit.
        // Keep scalar blending for glass, falling sheets, sky and submersion.
        if(isEyeInWater==0 && side<.001 && !falling && depth<1. && depth>gl_FragCoord.z &&
           all(equal(textureSize(colortex4,0),textureSize(depthtex1,0)))){
            vec4 bed=texelFetch(colortex4,ivec2(gl_FragCoord.xy),0);
            if(bed.a<-.99 && !any(isnan(bed.rgb)) && !any(isinf(bed.rgb))){
                vec3 shallow=mix(vec3(.05,.34,.40),tint.rgb,.22);
                vec3 deep=mix(vec3(.014,.093,.19),tint.rgb,.08);
                vec3 scatter=mix(shallow,deep,smoothstep(2.,26.,path))*light;
                vec3 through=vesperThrough(bed.rgb,scatter,path);
                vec3 water=mix(through,light*vec3(.82,.93,.98),foam);
                // Retain a scalar share of framebuffer transmission for
                // translucent objects already drawn ahead of the bed.
                float pass=(1.-reflection)*(1.-foam)*vesperTransmission(path).r;
                premul=sky*reflection+(1.-reflection)*water-pass*bed.rgb;
                alpha=1.-pass;
            }
        }
#endif
#endif
        // During entry, blend the underside over the already rendered
        // scene. Top-face absorption is invalid when seen from below.
        if(isEyeInWater==1 && n.y<-.75){
            premul=vec3(0.);
            alpha=0.;
        }
        float innerAlpha=mix(.06,.76,internal);
        vec3 inner=mix(vec3(.22,.53,.67),vec3(.035,.24,.33),internal)*light;
#ifdef VESPER_WATER
        if(inside>.001 && n.y<-.75){
            // Snell window: outside the critical angle the surface reflects the lake bed.
            vec3 p=(gbufferModelView*vec4(relativePos+n*.026,1.)).xyz;
            // Outside the screen we have no bed sample. Approximate scattered
            // light rather than stretching the last visible terrain pixel.
            float grazing=pow(1.-clamp(-ray.y,0.,1.),2.);
            float toward=max(dot(ray,reflect(sun,vec3(0.,1.,0.))),0.);
            float daylight=smoothstep(.02,.35,sun.y)*(1.-rainStrength);
            vec3 ambient=mix(vec3(.022,.132,.205),vec3(.063,.31,.365),grazing);
            ambient+=vec3(.045,.123,.14)*daylight*toward*toward;
            vec3 below=mix(body*.62,light*ambient,openSky);
            if(internal>.045){
                float weight;
                vec3 onscreen=waterHit(p,mat3(gbufferModelView)*ray,below,.2,weight,false);
                vec3 offscreen=below;
                if(weight<.99)offscreen=bedReflection(relativePos+n*.026,ray,below,light,daylight);
                below=mix(below,mix(offscreen,onscreen,weight),smoothstep(.045,.13,internal));
            }
            vec3 through=below;
            vec3 exitRay=refract(view,normal,1.333);
            // Where the footprint straddles the critical angle, evaluate
            // the transmitted fraction along the limiting tangent.
            if(dot(exitRay,exitRay)<.5 && internal<1.)
                exitRay=normalize(view-normal*dot(view,normal));
            if(dot(exitRay,exitRay)>.5){
                // Resolve the narrow land strip at grazing incidence.
                // Limit the correction to the last few degrees of the window.
                float rim=1.-smoothstep(.0,.37,-dot(exitRay,normal));
                exitRay=normalize(exitRay-vec3(0.,.085*rim,0.));
                vec3 shore;
                float valid=shoreHit(relativePos,exitRay,shore);
#ifdef VESPER_NEAR_SHORE
                if(valid<.999 && exitRay.y<.46){
                    vec3 materialColor;
                    float distanceToLand;
                    float confidence=nearShore(relativePos,exitRay,materialColor,distanceToLand);
                    float weight=confidence*(1.-smoothstep(.3,.46,exitRay.y))*(1.-valid);
                    shore=(shore*valid+materialColor*light*weight)/max(.00001,valid+weight);
                    valid+=weight;
                }
#endif
                if(valid<.999 && exitRay.y<.36){
                    vec3 lip;
                    float fill=shoreLip(relativePos,exitRay,lip)*(1.-valid);
                    shore=(shore*valid+lip*fill)/max(.00001,valid+fill);
                    valid+=fill;
                }
                // Match the sky just above the horizon when land is unavailable.
                skyRay=normalize(vec3(exitRay.x,max(.086,exitRay.y),exitRay.z));
                exitWeight=(1.-valid)*openSky;
                through=shore*valid+body*(1.-valid)*(1.-openSky);
            }else internal=1.;
            // Blend the underwater reflection without a hard SSR onset.
            inner=mix(through,below,internal);
            innerAlpha=1.;
        }
#endif
        // A surface seen from above uses reflected sky; the underside
        // uses the exit ray. Share one sky evaluation across both paths.
        float aboveWeight=skyWeight*reflection*(1.-inside);
        float transmitted=exitWeight*(1.-internal)*inside;
        float skyMix=aboveWeight+transmitted;
        vec3 combined=mix(premul,inner*innerAlpha,inside);
        if(skyMix>0.){
            if(aboveWeight>0. && transmitted>0.)skyRay=normalize(ray*aboveWeight+skyRay*transmitted);
            combined+=skyMix*waterSky(skyRay,sun,world,aboveWeight/skyMix*(1.-foam)*max(n.y,0.));
        }
#ifdef VESPER_WATER
        if(isEyeInWater==0 && n.y>.85 && d<18. && vesperFirefly0.w+vesperFirefly1.w+vesperFirefly2.w+vesperFirefly3.w+vesperFirefly4.w>.001){
            combined+=fireflyWater(relativePos,ray,fresnel)*(1.-smoothstep(12.,18.,d));
        }
#endif
        result.a=mix(alpha,innerAlpha,inside);
        result.rgb=combined/max(result.a,.001);
    }
    result.rgb=mix(result.rgb,fogColor,smoothstep(.72*far,far,d));
}
