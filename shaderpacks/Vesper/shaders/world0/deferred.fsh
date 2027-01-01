#version 330 compatibility
#define VESPER_WET_SSR
#include "/lib/options.glsl"
#include "/lib/water.glsl"
uniform sampler2D colortex0, colortex2, depthtex0;
uniform mat4 gbufferProjectionInverse, gbufferProjection, gbufferModelViewInverse, gbufferModelView;
uniform vec3 cameraPosition, sunPosition;
uniform float rainStrength, wetness, frameTimeCounter;
const vec4 colortex2ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
in vec2 uv;
/* RENDERTARGETS: 0,4 */
layout(location=1) out vec4 opaque;
#ifndef RGBA16F
const int RGBA16F = 34842;
#endif
const int colortex4Format = RGBA16F;
const vec4 colortex4ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
layout(location=0) out vec4 color;

float seed(vec2 v){
    vec3 h=fract(v.xyx*vec3(.1031,.1030,.0973));
    h+=dot(h,h.yzx+33.33);
    return fract((h.x+h.y)*h.z);
}
float field(vec2 v){
    vec2 i=floor(v), f=fract(v);
    f=f*f*(3.0-2.0*f);
    return mix(mix(seed(i),seed(i+vec2(1,0)),f.x),
               mix(seed(i+vec2(0,1)),seed(i+vec2(1)),f.x),f.y);
}
vec3 viewPos(vec2 q){
    vec4 p=gbufferProjectionInverse*vec4(vec3(q,textureLod(depthtex0,q,0.0).r)*2.0-1.0,1);
    return p.xyz/max(1e-6,p.w);
}
vec3 traceWet(vec3 start,vec3 stepDir,vec3 sky,float pool){
#ifdef VESPER_WET_SSR
    float prev=0.0;
    for(int i=1;i<=12;i++){
        float t=.085*float(i*i)+.07*float(i);
        vec3 p=start+t*stepDir;
        vec4 clip=gbufferProjection*vec4(p,1);
        if(clip.w<=.01) break;
        vec2 q=.5+.5*clip.xy/clip.w;
        vec2 border=min(q,1.0-q);
        if(min(border.x,border.y)<.001) break;
        float dz=viewPos(q).z-p.z;
        if(dz>0.0){
            for(int k=0;k<3;k++){
                float m=.5*(prev+t);
                vec3 mid=start+m*stepDir;
                vec4 c=gbufferProjection*vec4(mid,1);
                vec2 s=.5+.5*c.xy/c.w;
                float gap=viewPos(s).z-mid.z;
                if(gap>0.0){ t=m; q=s; dz=gap; } else prev=m;
            }
            float confidence=(1.0-smoothstep(.09,.35,dz))*smoothstep(.0,.07,min(border.x,border.y));
            if(confidence<=0.)return sky;
            vec2 r=vec2(.001,.004)*(1.0-pool);
            vec3 scene=.5*textureLod(colortex0,q,0.0).rgb+
                .25*(textureLod(colortex0,q+r,0.0).rgb+textureLod(colortex0,q-r,0.0).rgb);
            return mix(sky,scene,confidence*(.55+.43*pool));
        }
        prev=t;
    }
#endif
    return sky;
}
void wetGround(inout vec3 surfaceColor,vec3 p){
    if(wetness<.001) return;
    vec4 mask=texelFetch(colortex2,ivec2(gl_FragCoord.xy),0);
    if(mask.r<.001) return;
    float dist=length(p);
    if(abs(dist-(mask.g*255.0+mask.b))>.025+.00002*dist*dist || dist>96.0) return;
    vec3 rel=(gbufferModelViewInverse*vec4(p,1)).xyz;
    vec2 xz=cameraPosition.xz+rel.xz;
    // Long dry stretches, connected basins, fine modulation only at the banks.
    vec2 warp=vec2(field(xz*.17),field(xz*.13+31.0))-.5;
    vec2 v=xz+warp*2.7;
    float basin=.63*field(v*.062+13.0)+.29*field(v*.24-7.0)+.08*field(xz*1.1);
    float pool=smoothstep(.56,.66,basin-.29*(1.0-wetness));
    float wet=mask.r*(1.0-smoothstep(58.0,96.0,dist));
    vec3 n=vec3(0,1,0);
    if(pool>0.)n=normalize(mix(n,vesperWave(xz,frameTimeCounter),(.08+.23*rainStrength)*pool));
    vec3 ray=normalize(rel);
    float rim=pow(1.0-clamp(dot(-ray,n),0.0,1.0),3.0);
    vec3 sun=normalize(mat3(gbufferModelViewInverse)*sunPosition);
    vec3 sky=vesperReflection(ray,n,sun,rainStrength);
    sky+=vec3(.09,.11,.14)*rim*rainStrength;
    vec3 env=sky;
    if(dist<36.0){
        vec3 reflected=mat3(gbufferModelView)*reflect(ray,n);
        env=mix(traceWet(p+mat3(gbufferModelView)*vec3(0,.025,0),reflected,sky,pool),sky,smoothstep(25.,36.,dist));
    }
    // Limit darkening even for black sky or failed screen traces.
    float gloss=wet*mix(.115+.31*rim,.24+.57*rim,pool);
    surfaceColor+=gloss*max(env-surfaceColor*.64,-.075*surfaceColor);
}

