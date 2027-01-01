"""Mesa probe of temporal and spatial wave displacement on a horizontal lake."""
from ctypes import c_float, c_int, c_uint, c_void_p, create_string_buffer
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import ROOT, context, gl, linked

vs = '#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}'
fs = '#version 330 compatibility\n' + (ROOT/'lib/water.glsl').read_text() + """
layout(location=0) out vec4 result;
// A level camera 1.62 blocks above water, 1080 rows, 70 degree vertical FOV.
const float focal=771.2;
vec2 shift(float row,float t,vec2 dir,vec2 origin){
    float z=1.62*focal/row;
    vec3 v=normalize(vec3(dir.x,-row/focal,dir.y));
    vec2 pos=origin+dir*z;
    float footprint=z/row;
    vec3 a=vesperWave(pos,t);
    vec3 b=vesperSurfaceWave(pos,t,-v.y,footprint);
    float fade=1.-smoothstep(16.,68.,length(vec2(z,1.62)));
    vec3 up=vec3(0.,1.,0.);
    vec3 ra=reflect(v,normalize(up+vec3(a.x,0,a.z)*fade));
    vec3 rb=reflect(v,normalize(up+vec3(b.x,0,b.z)*fade));
    return focal*(vec2(ra.y,rb.y)/vec2(dot(ra.xz,dir),dot(rb.xz,dir)))-row;
}
void main(){
    float row=gl_FragCoord.y+19.5;
    float i=floor(gl_FragCoord.x);
    float angle=floor(i/120.)*.785398;
    vec2 dir=vec2(cos(angle),sin(angle));
    vec2 origin=vec2(6.,21.)+dir*12.;
    float t=mod(i,120.)/60.;
    vec2 s=shift(row,t,dir,origin);
    vec2 dt=abs(s-shift(row,t+1./60.,dir,origin));
    vec2 dy=abs(s-shift(row+1.,t,dir,origin));
    result=vec4(dt/16.,dy/256.);
}
"""
w,h=960,360
with context(w,h),linked(vs,fs) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(w*h*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,w,h,0x1908,0x1401,data)
    for lo,hi in [(20,80),(80,160),(320,380)]:
        buf=data.raw[(lo-20)*w*4:(hi-20)*w*4]
        vals=[sum(buf[k::4])*scale/(255*w*(hi-lo)) for k,scale in enumerate((16,16,256,256))]
        print('rows',lo,hi,'temporal old/new, spatial old/new (px)',*[round(x,3) for x in vals])
        a,b,c,d=vals
        assert a>0 and c>0
        if lo<160:
            assert 0<b<a*.7 and d<c*.7
        else:
            assert abs(a-b)<.01 and abs(c-d)<.01

# Exercise the actual long-wave and falling-sheet functions independently
# from the legacy near-field thresholds above.
water = (ROOT/'lib/water.glsl').read_text()
probe = '#version 330 compatibility\n' + water + """
layout(location=0) out vec4 result;
void main(){
    vec3 p=vec3(gl_FragCoord.xy*.033,13.);
    float a=vesperFoam(p,0.,.033);
    float down=vesperFoam(p-vec3(0.,.37,0.),.1,.033);
    float up=vesperFoam(p+vec3(0.,.37,0.),.1,.033);
    vec2 s=vesperSwell(p.xy,0.,.12,1.,vec3(0.),0.);
    vec2 aliased=vesperSwell(p.xy,0.,.12,17.,vec3(0.),0.);
    result=vec4(a,abs(a-down),abs(a-up),length(aliased)==0. ? length(s)*80. : 1.);
}
"""
with context(256,256),linked(vs,probe) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(256*256*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,256,256,0x1908,0x1401,data)
    foam,down,up,swell=[data.raw[i::4] for i in range(4)]
    assert 0<min(foam)<80 and 200<max(foam)<255
    assert sum(down)<.25*sum(up)
    assert 0<sum(swell) and max(swell)<255
    print('Downward foam transport and filtered distant swell passed')

# Iris compares each state literal exactly.
bindings = (ROOT/'block.properties').read_text().splitlines()
for material, start in [(10000,0),(10014,8)]:
    names = [line.split('=',1)[1].split() for line in bindings if line.startswith(f'block.{material}=')]
    assert names == [[f'minecraft:water:level={level}' for level in range(start,start+8)]]

