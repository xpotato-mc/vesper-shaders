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
