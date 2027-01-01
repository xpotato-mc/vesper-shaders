"""Exercise the terrain shadow filter on an orthographic depth ramp and a step."""
import math
import sys
from ctypes import POINTER, c_float, c_int, c_uint, c_ubyte, c_void_p
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from check_sky import ROOT, context, expand, gl, linked

N, WIDTH = 128, 512
vs = "#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}"
terrain = expand((ROOT / "world0/gbuffers_terrain.fsh").read_text())
source = terrain[:terrain.index("void main()")].replace(
    "const int shadowMapResolution = 2048;", "const int shadowMapResolution = 128;").replace(
    "const float shadowDistance = 96.0;", "const float shadowDistance = 6.0;")
source += """
void main(){
    float x=(gl_FragCoord.x-256.)/8.*(12./128.);
    float y=(gl_FragCoord.y-8.)/8.*(12./128.);
    vec3 n=TEST_NORMAL;
    vec3 p=vec3(x,y,-dot(n.xy,vec2(x,y))/n.z);
    color=vec4(filteredShadow(shadowCoord(p),n),1.);
}
"""


def check(soft, angle, azimuth):
    fs = source if soft else source.replace("#define VESPER_SOFT", "// hard")
    tilt = math.radians(angle)
    phi = math.radians(azimuth)
    nx, ny = math.sin(tilt)*math.cos(phi), math.sin(tilt)*math.sin(phi)
    nz = math.cos(tilt)
    fs = fs.replace("TEST_NORMAL", f"vec3({nx},{ny},{nz})")
    with linked(vs, fs) as program:
        gl("UseProgram", None, c_uint)(program)
        for name, diag in [(b"shadowModelView", (1,1,1,1)), (b"shadowProjection", (1/6,1/6,-1/128,1))]:
            m = (c_float*16)()
            m[0], m[5], m[10], m[15] = diag
            loc = gl("GetUniformLocation", c_int, c_uint, c_void_p)(program, name)
            gl("UniformMatrix4fv", None, c_int, c_int, c_ubyte, POINTER(c_float))(loc, 1, 0, m)
        # Flat receiver in world space. A nearer caster covers the right half.
        depth = (c_float*(N*N))()
        for j in range(N):
            for i in range(N):
                z = -((i+.5-N/2)*nx+(j+.5-N/2)*ny)*12/N/nz
                depth[j*N+i] = .5 - (z + (1 if i >= N/2 else 0))/256
        gl("TexParameteri", None, c_uint, c_uint, c_int)(0x0DE1, 0x2801, 0x2600)
        gl("TexImage2D", None, c_uint, c_int, c_int, c_int, c_int, c_int, c_uint, c_uint, c_void_p)(
            0x0DE1, 0, 0x822E, N, N, 0, 0x1903, 0x1406, depth)
        gl("Rectf", None, c_float, c_float, c_float, c_float)(-1,-1,1,1)
        buf = (c_ubyte*(WIDTH*16))()
        gl("ReadPixels", None, c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(
            0,0,WIDTH,16,0x1903,0x1401,buf)
        assert gl("GetError", c_uint)() == 0
        left = [v for k,v in enumerate(buf) if k%WIDTH < 232]
        right = [v for k,v in enumerate(buf) if k%WIDTH >= 280]
        print(soft,angle,azimuth,min(left),max(left),max(right))
        return min(left) == 255 and max(right) == 0


with context(WIDTH, 16):
    results = [check(soft, a, b) for soft in (False, True)
               for a,b in [(0,0),(35,0),(50,45),(65,90),(75,20)]]
    assert all(results), "flat receiver self-shadow or missing caster"