ocean = '#version 330 compatibility\n' + water + """
layout(location=0) out vec4 result;
void main(){
    vec3 p=vec3(gl_FragCoord.x*.31+8.,.8889,gl_FragCoord.y*.31);
    vec3 wind=vec3(12.,0.,1.);
    float height=swellOffset(p,vec3(0.),3.,wind,1.);
    float base=swellOffset(floor(p),vec3(0.),3.,wind,1.);
    float cap=vesperWhitecap(p.xz,3.,wind,.9,.02);
    float calm=vesperWhitecap(p.xz,3.,vec3(0.),0.,.02);
    vec3 sun=normalize(vec3(.4,.5,0.));
    vec3 ray=normalize(sun+vec3(0.,0.,.03));
    bool lit=vesperGlitter(ray,sun,0.,0.)>1.
        && vesperGlitter(ray,sun,1.,0.)==0. && vesperGlitter(ray,sun,0.,1.)==0.;
    result=vec4(.5+5.*height,cap,base==0. && calm==0. && abs(height)<=.0821,lit);
}
"""
with context(256,256),linked(vs,ocean) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(256*256*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,256,256,0x1908,0x1401,data)
    height,cap,anchors,glints=[data.raw[i::4] for i in range(4)]
    assert min(height)<64 and max(height)>192
    assert 0<sum(v>32 for v in cap)<len(cap)//4
    assert min(anchors)==min(glints)==255
    print('Water states, bounded displacement, calm/storm foam and sun occlusion passed')

# Pool turbulence should change in place and average out at distance.
pool = '#version 330 compatibility\n' + water + """
layout(location=0) out vec4 result;
void main(){
    vec2 p=gl_FragCoord.xy*.042;
    result=vec4(vesperChurn(p,.3,.02),vesperChurn(p,.7,.02),
                vesperChurn(p,.3,.45),vesperChurn(p,.7,.45));
}
"""
with context(128,128),linked(vs,pool) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(128*128*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,128,128,0x1908,0x1401,data)
    a,b,c,d=[data.raw[i::4] for i in range(4)]
    assert 0<min(a)<max(a)<255 and sum(abs(x-y) for x,y in zip(a,b))>len(a)*8
    assert c==d and len(set(c))==1
    print('Impact foam animation and distance filtering passed')

# Check the shared sky/reflection functions and spectral water response.
from check_sky import sources
optics = sources(2,2)[1].split('void main()')[0] + water + """
void main(){
    float m=gl_FragCoord.x*.25;
    vec3 t=vesperTransmission(m);
    vec3 next=vesperTransmission(m+.25);
    vec3 d=normalize(vec3(1.,.028,0.));
    vec3 low=solarTransmission(d.y);
    vec3 high=solarTransmission(.9);
    bool horizon=solarVisibility(d,d,0.)>.98 && solarVisibility(d,d,1.)==0.
                 && solarVisibility(d,vec3(0.,1.,0.),0.)==0.;
    bool tint=low.r>low.g && low.g>low.b && high.b>.95 && high.r>low.r;
    vec3 s=vec3(.02,.17,.21);
    bool clear=length(vesperThrough(vec3(1.),s,0.)-vec3(1.))<.00001;
    skyColor=vec4(horizon,tint,clear && t.r<t.g && t.g<t.b,all(lessThan(next,t)));
}
"""
with context(256,1),linked(vs,optics) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(256*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,256,1,0x1908,0x1401,data)
    assert min(data.raw)==255
    print('Low sun, overcast, solar chromaticity and 256 water path lengths passed')

