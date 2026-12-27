"""Exercise the actual GLSL ephemeris and projection in Mesa, with no client."""
from ctypes import c_float, c_int, c_uint, c_void_p, create_string_buffer
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_sky import context, gl, linked, sources

vertex = '#version 330 compatibility\nvoid main() { gl_Position = gl_Vertex; }'
fragment = sources(2, 2)[1].split('void main()')[0] + """
void main() {
    float a = gl_FragCoord.x * (2.0 * vesperPi / 128.0);
    vec3 sun = vec3(cos(a), sin(a), 0.0);
    vec3 noon = vec3(0,1,0);
    vec3 moon = vesperMoon(noon, 4, 6000);
    vec3 dark = vesperMoon(-noon, 40, 18000);
    float partial = vesperSolarCoverage(noon, normalize(vec3(vesperSunRadius,1,0)));
    bool rotation = length(vesperToStars(sun)*sun-noon) < 0.00001;
    bool solar = vesperSolarCoverage(noon, moon) > 0.999 &&
                 vesperSolarCoverage(noon, vesperMoon(noon,12,6000)) == 0.0 &&
                 partial > 0.3 && partial < 0.6;
    bool lunar = length(dark-noon) + vesperMoonRadius < 0.012 &&
                 length(vesperMoon(-noon,0,18000)-noon) > 0.021 + vesperMoonRadius;
    bool cycle = length(vesperMoon(sun,72,0)-vesperMoon(sun,0,0)) < 0.00001 &&
                 length(vesperMoon(sun,71,23999)-vesperMoon(sun,0,0)) < 0.0001;
    skyColor = vec4(rotation, solar, lunar, cycle);
}
"""

with context(128, 1), linked(vertex, fragment) as program:
    gl('UseProgram', None, c_uint)(program)
    gl('Rectf', None, c_float, c_float, c_float, c_float)(-1, -1, 1, 1)
    data = create_string_buffer(128 * 4)
    gl('ReadPixels', None, c_int, c_int, c_int, c_int, c_uint, c_uint, c_void_p)(
        0, 0, 128, 1, 0x1908, 0x1401, data)
    for i, value in enumerate(data.raw):
        if value != 255:
            raise AssertionError((i // 4, ('sky rotation', 'solar', 'lunar', 'wrap')[i % 4]))
    gl('UseProgram', None, c_uint)(0)
    print('Sky rotation, eclipse geometry and cycle continuity passed for 128 directions')
