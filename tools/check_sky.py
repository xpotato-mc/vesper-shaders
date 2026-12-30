#!/usr/bin/env python3
"""Headless GLSL check for Vesper. Requires Python 3 and Mesa libGL/libEGL on Linux."""
import argparse
from contextlib import contextmanager
from ctypes import (CDLL, byref, c_char_p, c_float, c_int, c_uint, c_ubyte, c_void_p,
                    create_string_buffer, POINTER)
from itertools import product
import math
import os
import struct
import zlib
from pathlib import Path
import re

os.environ.setdefault("LIBGL_ALWAYS_SOFTWARE", "1")
EGL = CDLL("libEGL.so.1")
GL = CDLL("libGL.so.1")
ROOT = Path(__file__).resolve().parents[1] / "shaderpacks/Vesper/shaders"


def bind(library, name, result, *types):
    function = getattr(library, name)
    function.restype = result
    function.argtypes = types
    return function


def egl(name, result, *types):
    call = bind(EGL, 'egl' + name, result, *types)

    def wrapped(*args):
        value = call(*args)
        if not value:
            raise RuntimeError(f"egl{name} failed (EGL error {EGL.eglGetError():#x})")
        return value
    return wrapped


def gl(name, result, *types):
    return bind(GL, 'gl' + name, result, *types)


def attrs(*items):
    return (c_int * (len(items) + 1))(*items, 0x3038)  # EGL_NONE


@contextmanager
def context(width, height):
    ptr = c_void_p
    # EGL_PLATFORM_SURFACELESS_MESA. No X11/Wayland connection required.
    display = egl('GetPlatformDisplay', ptr, c_uint, ptr, ptr)(0x31DD, None, None)
    egl('Initialize', c_uint, ptr, ptr, ptr)(display, None, None)
    ctx = surface = None
    current = egl('MakeCurrent', c_uint, ptr, ptr, ptr, ptr)
    try:
        egl('BindAPI', c_uint, c_uint)(0x30A2)  # desktop OpenGL
        config, count = ptr(), c_int()
        # Pbuffer, OpenGL, RGBA8
        layout = attrs(0x3033, 1, 0x3040, 8, 0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8)
        egl('ChooseConfig', c_uint, ptr, ptr, ptr, c_int, ptr)(
            display, layout, byref(config), 1, byref(count))
        if count.value != 1:
            raise RuntimeError("No EGL pbuffer configuration for desktop OpenGL")
        surface = egl('CreatePbufferSurface', ptr, ptr, ptr, ptr)(
            display, config, attrs(0x3057, width, 0x3056, height))
        # GLSL 330 compatibility uses fixed-function attributes, unavailable on a core context.
        ctx = egl('CreateContext', ptr, ptr, ptr, ptr, ptr)(
            display, config, None, attrs(0x3098, 3, 0x30FB, 3, 0x30FD, 2))
        current(display, surface, surface, ctx)
        info = gl('GetString', c_char_p, c_uint)
        print(info(0x1F02).decode(), info(0x1F01).decode())
        yield
    finally:
        if ctx:
            current(display, None, None, None)
            egl('DestroyContext', c_uint, ptr, ptr)(display, ctx)
        if surface:
            egl('DestroySurface', c_uint, ptr, ptr)(display, surface)
        egl('Terminate', c_uint, ptr)(display)


def checked(kind, handle, param, label):
    status = c_int()
    get = gl('Get' + kind + 'iv', None, c_uint, c_uint, POINTER(c_int))
    get(handle, param, byref(status))
    if not status.value:
        get(handle, 0x8B84, byref(status))  # GL_INFO_LOG_LENGTH
        log = create_string_buffer(max(1, status.value))
        gl('Get' + kind + 'InfoLog', None, c_uint, c_int, c_void_p, c_void_p)(
            handle, len(log), None, log)
        raise RuntimeError(f"{label}\n{log.value.decode(errors='replace')}")