# Render the shipped underwater transfer function against the 0.3.6 baseline.
wet = sources(2,2)[1].split('void main()')[0] + (ROOT/'lib/immersion.glsl').read_text() + """
vec3 previous(vec3 scene,float d,float sky,float day){
    vec3 haze=mix(vec3(.012,.105,.16),vec3(.12,.52,.61),.25)*(.1+.9*day)*(.14+.86*sky);
    return mix(haze,scene,exp(-vec3(.107,.043,.029)*max(0.,d-.6)));
}
void main(){
    vec3 s=vec3(.54,.58,.61);
    float d=floor(gl_FragCoord.x);
    vec3 before=previous(s,d,1.,1.);
    vec3 after=immersedScene(s,d,.25,0.,1.,1.,1.);
    vec3 halfWet=immersedScene(s,d,.25,0.,1.,1.,.5);
    bool continuous=length(halfWet-mix(s,after,.5))<.0001;
    bool dark=length(immersedScene(s,d,.25,0.,0.,1.,1.)-previous(s,d,1.,0.))<.0001 &&
              length(immersedScene(s,d,.25,0.,1.,0.,1.)-previous(s,d,0.,1.))<.0001;
    vec3 sun=normalize(vec3(1.,.01,0.));
    vec3 rim=normalize(sun+vec3(0.,.00465,0.));
    bool flatDisc=apparentSolarDistance(rim,sun,-sun)>.005 &&
              abs(apparentSolarDistance(rim,sun,sun)-length(rim-sun))<.00001;
    vec3 luma=vec3(.2126,.7152,.0722);
    skyColor=vec4(dot(before,luma),dot(after,luma),continuous && dark,flatDisc);
}
"""
with context(73,1),linked(vs,wet) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(73*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,73,1,0x1908,0x1401,data)
    old,new,transition,disc=[data.raw[i::4] for i in range(4)]
    assert min(transition)==min(disc)==255 and all(a<b for a,b in zip(old,new))
    print('Sunlit water luma at 5/10/20m (0.3.6, current)',[(old[i],new[i]) for i in (5,10,20)])

# Isolate exposure metering from the scene, supplying uniform 7x7 sky patches.
meter=(ROOT/'world0/composite2.vsh').read_text().split('float exposureAtSun(){')[1].split('\n}')[0]
fixture = sources(2,2)[1].split('void main()')[0] + """
const mat4 gbufferProjection=mat4(1.);
const float vesperImmersion=0.;
vec4 meterSample(int target,vec2 q,float level){
    return vec4(target==1 ? (gl_FragCoord.x<1. ? 1. : .5) : 1.5);
}
#define depthtex0 1
#define colortex0 2
#define textureLod meterSample
#define sunPosition vec3(0.,0.,-1.)
#define gbufferModelViewInverse mat4(0.,1.,0.,0., 0.,0.,1.,0., 0.,-1.,0.,0., 0.,0.,0.,1.)
float exposureAtSun(){
""" + meter + """
}
void main(){
    vec3 clear=sunlitCloud(vec3(1.),vec3(0.),1.,1.,.9,0.,0.);
    vec3 rim=sunlitCloud(vec3(1.),vec3(0.),.5,1.,.9,0.,0.);
    vec3 eclipse=sunlitCloud(vec3(1.),vec3(0.),.5,1.,.9,0.,1.);
    vec3 thick=sunlitCloud(vec3(1.),vec3(0.),0.,1.,.9,0.,0.);
    skyColor=vec4(exposureAtSun(),clear.r==1. && thick.r==0.,rim.r>.5,eclipse.r==.5);
}
"""
with context(2,1),linked(vs,fixture) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(8)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,2,1,0x1908,0x1401,data)
    assert 225<data.raw[0]<229 and min(data.raw[1:])==255, list(data.raw)
    print('Visible and hidden sun metering, thin and dense clouds and eclipse passed')

# Sample the actual interface and submerged optics at multiple angles.
sub = (ROOT/'lib/submerged.glsl').read_text().replace('#include "/lib/hydrolight.glsl"','')
probe = '#version 330 compatibility\n'+water+(ROOT/'lib/immersion.glsl').read_text()+sub+"""
layout(location=0) out vec4 result;
void main(){
    float cosine=(floor(gl_FragCoord.x)+.5)/512.;
    float f=filteredInternal(cosine,.005);
    vec3 tint=depthTint(20.,1.);
    bool deep=tint.r<tint.g && tint.g<tint.b && depthTint(2.,1.).r==1.;
    vec2 xy=(gl_FragCoord.xy-256.)/256.;
    vec3 ray=normalize(vec3(xy,1.));
    float a=suspendedMatter(vec3(.4,1.,.8),ray,4.,.5);
    float b=suspendedMatter(vec3(.4,1.,.8),ray,.1,.5);
    result=vec4(f,a,b,deep);
}
"""
with context(512,512),linked(vs,probe) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(512*512*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,512,512,0x1908,0x1401,data)
    response=data.raw[:2048:4]
    assert 4<=response[-1]<=6 and response[330]==255
    assert all(x>=y for x,y in zip(response,response[1:]))
    assert min(data.raw[3::4])==255 and max(data.raw[2::4])==0
    visible=sum(v>8 for v in data.raw[1::4])
    assert 0<visible<512*512*.005, visible
    print('Snell window, depth tint and suspended matter pixels:',visible)

