"""Exercise the shipped grid writer and lamp DDA using Mesa's desktop compute support."""
import ctypes as c
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from check_sky import GL as gl, ROOT, checked, context, expand


def src(name):
    return expand((ROOT / name).read_text(encoding="utf8"))


# One invocation writes duplicate vertices, then reads from separated receivers.
# The last lamp is two vertical grid cells above its receiver.
writer=src("world0/shadow.vsh").split("void recordBlock",1)[1].split("#endif",1)[0]
source="""#version 430 compatibility
layout(local_size_x=1) in;
const vec3 cameraPosition=vec3(0.);
const vec4 at_midBlock=vec4(0.);
layout(std430,binding=0) buffer Output {vec4 checks[];};
"""+src('lib/grid.glsl')+"\nvoid recordBlock"+writer+src("lib/occlusion.glsl")+"""
void main(){
    for(int i=0;i<5;i++){
        vec3 p=vec3(-32.5+float(i)*16.,-.5,-.5);
        vec3 stepDir=i==4?vec3(0,1,0):vec3(1,0,0);
        if(i!=0){
            recordBlock(p+stepDir*5.,i==4?10007:10005);
            recordBlock(p+stepDir*5.,i==4?10007:10005);
        }
        if(i>=2)recordBlock(p+stepDir*2.,i==3?10114:10009);
        memoryBarrierImage();
        vec3 fire;
        vec3 result=lampFilter(p,stepDir,false,false,fire);
        checks[i]=vec4(result,length(fire));
    }
}
"""

with context(1, 1):
    shader = gl.glCreateShader(0x91B9)  # GL_COMPUTE_SHADER
    gl.glShaderSource(shader, 1, c.byref(c.c_char_p(source.encode())), None)
    gl.glCompileShader(shader)
    checked("Shader", shader, 0x8B81, "lamp grid")
    program = gl.glCreateProgram()
    gl.glAttachShader(program, shader)
    gl.glLinkProgram(program)
    checked("Program", program, 0x8B82, "lamp grid")
    gl.glUseProgram(program)

    tex = c.c_uint()
    gl.glGenTextures(1, c.byref(tex))
    gl.glBindTexture(0x806F, tex)
    cells = (c.c_uint * (96 * 120 * 96))()
    gl.glTexImage3D(0x806F, 0, 0x8236, 96, 120, 96, 0, 0x8D94, 0x1405, cells)
    gl.glBindImageTexture(0, tex, 0, 1, 0, 0x88BA, 0x8236)

    out = (c.c_float * 20)()
    buffer = c.c_uint()
    gl.glGenBuffers(1, c.byref(buffer))
    gl.glBindBufferBase(0x90D2, 0, buffer)
    gl.glBufferData(0x90D2, c.sizeof(out), None, 0x88E8)
    gl.glDispatchCompute(1, 1, 1)
    gl.glMemoryBarrier(-1)
    gl.glGetBufferSubData(0x90D2, 0, c.sizeof(out), out)
    assert gl.glGetError() == 0

# Visibility RGB and fire intensity from rc.8, including distance falloff.
expected = [(1, 1, 1, 0), (1, 1, 1, 0), (.19633, .19633, .19633, 0),
            (.98489, .37298, .33521, 0), (.19633, .19633, .19633, 0)]
for i, values in enumerate(expected):
    actual = out[4*i:4*i+4]
    assert max(abs(x-y) for x, y in zip(actual, values)) < .0001, (i, actual)
print("Lamp grid: empty, clear, opaque, stained glass and buried fire passed")
