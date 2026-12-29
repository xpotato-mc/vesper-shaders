"""Exercise the shipped reflection filter with high-frequency and solid targets."""
from ctypes import c_float, c_int, c_uint, c_void_p, create_string_buffer, byref
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import ROOT, context, gl, linked

vs = '#version 330 compatibility\nvoid main(){ gl_Position=gl_Vertex; }'
src = (ROOT/'world0/gbuffers_water.fsh').read_text()
fs = '#version 330 compatibility\nuniform sampler2D colortex4;\nout vec4 result;\n'
fs += src[src.index('vec3 waterScene'):src.index('vec3 waterHit')]
fs += """
void main(){
    vec2 uv=gl_FragCoord.xy/32.;
    vec3 c=textureLod(colortex4,uv,0.).rgb;
    result=vec4(waterScene(uv,c,40.,1.).r,waterScene(uv,c,2.,0.).r,c.r,1.);
}
"""
with context(32,32), linked(vs,fs) as program:
    gl('UseProgram',None,c_uint)(program)
    tex=c_uint()
    gl('GenTextures',None,c_int,c_void_p)(1,byref(tex))
    gl('BindTexture',None,c_uint,c_uint)(3553,tex)
    for name in (10240,10241):
        gl('TexParameteri',None,c_uint,c_uint,c_int)(3553,name,9729)
    for key in ('checker','stripes','edge','invalid'):
        pixels=(c_float*(32*32*4))()
        for i in range(1024):
            x,y=i%32,i//32
            value=(x+y)%2 if key=='checker' else x%2 if key=='stripes' else int(x>=16)
            pixels[i*4:i*4+4]=[value,value,value,0 if key=='invalid' and x==16 else -1]
        gl('TexImage2D',None,c_uint,c_int,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
            3553,0,0x881A,32,32,0,0x1908,0x1406,pixels)
        gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
        data=create_string_buffer(32*4)
        gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
            0,10,32,1,0x1908,0x1401,data)
        far,near,raw=[data.raw[i::4] for i in range(3)]
        if key in ('checker','stripes'):
            span=lambda b:max(b[2:-2])-min(b[2:-2])
            print(key,'contrast raw/near/far',span(raw),span(near),span(far))
            assert span(raw)==255 and 0<span(far)<span(near)<255
        elif key=='edge':
            assert far[2:15]==raw[2:15] and far[17:30]==raw[17:30]
            assert 0<far[15]<far[16]<255
        else:
            assert far[15]==raw[15]==0
    print('Edge and invalid-neighbor checks passed')