# Directional depth sampled through water, solid roof, glass and no interface.
hydro=(ROOT/'lib/hydrolight.glsl').read_text().split('float surfaceDepth',1)[1].rsplit('#endif',1)[0]
fixture='#version 330 compatibility\n'+water+"""
#define VESPER_SHADOWS
#define VESPER_SHAFTS
#define VESPER_SHAFT_STEPS 6
const int shadowtex0=0,shadowtex1=1,shadowcolor0=2;
const mat4 shadowModelView=mat4(0.,0.,1.,0., 0.,0.,1.,0., 1.,0.,0.,0., 0.,0.,0.,1.);
const mat4 shadowProjection=mat4(.1);
const vec3 cameraPosition=vec3(0.);
const float frameTimeCounter=1.,rainStrength=0.;
vec3 shadowCoord(vec3 p){return vec3(.5);}
float cloudLight(vec3 p,vec3 sun){return 1.;}
vec4 depthSample(int id,ivec2 px,int lod){
    int mode=int(gl_FragCoord.x);
    if(id==2)return mode==2 ? vec4(.2,1.,.2,1.) : vec4(0.,1.,0.,1.);
    return id==1 ? vec4(mode==1 ? .3 : .8) : vec4(mode==3 ? .7 : .2);
}
#define texelFetch depthSample
#define textureSize(s,l) ivec2(8)
float surfaceDepth"""+hydro+sub+"""
layout(location=0) out vec4 result;
void main(){
    vec3 sun=vec3(0.,1.,0.);
    vec3 rgb=submergedLight(vec3(0.),sun,8.,sun,1.);
    float dep=surfaceDepth(vec3(0.));
    float a=focusedWater(vec2(.2,.4),1.,3.,vec3(0.),0.);
    float b=focusedWater(vec2(.2,.4),2.,3.,vec3(0.),0.);
    result=vec4(rgb.b>0.,abs(dep-6.)<.001,a!=b,submergedLight(vec3(0.),sun,8.,-sun,1.).b==0.);
}
"""
with context(4,1),linked(vs,fixture) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(16)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,4,1,0x1908,0x1401,data)
    assert list(data.raw)==[255]*4+[0,0,255,255]*3, list(data.raw)
    print('Water depth, caustic motion, shaft visibility and blockers passed')

# A finite bed must survive a straight-up view with no camera-space hit.
programText=(ROOT/'world0/gbuffers_water.fsh').read_text()
trace=programText.split('vec3 bedReflection(',1)[1].split('// Reproject finite geometry',1)[0]
testBed='#version 330 compatibility\n'+water+"""
#define VESPER_BED
#define VESPER_SHADOWS
const int shadowtex1=1,shadowcolor1=2;
const int shadowMapResolution=512;
const mat4 shadowModelView=mat4(1.,0.,0.,0.,0.,0.,1.,0.,0.,1.,0.,0.,0.,0.,0.,1.);
const mat4 shadowProjection=mat4(.0625);
const vec3 cameraPosition=vec3(0.);
const float shadowDistance=96., frameTimeCounter=1.;
vec3 shadowCoord(vec3 p){return .5+vec3(p.x,p.z,-p.y)/32.;}
vec4 lookup(int id,vec2 coord,float lod){
    if(id==1)return vec4(gl_FragCoord.x>2. ? 1. : .5625);
    return vec4(.85,.65,.4,gl_FragCoord.x<1. ? 1. : 0.);
}
#define textureLod lookup
vec3 bedReflection("""+trace+"""
layout(location=0) out vec4 result;
void main(){
    vec3 ambient=vec3(.03,.12,.18);
    vec3 view=normalize(vec3(1.,-.7,0.));
    vec3 bed=bedReflection(vec3(0.,2.,0.),view,ambient,vec3(1.),1.);
    vec3 sky=bedReflection(vec3(0.,2.,0.),-view,ambient,vec3(1.),1.);
    result=vec4(bed.r>.15,length(bed-ambient)<.001,sky==ambient,1.);
}
"""
with context(3,1),linked(vs,testBed) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(12)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,3,1,0x1908,0x1401,data)
    assert list(data.raw)==[255,0,255,255]+[0,255,255,255]*2,list(data.raw)
    print('Off-screen bed, empty data and upward rejection passed')

