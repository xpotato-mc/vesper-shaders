"""Check the actual eight-bearing shader function on Mesa, including no bridge."""
from ctypes import c_float,c_uint,c_int,c_void_p,c_ubyte
from pathlib import Path
import sys,math
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from check_sky import ROOT,context,gl,linked
source=(ROOT/'lib/clouds.glsl').read_text()
vs='#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}'
fs='#version 330 compatibility\nout vec4 result; uniform vec3 dir;\n'+source[source.index('uniform vec4 vesperHorizon0'):source.index('// Integrate a bounded cloud slab')]+'''
void main(){result=vec4(vesperFront(dir),0.,1.);}
'''
with context(4,4), linked(vs,fs) as program:
    gl('UseProgram',None,c_uint)(program)
    def loc(name):
        return gl('GetUniformLocation',c_int,c_uint,c_void_p)(program,name.encode())
    def read(i,y=.1):
        a=i*math.pi/4
        gl('Uniform3f',None,c_int,c_float,c_float,c_float)(loc('dir'),math.cos(a),y,math.sin(a))
        gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
        rgba=(c_ubyte*4)()
        gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,1,1,0x1908,0x1401,rgba)
        return tuple(rgba[:2])
    assert read(0)==(0,0)
    for i in range(8):
        for n in range(4):
            values=[float((n%2)*4+j==i) for j in range(4)]
            gl('Uniform4f',None,c_int,c_float,c_float,c_float,c_float)(loc('vesperHorizon'+str(n)),*values)
        assert min(read(i))>210 and read(i+4)==(0,0) and read(i,.95)==(0,0)
        assert 110<read(i+.5)[1]<140
print('Horizon direction, interpolation, zenith and absent bridge passed')
