"""Check foreground rejection and full occlusion in the shipped SSR march."""
import ctypes as c
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from check_sky import GL as gl, ROOT, checked, context, expand


def src(name):
    return expand((ROOT / name).read_text(encoding="utf8"))


trace=src('world0/gbuffers_water.fsh').split("vec3 waterHit(",1)[1].split("vec3 waterTrace",1)[0]
source="""#version 430 compatibility
layout(local_size_x=1) in;
layout(std430,binding=0) buffer Output {vec4 checks[];};
#define VESPER_WATER_SSR
const int isEyeInWater=0;
#define textureSize(t,m) ivec2(1920,1080)
#define textureLod(t,q,m) sampleMock(t,q)
const int depthtex1=0,colortex4=1;
const mat4 gbufferProjection=mat4(1.,0.,0.,0.,0.,1.,0.,0.,0.,0.,.05,0.,0.,0.,0.,1.);
const mat4 gbufferProjectionInverse=mat4(1.,0.,0.,0.,0.,1.,0.,0.,0.,0.,20.,0.,0.,0.,0.,1.);
int layer;
vec4 sampleMock(int id,vec2 q){
    if(id==1)return vec4(.9,.1,.2,-1.);
    bool nearLeaf=layer==1 && q.y>.41 && q.y<.48;
    float depth=(nearLeaf || layer==2)?.05:.65;
    return vec4(.5-.5*depth);
}
vec3 waterScene(vec2 hit,vec3 color,float distanceToHit,float ripple){return color;}
vec3 waterHit("""+trace+"""
void main(){
  for(layer=0;layer<3;layer++){
    float w;
    vec3 c=waterHit(vec3(0,-.3,-5.),vec3(0,.06,-.8),vec3(0),0.,w,false);
    checks[layer]=vec4(c,w);
  }
}
"""
with context(1, 1):
    shader = gl.glCreateShader(0x91B9)  # GL_COMPUTE_SHADER
    gl.glShaderSource(shader, 1, c.byref(c.c_char_p(source.encode())), None)
    gl.glCompileShader(shader)
    checked("Shader", shader, 0x8B81, "water reflection")
    program = gl.glCreateProgram()
    gl.glAttachShader(program, shader)
    gl.glLinkProgram(program)
    checked("Program", program, 0x8B82, "water reflection")
    gl.glUseProgram(program)

    tex = c.c_uint()
    gl.glGenTextures(1, c.byref(tex))
    gl.glBindTexture(0x806F, tex)
    cells = (c.c_uint * (96 * 120 * 96))()
    gl.glTexImage3D(0x806F, 0, 0x8236, 96, 120, 96, 0, 0x8D94, 0x1405, cells)
    gl.glBindImageTexture(0, tex, 0, 1, 0, 0x88BA, 0x8236)

    out = (c.c_float * 36)()
    buffer = c.c_uint()
    gl.glGenBuffers(1, c.byref(buffer))
    gl.glBindBufferBase(0x90D2, 0, buffer)
    gl.glBufferData(0x90D2, c.sizeof(out), None, 0x88E8)
    gl.glDispatchCompute(1, 1, 1)
    gl.glMemoryBarrier(-1)
    gl.glGetBufferSubData(0x90D2, 0, c.sizeof(out), out)
    assert gl.glGetError() == 0

assert out[3] > .99, list(out)
assert list(out[:4]) == list(out[4:8]), list(out)
assert out[11] == 0, list(out)
print("SSR clear, partial foreground and full occlusion passed")
