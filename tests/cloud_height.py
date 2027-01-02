"""Run the actual cloud and precipitation altitude functions on Mesa."""
from ctypes import c_float, c_uint, c_int, c_void_p, c_ubyte
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"tools"))
from check_sky import ROOT, context, gl, linked
header = (ROOT/"lib/clouds.glsl").read_text().split("#if",1)[0]
weather = ROOT/"world0/gbuffers_weather.fsh"
assert header in weather.read_text()
vs = "#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}"
fs = "#version 330 compatibility\n" + header + """
uniform float y;
out vec4 result;
void main(){ result=vec4(vesperRainAt(y),0.,0.,1.); }
"""
with context(4,4), linked(vs,fs) as program:
    gl("UseProgram",None,c_uint)(program)
    def loc(n):
        return gl("GetUniformLocation",c_int,c_uint,c_void_p)(program,n.encode())
    for size,base in [(384,192),(2048,800)]:
        for name in ("heightLimit","logicalHeightLimit"):
            gl("Uniform1i",None,c_int,c_int)(loc(name),size)
        for y,expected in [(base-33,255),(base,255),(base+23,128),(base+46,0),(1023,0)]:
            gl("Uniform1f",None,c_int,c_float)(loc("y"),y)
            gl("Rectf",None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
            pixel=(c_ubyte*4)()
            gl("ReadPixels",None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,1,1,0x1908,0x1401,pixel)
            assert abs(pixel[0]-expected)<=1,(size,y,pixel[0])
with context(4,4), linked(weather.with_suffix(".vsh").read_text(),weather.read_text()):
    pass
from check_sky import expand
stage = ROOT/"world0/composite2.fsh"
with context(4,4), linked(expand(stage.with_suffix(".vsh").read_text()),expand(stage.read_text())):
    pass
segment = (ROOT/"lib/inversion.glsl").read_text().split("vec2 inversionSegment")[1].split("vec3 inversionSky")[0]
probe = "#version 330 compatibility\nvec2 inversionSegment"+segment+"""
out vec4 result;
void main(){
    bool ok = inversionSegment(400.,-1.,30.)==vec2(30.)
           && inversionSegment(400.,-1.,200.)==vec2(56.,128.)
           && inversionSegment(400.,-1.,80.)==vec2(56.,80.)
           && inversionSegment(200.,1.,200.)==vec2(72.,144.)
           && inversionSegment(300.,0.,60.)==vec2(0.,60.)
           && inversionSegment(400.,0.,60.)==vec2(0.);
    result=vec4(float(ok),0.,0.,1.);
}
"""
with context(4,4), linked(vs,probe) as program:
    gl("UseProgram",None,c_uint)(program)
    gl("Rectf",None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    pixel=(c_ubyte*4)()
    gl("ReadPixels",None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,1,1,0x1908,0x1401,pixel)
    assert pixel[0]==255