"""Run both actual shaft passes with independent camera and solar depth fields."""
from ctypes import c_float, c_char_p, c_int, c_uint, c_void_p, c_ubyte
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import ROOT, context, expand, gl, linked

vs = """#version 330 compatibility
out vec2 uv;
void main() { uv=vec2(.5); gl_Position=gl_Vertex; }
"""

def texture(unit, data):
    gl('ActiveTexture', None, c_uint)(0x84C0 + unit)
    gl('BindTexture', None, c_uint, c_uint)(0x0DE1, unit+1)
    for param in (0x2800, 0x2801):
        gl('TexParameteri', None, c_uint, c_uint, c_int)(0x0DE1, param, 0x2600)
    gl('TexImage2D', None, c_uint,c_int,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
        0x0DE1, 0, 0x822E, 64, 64, 0, 0x1903, 0x1406, (c_float*4096)(*data))

def run(program):
    gl('UseProgram', None, c_uint)(program)
    def loc(name):
        return gl('GetUniformLocation', c_int, c_uint, c_char_p)(program, name.encode())
    for name, unit in [('colortex0',0), ('depthtex0',1), ('depthtex1',2),
                       ('shadowtex0',3), ('shadowtex1',3), ('shadowcolor0',4)]:
        gl('Uniform1i', None, c_int, c_int)(loc(name), unit)
    projection = (1,0,0,0, 0,1,0,0, 0,0,-1,-1, 0,0,-2,0)
    inverse = (1,0,0,0, 0,1,0,0, 0,0,0,-.5, 0,0,-1,.5)
    identity = (1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1)
    shadow = (.02,0,0,0, 0,.02,0,0, 0,0,.02,0, 0,0,0,1)
    for name, values in [('gbufferProjection',projection), ('gbufferProjectionInverse',inverse),
                         ('gbufferModelViewInverse',identity), ('shadowModelView',identity),
                         ('shadowProjection',shadow)]:
        gl('UniformMatrix4fv', None, c_int,c_int,c_ubyte,c_void_p)(loc(name),1,0,(c_float*16)(*values))
    gl('Uniform3f', None, c_int,c_float,c_float,c_float)(loc('sunPosition'), .2,.18,-1.)
    gl('Uniform2i', None, c_int,c_int,c_int)(loc('eyeBrightnessSmooth'), 0,240)
    texture(0, [0.]*4096)
    texture(4, [0.]*4096)  # red-only texture, alpha defaults to sky exposure 1
    def draw(mask, depth):
        # The centre of the viewing ray always hits the same surface at 10 m.
        camera = [(.9 if (x==32 and y==32) or mask(x,y) else 1.)
                  for y in range(64) for x in range(64)]
        texture(1, camera)
        texture(2, camera)
        texture(3, [depth]*4096)
        gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
        pixels = (c_ubyte*256)()
        gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,64,1,0x1908,0x1401,pixels)
        assert gl('GetError',c_uint)()==0
        return sum(pixels[::4])/64
    masks = [lambda x,y: False, lambda x,y: x==35, lambda x,y: x+y>=69]
    values = [draw(m,.9) for m in masks] + [draw(masks[0],d) for d in (.45,.2)]
    print('open / displaced trunk / diagonal cliff / partial shadow / full shadow:',values,flush=True)
    return values

with context(64,1):
    gl('Disable',None,c_uint)(0x0BD0)
    for steps in [4,6,10,16]:
        path = 'composite.fsh' if steps>=10 else 'composite1.fsh'
        source = expand((ROOT/'world0'/path).read_text())
        source = source.replace('#define VESPER_CLOUD_STEPS 5','#define VESPER_CLOUD_STEPS 0')
        source = source.replace('#define VESPER_SHAFT_STEPS 6',f'#define VESPER_SHAFT_STEPS {steps}')
        with linked(vs,source) as program:
            a,b,c,d,e=run(program)
            assert a==b==c and a>d>e==0, (steps,a,b,c,d,e)
