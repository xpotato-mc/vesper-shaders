"""Exercise actual plant and shaft functions on a synthetic camera and depth map."""
import sys
from pathlib import Path
from ctypes import c_uint,c_int,c_float,c_void_p,c_ubyte

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from check_sky import ROOT,context,gl,linked

width=1200
vs='#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}'
def draw(program):
    gl('UseProgram',None,c_uint)(program)
    gl('Disable',None,c_uint)(0x0BD0)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    data=(c_ubyte*(width*4))()
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,width,1,0x1908,0x1401,data)
    assert gl('GetError',c_uint)()==0
    return [data[i::4] for i in range(4)]

wind=(ROOT/'lib/wind.glsl').read_text()
wind=wind[wind.index('uniform vec4 vesperAnchor0'):]
wind=wind.replace('gl_MultiTexCoord0.y','texY').replace('mc_midTexCoord.y','.5')
fs="""#version 330 compatibility
vec4 mc_Entity;
float texY,frameTimeCounter,rainStrength=0.;
vec3 vesperAmbienceWind,cameraPosition=vec3(0.);
out vec4 result;
"""+wind+"""
void main(){
    frameTimeCounter=gl_FragCoord.x/60.;
    vesperAmbienceWind=vec3(2.5,0.,1.);
    texY=0.;
    mc_Entity=vec4(10001.);
    float grass=sway(vec3(0.)).x;
    texY=1.;
    float root=sway(vec3(0.)).x;
    mc_Entity=vec4(10004.);
    float leaf=sway(vec3(0.)).x;
    vesperAmbienceWind.xy=vec2(0.);
    result=vec4(grass,leaf,abs(root),length(sway(vec3(0.))))*5.;
}
"""
with context(width,1):
    with linked(vs,fs) as p:
        grass,leaf,root,calm=draw(p)
        spans=[(max(x)-min(x))*20/255 for x in (grass,leaf)]
        print('20s peak-to-peak cm, grass and leaves:',spans)
        assert max(root)==max(calm)==0
        assert 6<spans[0]<11 and 2.4<spans[1]<5
    shaft=(ROOT/'lib/shafts.glsl').read_text()
    beam=(ROOT/'lib/beam.glsl').read_text()
    fs="""#version 330 compatibility
uniform sampler2D depthtex1,shadowtex0,shadowtex1,shadowcolor0;
const mat4 gbufferProjection=mat4(1,0,0,0, 0,1,0,0, 0,0,-1,-1, 0,0,-2,0);
mat4 gbufferProjectionInverse=inverse(gbufferProjection);
out vec4 result;
"""+shaft[shaft.index('float ridgeVisibility'):shaft.index('void main()')]+beam[beam.index('float skyEvidence'):beam.index('float cloudLight')]+"""
void main(){
    vec3 dir=vec3(0.,0.,-1.);
    result=vec4(ridgeVisibility(dir,dir,10.),ridgeVisibility(dir,vec3(0.,1.,0.),10.),
                solarFlux(vec3(.5),1.,0.).r,1.);
}
"""
    with linked(vs,fs) as p:
        gl('TexParameteri',None,c_uint,c_uint,c_int)(0x0DE1,0x2801,0x2600)
        for depth,expected in [([.9]*9,(0,255,255)),([1.]*9,(255,255,0)),
                               ([.3]*4+[.9]+[.3]*4,(0,255,0))]:
            values=(c_float*9)(*depth)
            gl('TexImage2D',None,c_uint,c_int,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
                0x0DE1,0,0x822E,3,3,0,0x1903,0x1406,values)
            got=tuple(channel[0] for channel in draw(p)[:3])
            assert got==expected,(got,expected)
        print('Opaque ridge, side light, open sky and isolated shadow gap passed')