# A five-block bank filtered across a High-profile shadow texel (256/4096).
# Slide the same bank through the ray bracket. A flat bank must not acquire
# light/dark stripes from the phase of the final bisection step.
bank = testBed[:testBed.index('vec4 lookup')]+"""
vec4 lookup(int id,vec2 coord,float lod){
    if(id==2)return vec4(.85,.65,.4,1.);
    float x=(coord.x-.5)*32.;
    float bankX=6.+gl_FragCoord.x/512.;
    float h=mix(-3.,2.,clamp((x-bankX)*16.,0.,1.));
    return vec4(.5-h/32.);
}
#define textureLod lookup
vec3 bedReflection("""+trace+"""
layout(location=0) out vec4 result;
void main(){
    vec3 ambient=vec3(.03,.12,.18);
    vec3 view=normalize(vec3(1.,-.42,0.));
    vec3 bed=bedReflection(vec3(0.,2.,0.),view,ambient,vec3(1.),0.);
    result=vec4(bed,1.);
}
"""
with context(512,1),linked(vs,bank) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(2048)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,512,1,0x1908,0x1401,data)
    green=data.raw[1::4]
    jump=max(abs(a-b) for a,b in zip(green,green[1:]))
    print('Bank reflection green range and max adjacent step:',min(green),max(green),jump)
    assert min(green)>42 and jump<=2

# A short strip of land intersects the projected ray between sky samples.
# Retain depth rejection for underwater surfaces and invalid SSR markers.
shore=programText.split('float shoreLip(',1)[1].split('#ifdef VESPER_WATER',1)[0]
testShore="""#version 330 compatibility
const int depthtex1=0,colortex4=1;
const mat4 gbufferProjection=mat4(1.,0.,0.,0.,0.,1.,0.,0.,0.,0.,.05,0.,0.,0.,0.,1.);
const mat4 gbufferProjectionInverse=mat4(1.,0.,0.,0.,0.,1.,0.,0.,0.,0.,20.,0.,0.,0.,0.,1.);
const mat4 gbufferModelView=mat4(1.),gbufferModelViewInverse=mat4(1.);
#define textureSize(t,l) ivec2(128)
vec4 mockScene(int id,vec2 q,float lod){
    int mode=int(gl_FragCoord.x);
    if(id==1)return vec4(.7,.3,.1,mode==2?1.:-1.);
    bool land=mode!=1 && q.x>.60 && q.x<.67;
    return vec4(land?.35:1.);
}
#define textureLod mockScene
float shoreLip("""+shore+"""
layout(location=0) out vec4 result;
void main(){
    vec3 shade;
    float v=shoreHit(vec3(0.,0.,-1.),vec3(.05,gl_FragCoord.x>3.?-.08:0.,-1.),shade);
    float lip=shoreLip(vec3(0.,.2,-1.),vec3(.1,gl_FragCoord.x>3.?.5:0.,-1.),shade);
    result=vec4(v,v*shade.r,lip,1.);
}
"""
with context(4,1),linked(vs,testShore) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(16)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,4,1,0x1908,0x1401,data)
    assert list(data.raw[::4])==[255,0,0,0],list(data.raw)
    assert list(data.raw[2::4])==[255,0,0,0],list(data.raw)
    print('Shoreline between sky samples, open sky, invalid colour and submerged terrain passed')

