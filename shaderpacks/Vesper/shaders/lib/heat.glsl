// Camera-relative source positions and lateral radii supplied by Ambience.
// All zero without the Iris bridge. Avoid depth reads in that case.
uniform vec4 vesperHeat0, vesperHeat1, vesperHeat2, vesperHeat3;
uniform sampler2D depthtex0;
uniform mat4 gbufferProjectionInverse, gbufferModelViewInverse;
uniform float frameTimeCounter, vesperImmersion;
uniform int isEyeInWater;

vec3 heatViewPoint(vec2 coord){
    float z=textureLod(depthtex0,coord,0.).r;
    vec4 p=gbufferProjectionInverse*vec4(vec3(coord,z)*2.-1.,1.);
    return p.xyz/max(p.w,1e-6);
}

// Refract only across a continuous surface. A foreground edge must not
// acquire a fringe of displaced sky or texture from the other side.
vec2 refractBackground(vec2 coord,vec2 delta,float surface){
    if(dot(delta,delta)<1e-12)return coord;
    vec2 target=coord+clamp(delta,vec2(-.0035),vec2(.0035));
    vec2 border=.5/vec2(textureSize(depthtex0,0));
    if(any(greaterThan(abs(target-.5),.5-border)))return coord;
    float gap=abs(length(heatViewPoint(target))-surface);
    float limit=max(.035,.04*surface);
    return mix(target,coord,smoothstep(.5*limit,limit,gap));
}

vec2 fireShift(vec4 src,vec3 ray,float surface){
    if(src.w<=0.)return vec2(0.);
    vec3 scale=vec3(1.,.55,1.);
    vec3 dir=ray*scale;
    float along=dot(src.xyz*scale,dir)/dot(dir,dir);
    if(along<.15 || along>=min(9.,surface))return vec2(0.);
    vec3 local=(ray*along-src.xyz)/src.w;
    float radius=length(local*scale);
    if(radius>=1.)return vec2(0.);
    float mask=(1.-smoothstep(.12,1.,radius))*(1.-smoothstep(6.,9.,along));
    mask*=smoothstep(0.,src.w,surface-along)*smoothstep(.15,.65,along);
    vec2 p=vec2(dot(local.xz,vec2(.73,.68)),local.y);
    float a=p.y*7.-frameTimeCounter*9.+2.*sin(3.*p.x+frameTimeCounter*2.);
    float b=p.y*13.-frameTimeCounter*15.+p.x*5.+.8*sin(a);
    vec2 wave=vec2(.66*sin(a)+.34*sin(b),.26*cos(b-.4*a));
    return mask*wave*min(.0032,.009*src.w/max(.7,along));
}

vec2 heatCoord(vec2 coord){
    if(isEyeInWater!=0 || vesperImmersion>.001 ||
       max(max(vesperHeat0.w,vesperHeat1.w),max(vesperHeat2.w,vesperHeat3.w))<=0.)return coord;
    vec3 view=heatViewPoint(coord);
    float surface=length(view);
    if(surface<=.15)return coord;
    vec3 ray=mat3(gbufferModelViewInverse)*(view/surface);
    vec2 delta=fireShift(vesperHeat0,ray,surface)+fireShift(vesperHeat1,ray,surface)
              +fireShift(vesperHeat2,ray,surface)+fireShift(vesperHeat3,ray,surface);
    return refractBackground(coord,delta,surface);
}
