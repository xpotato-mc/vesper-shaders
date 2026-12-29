"""Render the shipped water highlight with a synthetic wave and depth occluder."""
from ctypes import c_float,c_uint,c_int,c_void_p,c_ubyte
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from check_sky import ROOT,context,gl,linked
vs='#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}'
fs='''#version 330 compatibility
const mat4 gbufferProjection=mat4(1.);
const mat4 gbufferModelView=mat4(1.);
uniform sampler2D depthtex1;
out vec4 result;
''' + (ROOT/'lib/fireflies.glsl').read_text() + '''
void main(){
    vec3 ray=normalize(vec3((gl_FragCoord.x-32.5)/64.,.5,-1.));
    result=vec4(fireflyWater(vec3(0.,-.5,1.),ray,.4),1.);
}
'''
with context(64,4),linked(vs,fs) as program:
    gl('UseProgram',None,c_uint)(program)
    loc=gl('GetUniformLocation',c_int,c_uint,c_void_p)(program,b'vesperFirefly0')
    assert loc>=0
    def sample(level,depth,offset=0.):
        gl('Uniform4f',None,c_int,c_float,c_float,c_float,c_float)(loc,offset,0.,0.,level)
        gl('TexParameteri',None,c_uint,c_uint,c_int)(3553,10241,9728)
        gl('TexImage2D',None,c_uint,c_int,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
            3553,0,0x822E,1,1,0,0x1903,0x1406,(c_float*1)(depth))
        gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
        pixels=(c_ubyte*256)()
        gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,64,1,0x1908,0x1401,pixels)
        assert gl('GetError',c_uint)()==0
        return list(pixels[1::4])
    full=sample(1,1)
    assert full[32]==max(full)>70 and full[0]==0
    assert 0<sample(.5,1)[32]<full[32]
    assert max(sample(0,1))==max(sample(1,.1))==0
    moved=sample(1,1,.25)
    assert moved.index(max(moved))==48
    print('Firefly reflection peak, falloff, pulse, occlusion and movement OK')
