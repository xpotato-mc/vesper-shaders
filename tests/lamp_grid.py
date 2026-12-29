"""Exercise the shipped grid writer and lamp DDA using Mesa's desktop compute support."""
import ctypes as c
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from check_sky import GL as gl, ROOT, checked, context, expand


def src(name):
    return expand((ROOT / name).read_text(encoding="utf8"))


# Duplicate keys silently override other material assignments in Iris.
blocks = {}
for line in (ROOT / 'block.properties').read_text().splitlines():
    if line.startswith('block.'):
        key, values = line.split('=', 1)
        assert key not in blocks, key
        blocks[key] = values.split()
for name, expected_id in [('chain:axis=y', 10010), ('soul_lantern:hanging=true', 10011),
                          ('soul_torch', 10012), ('soul_wall_torch', 10012),
                          ('soul_lantern:hanging=false', 10012), ('lantern:hanging=true', 10013),
                          ('lantern:hanging=false', 10005)]:
    assert [k for k, v in blocks.items() if 'minecraft:' + name in v] == [f'block.{expected_id}']
assert not {'minecraft:lantern', 'minecraft:soul_lantern'}.intersection(sum(blocks.values(), []))

# One invocation writes duplicate vertices, then reads from separated receivers.
# The last lamp is two vertical grid cells above its receiver.
writer=src("world0/shadow.vsh").split("void recordBlock",1)[1].split("#endif",1)[0]
# Inject a known hanging anchor into the shipped sway function.
wind = src("lib/wind.glsl").split("uniform vec3 vesperAmbienceWind;", 1)[1]
wind = wind.replace("uniform vec4 vesperAnchor0, vesperTilt0;", """
const vec4 vesperAnchor0=vec4(0,1,0,2), vesperTilt0=vec4(.3,.2,0,0);
""").replace("gl_MultiTexCoord0", "vec4(0.)")
source="""#version 430 compatibility
layout(local_size_x=1) in;
const vec3 cameraPosition=vec3(0.);
const vec4 at_midBlock=vec4(0.);
layout(std430,binding=0) buffer Output {vec4 checks[];};
vec4 mc_Entity;
const vec2 mc_midTexCoord=vec2(0.);
const vec3 vesperAmbienceWind=vec3(0.);
const float frameTimeCounter=0.,rainStrength=0.;
"""+wind+src('lib/grid.glsl')+"\nvoid recordBlock"+writer+src("lib/occlusion.glsl")+"""
void main(){
    for(int i=0;i<5;i++){
        mc_Entity.x=float(i==4?10005:10010+i);
        checks[10+i]=vec4(sway(vec3(0.)),1.);
    }
    // Four wall torches, both within a cell and across snapped boundaries.
    const vec3 dirs[4]=vec3[4](vec3(1,0,0),vec3(0,0,1),vec3(-1,0,0),vec3(0,0,-1));
    for(int j=0;j<4;j++){
        vec3 post=vec3(-43.5+24.*float(j)+float(j%2)*4.,2.5,-35.5);
        recordBlock(post,10006);
        for(int k=0;k<4;k++)recordBlock(post+dirs[k],j<2?10005:10012);
        memoryBarrierImage();
        for(int k=0;k<4;k++){
            vec3 f,c,n=dirs[k];
            float wall=lampFilter(post+n*.5,n,true,false,f,c).r;
            float tint=c.r;
            float ground=lampFilter(post+n*3.+vec3(0,-1.5,0),vec3(0,1,0),false,true,f,c).r;
            checks[15+j*4+k]=vec4(wall,ground,tint,c.r);
        }
    }
    // Rotate a quadrant of ground receivers around the four-torch post.
    for(int i=0;i<256;i++){
        vec2 xy=(vec2(i%16,i/16)+.5)*.375;
        vec4 rotated;
        for(int k=0;k<4;k++){
            vec3 f,c;
            vec3 p=vec3(-43.5,2.5,-35.5)+vec3(xy.x,-2.5,xy.y);
            rotated[k]=lampFilter(p,vec3(0,1,0),false,true,f,c).r;
            xy=vec2(-xy.y,xy.x);
        }
        checks[31+i]=rotated;
    }
    // Same slice, different colours, including the high bit (x=7,y=3).
    vec3 mixed=vec3(38.5,3.5,35.5);
    recordBlock(mixed,10005);
    recordBlock(mixed+vec3(1,0,0),10012);
    memoryBarrierImage();
    vec3 heat,bluePart;
    vec3 mixedPass=lampFilter(mixed+vec3(.5,0,-2),vec3(0,0,1),true,false,heat,bluePart);
    checks[287]=vec4(mixedPass,bluePart.r);
    vec3 origin=vec3(.5,.5,32.5);
    ivec3 cell=ivec3(gridPos(origin))/cellSize;
    recordBlock(origin,10010);
    memoryBarrierImage();
    checks[9].x=float(imageLoad(vesperGrid,columnMask(cell.xz)).r);
    recordBlock(origin,10011);
    recordBlock(origin+vec3(1,0,0),10013);
    memoryBarrierImage();
    checks[9].yzw=vec3(imageLoad(vesperGrid,lampBase+cell+soulOffset).r,
                      imageLoad(vesperGrid,lampBase+cell).r,
                      imageLoad(vesperGrid,lampBase+cell+ivec3(48,0,0)).r);
    for(int i=0;i<9;i++){
        vec3 p=vec3(-64.5+float(i)*16.,-.5,-.5);
        vec3 stepDir=i==4?vec3(0,1,0):vec3(1,0,0);
        if(i>0 && i<5){
            recordBlock(p+stepDir*5.,i==4?10007:10005);
            recordBlock(p+stepDir*5.,i==4?10007:10005);
        }
        if(i>=2 && i<5)recordBlock(p+stepDir*2.,i==3?10114:10009);
        if(i>=5)recordBlock(p+stepDir*3.,10012);
        if(i==6)recordBlock(p+stepDir,10006);
        if(i==7)recordBlock(p+vec3(3.,0.,-1.),10005);
        if(i==8)recordBlock(p+stepDir,10114);
        memoryBarrierImage();
        vec3 fire,cold;
        vec3 result=lampFilter(p,stepDir,false,false,fire,cold);
        checks[i]=vec4(i>=5?cold:result,length(fire));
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

    out = (c.c_float * (124+1024+4))()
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
# Both hanging lanterns must follow the chain. Standing lights stay put.
assert abs(out[40]) > .1
assert out[40:44] == out[44:48] == out[52:56]
assert out[48:51] == out[56:59] == [0., 0., 0.]
assert out[36] == out[39] == 0 and min(out[37:39]) > 0, list(out)
assert min(out[20:23]) > .999, list(out)
assert max(out[24:27]) < .001, list(out)
assert .4 < out[28] < .6, list(out)
assert out[32] > out[33] > out[34] > 0, list(out)
print("Soul lamps: clear, blocked, mixed and filtered passed")
print("Lamp grid: empty, clear, opaque, stained glass and buried fire passed")


for j in range(4):
    rows=[out[i:i+4] for i in range(60+j*16,76+j*16,4)]

    for wall,ground,tint,cold in rows:
        assert wall>.4 and ground>.4
        assert abs(tint-(wall if j>=2 else 0))<1e-5
        assert abs(cold-(ground if j>=2 else 0))<1e-5
        assert abs(wall-out[60])<1e-5 and abs(ground-out[61])<1e-5

area=[out[i:i+4] for i in range(124,1148,4)]
print('ground',min(min(row) for row in area),max(max(row)-min(row) for row in area))
assert all(min(row)>.9999 and max(row)-min(row)<.0001 for row in area)
assert min(out[-4:-1])>.999 and abs(out[-1]-.5)<.0001