@contextmanager
def linked(vertex, fragment):
    program = gl('CreateProgram', c_uint)()
    try:
        for kind, source, label in ((0x8B31, vertex, "vertex"), (0x8B30, fragment, "fragment")):
            shader = gl('CreateShader', c_uint, c_uint)(kind)
            try:
                data = c_char_p(source.encode())
                gl('ShaderSource', None, c_uint, c_int, POINTER(c_char_p), c_void_p)(
                    shader, 1, byref(data), None)
                gl('CompileShader', None, c_uint)(shader)
                checked('Shader', shader, 0x8B81, label)
                gl('AttachShader', None, c_uint, c_uint)(program, shader)
            finally:
                gl('DeleteShader', None, c_uint)(shader)
        gl('LinkProgram', None, c_uint)(program)
        checked('Program', program, 0x8B82, "link")
        yield program
    finally:
        gl('DeleteProgram', None, c_uint)(program)


def expand(source):
    return re.sub(r'^#include "/(lib/[a-z]+[.]glsl)"$', lambda m: expand((ROOT/m[1]).read_text(encoding='utf8')),
                  source, flags=re.MULTILINE)


def check_world():
    shaders = ROOT / "world0"
    profiles = [s for s in (ROOT/'shaders.properties').read_text().splitlines() if s.startswith('profile.')]
    assert len(profiles)==4
    for profile in profiles + ['custom=VESPER_CLOUD_STEPS:0 VESPER_SHAFT_STEPS:4']:
        options = [kv.partition(':') for kv in profile.split('=')[1].split()]
        for vs in sorted(shaders.glob('*.vsh')):
            sources = []
            for path in [vs, vs.with_suffix('.fsh')]:
                # Compile the Minecraft branch without injecting texture format symbols.
                source = expand(path.read_text()).replace("#version 330 compatibility", "#version 330 compatibility\n#define MC_VERSION 12101\n#define IRIS_FEATURE_CUSTOM_IMAGES", 1)
                for key, sep, value in options:
                    if not sep:
                        name = key.lstrip('!')
                        flag = '' if key.startswith('!') else '#define ' + name
                        source = re.sub(rf'^(?://)?#define {name}$', flag, source, flags=re.MULTILINE)
                        continue
                    pattern = rf'^(#define {key} |const (?:int|float) {key} = )[0-9.]+'
                    source = re.sub(pattern, lambda m:m[1]+value, source, flags=re.MULTILINE)
                sources.append(source)
            try:
                with linked(*sources):
                    pass
            except RuntimeError as exc:
                raise RuntimeError(f"{profile} {vs.stem}") from exc
    print('Vesper world programs linked for four profiles and a cloud-free override')


def sources(layers, samples):
    programs = [(ROOT / f'world0/gbuffers_skybasic.{ext}').read_text(encoding='utf8')
                for ext in ('vsh', 'fsh')]
    if '#include "/lib/sky.glsl"' not in programs[1]:
        raise ValueError("Missing /lib/sky.glsl in sky fragment program")
    programs = [expand(code) for code in programs]
    for option, value in [('VESPER_STAR_LAYERS', layers), ('VESPER_SKY_SAMPLES', samples)]:
        pattern = re.compile(rf'^(\s*#define\s+{option}\s+)\d+\b', re.MULTILINE)
        if not any(pattern.search(p) for p in programs):
            raise ValueError(f"Missing option {option}")
        programs = [pattern.sub(lambda m: m[1] + str(value), p) for p in programs]
    return programs


def write_png(path, width, height, pixels):
    """Pack framebuffer rows, lower left first, as an RGB PNG."""
    def chunk(name, data):
        return struct.pack('>I', len(data)) + name + data + struct.pack('>I', zlib.crc32(name + data))

    stride = 3 * width
    rows = b''.join(b'\0' + pixels[i:i + stride]
                    for i in range((height - 1) * stride, -1, -stride))
    header = struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header)
                     + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))


