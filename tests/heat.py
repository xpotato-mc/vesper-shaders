"""Exercise the shipped heat functions on a controlled depth image using Mesa/EGL."""
import sys
from pathlib import Path
from ctypes import c_float,c_uint,c_int,c_void_p,c_ubyte
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from check_sky import ROOT,context,gl,linked

vs='#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}'
fs='''#version 330 compatibility
out vec4 result;
''' + (ROOT/'lib/heat.glsl').read_text() + '''
void main(){
    vec2 p=vec2(.5);
    float shift=length(heatCoord(p)-p);
    float edge=length(refractBackground(p,vec2(.003,0.),8.)-p);
    result=vec4(shift*240.,edge*240.,0.,1.);
}
'''
with context(4,4),linked(vs,fs) as program:
    gl('UseProgram',None,c_uint)(program)
    def loc(name):
        index=gl('GetUniformLocation',c_int,c_uint,c_void_p)(program,name.encode())
        assert index>=0,name
        return index
    def scalar(name,value):
        gl('Uniform1f',None,c_int,c_float)(loc(name),value)
    def source(slot,radius,dist=3.,lateral=0.):
        gl('Uniform4f',None,c_int,c_float,c_float,c_float,c_float)(
            loc('vesperHeat'+str(slot)),lateral,0.,-dist,radius)
    def matrix(name,m):
        gl('UniformMatrix4fv',None,c_int,c_int,c_ubyte,c_void_p)(loc(name),1,0,m)
    m=(c_float*16)()
    m[0]=m[5]=m[10]=m[15]=1.
    matrix('gbufferModelViewInverse',m)
    # Depth 0.8 corresponds to a background 8 blocks away and 0.1 to a wall at 1.
    m[10]=m[14]=-5.
    matrix('gbufferProjectionInverse',m)
    for key in (10240,10241):
        gl('TexParameteri',None,c_uint,c_uint,c_int)(3553,key,9728)
    def pixel(depth=.8,edge=False):
        values=(c_float*4096)(*[depth]*4096)
        if edge: values[2*1024+515]=.1
        gl('TexImage2D',None,c_uint,c_int,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
            3553,0,0x822E,1024,4,0,0x1903,0x1406,values)
        gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
        rgb=(c_ubyte*4)()
        gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
            0,0,1,1,0x1908,0x1401,rgb)
        assert gl('GetError',c_uint)()==0
        return rgb[0],rgb[1]
    assert pixel()[0]==0
    scalar('frameTimeCounter',.15)
    for slot,r in enumerate((.39,.136,.145,.32)):
        source(slot,r)
        assert pixel()[0]>1
        assert pixel(.1)[0]==0
        source(slot,0.)
    source(0,.39,3.,1.)
    assert pixel()[0]==0
    source(0,.39,9.1)
    assert pixel(1.)[0]==0
    source(0,.39)
    a,b=pixel()
    assert b>0 and pixel(edge=True)[1]==0
    scalar('frameTimeCounter',.4)
    assert pixel()[0]!=a
    scalar('vesperImmersion',.5)
    assert pixel()[0]==0
    scalar('vesperImmersion',0.)
    gl('Uniform1i',None,c_int,c_int)(loc('isEyeInWater'),1)
    assert pixel()[0]==0
    print('Heat slots, animation, empty uniforms, occlusion, bounds, depth edges and immersion OK')
