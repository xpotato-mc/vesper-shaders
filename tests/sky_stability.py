"""Test climate steps and camera rotation on matching world rays in Mesa."""
from ctypes import c_float, c_int, c_uint, c_void_p, create_string_buffer
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import ROOT, context, gl, linked, sources

props = (ROOT / 'shaders.properties').read_text()
assert 'uniform.float.vesperAuroraTemperature=smooth(clamp(temperature, 0.12, 0.55), 12.0, 12.0)' in props
vs = '#version 330 compatibility\nvoid main(){gl_Position=gl_Vertex;}'
base = sources(2, 2)[1].split('void main()')[0]
# Simulate Iris SmoothFloat at 60 FPS. Compare one abrupt boundary crossing
# and repeated reversals; each row samples a different northern direction.
fs = """
void main(){
    int x=int(gl_FragCoord.x);
    int day=int(gl_FragCoord.y)%64;
    float h=.27+.028*float((int(gl_FragCoord.y)/64)%16);
    vec3 r=normalize(vec3((float(x)-64.)*.014,h,-1.));
    vec3 sun=vec3(0,-1,0);
    // Add southern nebula, western comet, radiant and both eclipses.
    int region=int(gl_FragCoord.y)/64;
    float u=(float(x)-64.)*.009;
    if(region>=16 && region<20) { day=4; r=normalize(vec3(u,h,1)); }
    if(region>=20 && region<24) { day=19; r=normalize(vec3(-1,h,u)); }
    if(region>=24 && region<28) { day=37; r=normalize(vec3(u,1,-.53)); }
    if(region>=28) {
        day=region<30 ? 4 : 40;
        if(day==4) sun=-sun;
        r=normalize(vec3(.04*u,1,.003*float(region%2)));
    }
    float cold=vesperActivity(day,.12);
    float warm=vesperActivity(day,.55);
    float a=.12, jump=0.;
    for(int i=0;i<240;i++){
        float b=mix(a,i<120 || i%2==0 ? .55 : .12,1.-exp2(-1./72.));
        jump=max(jump,abs(vesperActivity(day,b)-vesperActivity(day,a)));
        a=b;
    }
    float angle=float(x)*.0491;
    mat2 rot=mat2(cos(angle),sin(angle),-sin(angle),cos(angle));
    vec3 back=r;
    back.xz=transpose(rot)*(rot*r.xz);
    int tick=region<16 ? 18000+(x%32) : (region>=28 && day==4 ? 6000 : 18000);
    vec3 direct=vesperSky(r,sun,day,tick,0.);
    vec3 rotated=vesperSky(back,sun,day,tick,0.);
    skyColor=vec4(abs(cold-warm),float(jump<.016),
        float(distance(direct,rotated)<.005),float(!any(isnan(direct))));
}
"""
w,h=128,64*32
with context(w,h):
    for reflected in (False,True):
        code=base.replace('#version 330 compatibility','#version 330 compatibility\n#define VESPER_WATER_RAY') if reflected else base
        with linked(vs,code+fs) as program:
            gl('UseProgram',None,c_uint)(program)
            gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
            data=create_string_buffer(w*h*4)
            gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,w,h,0x1908,0x1401,data)
            raw=data.raw
            print('reflection' if reflected else 'sky', 'samples',w*h,'raw step',max(raw[::4])/255,
                  'failed checks',[raw[i::4].count(0) for i in (1,2,3)])
            assert max(raw[::4])==255
            assert all(min(raw[i::4])==255 for i in (1,2,3))
            gl('UseProgram',None,c_uint)(0)