def render(program, directory, width, height):
    """Synthetic camera and sun vectors, no Minecraft sky geometry or client post-processing."""
    def location(name):
        return gl('GetUniformLocation', c_int, c_uint, c_char_p)(program, name.encode())

    def matrix(name, values):
        gl('UniformMatrix4fv', None, c_int, c_int, c_ubyte, POINTER(c_float))(
            location(name), 1, 0, (c_float * 16)(*values))

    use = gl('UseProgram', None, c_uint)
    use(program)
    scalar = gl('Uniform1f', None, c_int, c_float)
    integer = gl('Uniform1i', None, c_int, c_int)
    vector = gl('Uniform3f', None, c_int, c_float, c_float, c_float)
    # Supply the same periodic corner samples as Iris for cloud rendering.
    lattice = (ROOT / 'lattice.bin').read_bytes()
    assert len(lattice) == 64 * 64 * 16
    gl('TexParameteri', None, c_uint, c_uint, c_int)(0x0DE1, 0x2801, 0x2600)
    gl('TexImage2D', None, c_uint, c_int, c_int, c_int, c_int, c_int, c_uint, c_uint, c_void_p)(
        0x0DE1, 0, 0x8814, 64, 64, 0, 0x1908, 0x1406, lattice)
    vector(location('cameraPosition'), 0, 70, 0)
    scalar(location('viewWidth'), width)
    scalar(location('viewHeight'), height)
    gl('PixelStorei', None, c_uint, c_int)(0x0D05, 1)  # GL_PACK_ALIGNMENT
    gl('Disable', None, c_uint)(0x0BD0)  # GL_DITHER
    directory.mkdir(exist_ok=True, parents=True)
    # name, day, ticks, pitch, world sun elevation, rain, fog
    cases = [
        ('day', 1, 6000, 33, 56, 0, (.77, .85, .96)),
        ('dusk', 1, 12000, 24, 3, 0, (.76, .45, .34)),
        ('aurora', 9, 18000, 34, -90, 0, (.05, .06, .11)),
        ('fireball', 13, 18009, 34, -90, 0, (.05, .06, .11)),
        ('night', 1, 18000, 38, -90, 0, (.05, .06, .11)),
        ('rain', 1, 6000, 28, 90, 1, (.44, .47, .5)),
        ('overcast', 1, 6000, 90, 90, .6, (.44, .47, .5)),
        ('solar', 4, 6000, 90, 90, 0, (.32, .37, .42)),
        ('lunar', 40, 18000, 90, -90, 0, (.05, .06, .11)),
    ]
    cases += [('front', *cases[0][1:]), ('local_rain', *cases[5][1:])]
    baseline={}
    for name, day, ticks, pitch, elevation, rain, fog in cases:
        if name in ('front','local_rain'):
            uniform=gl('Uniform4f',None,c_int,c_float,c_float,c_float,c_float)
            uniform(location('vesperHorizon0'), .8,.45,0,0)
            uniform(location('vesperHorizon2'), .8,.45,0,0)
        # Zoom for the eclipse checks, keep a 70 degree field for ordinary views.
        fov = 2 if name in ('solar', 'lunar') else 70
        scale = math.tan(math.radians(fov * .5))
        matrix('gbufferProjectionInverse', [
            scale * width / height, 0, 0, 0, 0, scale, 0, 0, 0, 0, 0, -5, 0, 0, -1, 5])
        angle = math.radians(pitch)
        c, s = math.cos(angle), math.sin(angle)
        matrix('gbufferModelViewInverse', [0, 0, 1, 0, -s, c, 0, 0, -c, -s, 0, 0, 0, 0, 0, 1])
        if name in ('aurora', 'fireball'):
            matrix('gbufferModelViewInverse', [1,0,0,0, 0,c,s,0, 0,-s,c,0, 0,0,0,1])
        sun = math.radians(elevation - pitch)
        vector(location('sunPosition'), 0, math.sin(sun), -math.cos(sun))
        vector(location('fogColor'), *fog)
        scalar(location('rainStrength'), rain)
        integer(location('worldDay'), day)
        integer(location('worldTime'), ticks)
        integer(location('isEyeInWater'), 0)
        gl('Rectf', None, c_float, c_float, c_float, c_float)(-1, -1, 1, 1)
        pixels = create_string_buffer(width * height * 3)
        gl('ReadPixels', None, c_int, c_int, c_int, c_int, c_uint, c_uint, c_void_p)(
            0, 0, width, height, 0x1907, 0x1401, pixels)
        error = gl('GetError', c_uint)()
        if error:
            raise RuntimeError(f"{name} rendering failed (GL error {error:#x})")
        if pixels.raw == pixels.raw[:3] * (width * height):
            raise RuntimeError(f"{name} produced a flat colour")
        if name in ('rain', 'overcast'):
            # Cool grey is expected, even in gaps and directly towards the sun.
            rgb = pixels.raw
            if max(b - r for r, b in zip(rgb[0::3], rgb[2::3])) > 18:
                raise RuntimeError(f"{name} exposed blue sky or blue cloud shading")
        if name in ('day','rain'):
            baseline[name]=pixels.raw
        if name=='local_rain' and pixels.raw!=baseline['rain']:
            raise RuntimeError('Distant curtain visible in local rain')
        if name=='front':
            # Lower sky, looking east. Check the curtain below the bulk of the clouds.
            row=3*width
            delta=[a-b for a,b in zip(baseline['day'][row*55:row*95],pixels.raw[row*55:row*95])]
            if max(delta)<20:
                raise RuntimeError('Distant rain missing below cloud deck')
            # Average vertically to isolate persistent narrow stripes from cloud detail.
            columns=[sum(pixels.raw[y*row+3*x] for y in range(70,90))/20
                     for x in range(280,750)]
            ripple=sum(abs(a-b) for a,b in zip(columns,columns[4:]))/(len(columns)-4)
            if ripple>1.4:
                raise RuntimeError(f'Excessive vertical rain banding: {ripple:.2f}')
        write_png(directory / (name + '.png'), width, height, pixels.raw)
    use(0)
    print(f"Saved {len(cases)} synthetic camera views to {directory}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--render-dir", type=Path, help="save BALANCED sky frames with synthetic uniforms")
    args = parser.parse_args()
    size = (960, 540) if args.render_dir else (1, 1)
    with context(*size):
        check_world()
        vs, fs = sources(2, 2)
        # Test both the pass-through path and Iris stage macros without relying on a game installation.
        with linked(vs, fs.replace("#define VESPER_SKY\n", "")):
            pass
        disabled = fs.replace('#define VESPER_AURORA 1', '#define VESPER_AURORA 0')
        for key in ('SHOWERS','FIREBALLS','METEORS','VENUS','TWINKLE','STORM','CORONA','COMET','NEBULA'):
            disabled = disabled.replace('#define VESPER_'+key+'\n', '')
        with linked(vs, disabled):
            pass
        with linked(vs, fs.replace('#define VESPER_AURORA 1', '#define VESPER_AURORA 2')):
            pass
        stages = "#define MC_RENDER_STAGE_SUNSET 2\n#define MC_RENDER_STAGE_CUSTOM_SKY 3\n"
        with linked(vs, fs.replace("#define VESPER_SKY\n", stages + "#define VESPER_SKY\n")):
            pass
        for layers, samples in product(range(1, 5), (1, 2, 4, 8)):
            try:
                with linked(*sources(layers, samples)) as program:
                    if args.render_dir and layers == samples == 2:
                        render(program, args.render_dir, *size)
            except RuntimeError as exc:
                raise RuntimeError(f"layers={layers}, samples={samples}") from exc
        print("Vesper sky GLSL compile + link passed for all 16 combinations")


if __name__ == '__main__':
    main()
