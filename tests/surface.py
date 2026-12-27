"""Exercise water normals and direct reflection in the same GL context as the sky."""
from ctypes import c_float, c_int, c_uint, c_void_p, create_string_buffer
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import context, gl, linked, ROOT

vs = '#version 330 compatibility\nvoid main() { gl_Position=gl_Vertex; }'
fs = '#version 330 compatibility\n' + (ROOT/'lib/water.glsl').read_text() + """
layout(location=0) out vec4 result;
void main() {
    vec2 xz=gl_FragCoord.xy*.13;
    vec3 n=vesperWave(xz,0.0);
    vec3 next=vesperWave(xz,1.0);
    vec3 sun=normalize(vec3(1,1,0));
    vec3 ray=reflect(sun,n);
    float specular=vesperReflection(ray,n,sun,0.0).r;
    float rainy=vesperReflection(ray,n,sun,1.0).r;
    float away=vesperReflection(ray,n,normalize(vec3(-1,1,0)),0.0).r;
    result=vec4(abs(length(n)-1.0)<.00001 && n.y>.95,
                distance(n,next)>.000001, specular>rainy+1.0, specular>away+1.0);
}
"""
with context(64,64), linked(vs,fs) as program:
    gl('UseProgram',None,c_uint)(program)
    gl('Rectf',None,c_float,c_float,c_float,c_float)(-1,-1,1,1)
    pixels=create_string_buffer(64*64*4)
    gl('ReadPixels',None,c_int,c_int,c_int,c_int,c_uint,c_uint,c_void_p)(0,0,64,64,0x1908,0x1401,pixels)
    for i,value in enumerate(pixels.raw):
        if value!=255:
            raise AssertionError((i//4,('normal','motion','rain','sun direction')[i%4]))
    gl('UseProgram',None,c_uint)(0)
    print('4096 surface normals, animation and directional highlights passed')