# Reject the vanilla suspended sprite only under water. Preserve other
# particle colours, translucent effects and the same tint in air.
particle=(ROOT/'world0/gbuffers_particles.fsh').read_text()
particle=particle[particle.index('void main()'):]
particleProbe="""#version 330 compatibility
layout(location=0) out vec4 result;
const float alphaTestRef=.01;
#define texture(s,u) vec4(1.)
void shade(){
    int sampleId=int(gl_FragCoord.x);
    int isEyeInWater=sampleId==1?0:1;
    vec4 tint=vec4(.4,.4,178./255.,1.);
    if(sampleId==2)tint.rgb=vec3(1.);
    if(sampleId==3)tint.a=.5;
""" + particle.split('void main(){',1)[1] + """
void main(){shade();}
"""
with context(4,1),linked(vs,particleProbe) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('ClearColor',None,c_float,c_float,c_float,c_float)(0.,0.,0.,0.)
    gl('Clear',None,c_uint)(0x4000)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(16)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,4,1,0x1908,0x1401,data)
    assert list(data.raw[::4])==[0,102,255,102],list(data.raw)
    print('Underwater mote, dry particle, white bubble and translucent effect passed')

# Exercise the shipped block traversal at a negative camera coordinate.
# The test bank is one block above the waterline, with a post behind it.
cache=(ROOT/'lib/shore.glsl').read_text()
cache=cache.replace('layout(r32ui) readonly restrict uniform uimage3D vesperShore;', '')
shoreProbe="""#version 330 compatibility
const vec3 cameraPosition=vec3(-2.5,67.8,-3.5);
uvec4 faceFetch(ivec3 slot){
    if(any(lessThan(slot,ivec3(0))) || any(greaterThanEqual(slot,ivec3(96,32,48))))return uvec4(0xffffffffu);
    ivec3 cell=ivec3(slot.x/2,slot.yz);
    bool top=(slot.x%2)==1;
    bool bank=cell.z==30 && cell.y==14;
    bool post=cell.z==34 && cell.x==24 && cell.y>=15 && cell.y<19;
    bool bed=cell.y==9;
    bool side=post || bank;
    return uvec4((top?bed:side)?0x88800800u:0u);
}
#define imageLoad(t,s) faceFetch(s)
#define textureLod(t,s,l) vec4(s,1.,1.)
"""+cache+"""
layout(location=0) out vec4 result;
void main(){
    int mode=int(gl_FragCoord.x);
    vec3 p=vec3(0.,2.08,2.);
    vec3 ray=normalize(vec3(0.,.1,1.));
    if(mode==1)ray=vec3(0.,0.,1.);
    if(mode==2)ray=vec3(0.,-1.,0.);
    if(mode==3)ray=vec3(0.,0.,-1.);
    if(mode==4)p.x=24.;
    if(mode==5)p.z=22.;
    vec3 rgb;float d;
    float valid=nearShore(p,ray,rgb,d);
    float expected=mode==0?7.5*sqrt(1.01):mode==1?3.5:4.88;
    result=vec4(valid,abs(d-expected)<.002,rgb.b,1.);
}
"""
with context(6,1),linked(vs,shoreProbe) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(24)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,6,1,0x1908,0x1401,data)
    assert list(data.raw[::4])==[255]*3+[0]*3,list(data.raw)
    assert min(data.raw[1:12:4])==255 and data.raw[10]>data.raw[2]>0,list(data.raw)
    print('Occluded post, bank, bed, clear ray and cache boundaries passed')

# Half-resolution submerged shafts may only cross a depth-continuous footprint.
# Blue taps are behind a foreground edge. A complete mismatch must retrace.
field=(ROOT/'lib/shafts.glsl').read_text().split('bool waterField(',1)[1].split('#endif',1)[0]
fieldProbe="""#version 330 compatibility
#define textureSize(t,l) ivec2(2)
#define texelFetch(t,q,l) fieldTap(q)
vec4 fieldTap(ivec2 cell){
    int mode=int(gl_FragCoord.x);
    if(mode==1 || (mode==0 && cell.x==1))return vec4(0.,0.,1.,12.);
    return vec4(1.,float(cell.y),0.,2.);
}
bool waterField("""+field+"""
layout(location=0) out vec4 result;
void main(){
    vec3 flux;
    bool ok=waterField(vec2(.5),2.,flux);
    result=vec4(flux,float(ok));
}
"""
with context(3,1),linked(vs,fieldProbe) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=create_string_buffer(12)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,3,1,0x1908,0x1401,data)
    assert list(data.raw[3::4])==[255,0,255],list(data.raw)
    for i in (0,8):
        assert data.raw[i]==255 and 126<=data.raw[i+1]<=129 and data.raw[i+2]==0
    print('Underwater shaft interpolation, edge rejection and retrace passed')