void main(){
    color=texture(colortex0,uv);
#if VESPER_DIAGNOSTIC != 0
    opaque=vec4(color.rgb,-1.);
    return;
#endif
    float centerDepth=textureLod(depthtex0,uv,0.).r;
    if(centerDepth>=.999999 && wetness<.001){
        opaque=vec4(color.rgb,-1.);
        return;
    }
    vec4 centerPoint=gbufferProjectionInverse*vec4(vec3(uv,centerDepth)*2.-1.,1.);
    vec3 p=centerPoint.xyz/max(1e-6,centerPoint.w);
    vec3 dx,dy;
    bool gather=false;
#ifdef VESPER_AO
    gather=true;
#endif
#ifdef VESPER_GI
    gather=true;
#endif
    if(gather && -p.z<56. && -p.z>.08 && centerDepth<.999999){
        // Choose the neighbour on the same plane at silhouettes.
        vec2 px=1./vec2(textureSize(depthtex0,0));
        vec3 left=p-viewPos(uv-vec2(px.x,0)), right=viewPos(uv+vec2(px.x,0))-p;
        vec3 down=p-viewPos(uv-vec2(0,px.y)), up=viewPos(uv+vec2(0,px.y))-p;
        dx=abs(left.z)<abs(right.z)?left:right;
        dy=abs(down.z)<abs(up.z)?down:up;
        vec3 n=normalize(cross(dx,dy)+vec3(0.,0.,1e-10));
        if(dot(n,p)>0.) n=-n;
        float occ=0.;
        vec3 bounce=vec3(0.);
        vec2 axis=vec2(.92388,.38268);
        vec2 scale=.5*vec2(gbufferProjection[0][0],gbufferProjection[1][1])/max(.45,-p.z);
        for(int i=0;i<VESPER_SAMPLES;i++){
            float fraction=(float(i)+.5)/float(VESPER_SAMPLES);
            vec2 q=uv+axis*scale*(.075+1.25*fraction*fraction);
            axis=mat2(-.73737,.67549,-.67549,-.73737)*axis;
            if(any(greaterThan(abs(q-.5),vec2(.499)))) continue;
            vec3 delta=viewPos(q)-p;
            float len=max(.001,length(delta));
            float cosine=max(0.,(dot(n,delta)-.018)/len);
#ifdef VESPER_AO
            occ+=cosine*(1.-smoothstep(.10,1.05,len));
#endif
#ifdef VESPER_GI
            vec3 source=textureLod(colortex0,q,0.).rgb;
            bounce+=source*source*cosine*(1.-smoothstep(.30,1.85,len));
#endif
        }
        float fade=(1.-smoothstep(30.,56.,-p.z))/float(VESPER_SAMPLES);
        color.rgb*=1.-min(.39,occ*fade*1.54);
        color.rgb+=bounce*fade*.68*(.15+color.rgb)*(1.-clamp(color.rgb,0.,1.));
    }
    wetGround(color.rgb,p);
    // Signed validity marker: an atlas or a cleared target must never become a reflection.
    opaque=vec4(color.rgb,-1.0);
}
