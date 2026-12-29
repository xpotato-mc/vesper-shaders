"""Compare both release archives against the source tree, including licensing."""
from pathlib import Path
from zipfile import ZipFile
import json
props = dict(line.split('=', 1) for line in Path('gradle.properties').read_text().splitlines() if '=' in line)
import sys
from tempfile import TemporaryDirectory
from shutil import copyfile
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_packs import verify

tag = 'v' + props['vesperVersion']
suffix = f"{props['minecraftVersion']}-{props['vesperVersion']}.zip"
dist = Path('build/distributions')
packs = [p for p in dist.iterdir() if p.suffix.lower() == '.zip' and p.name != 'LightProbe.zip']
verify(packs, tag, both=True)


def reject(paths, candidate=tag, both=False):
    try:
        verify(paths, candidate, both=both)
    except ValueError:
        return
    raise AssertionError(f"Unexpectedly accepted {paths} for {candidate}")


shaders = dist / ('vesper-shaders-' + suffix)
particles = dist / ('vesper-particles-' + suffix)
verify([shaders], tag)
reject([shaders], both=True)
reject([particles], 'v0.0.0-invalid')
reject([particles, particles])
with TemporaryDirectory() as tmp:
    wrong = Path(tmp) / 'Vesper-Particles-v0.3.4-mc1.21.1.zip'
    reject([copyfile(particles, wrong)])
    reject([copyfile(shaders, Path(tmp) / particles.name)])

with ZipFile(particles) as z:
    for n in z.namelist():
        if '/particles/' in n and n.endswith('.json'):
            for sprite in json.loads(z.read(n))['textures']:
                namespace, name = sprite.split(':')
                assert f'assets/{namespace}/textures/particle/{name}.png' in z.namelist()

# Iris 1.8.12 parses clear colors before GLSL compilation and indexes all four
# tokens even when a GLSL scalar splat was used. Check the shipped sources.
import re
clear_colors = {}
for path in Path('shaderpacks/Vesper/shaders').rglob('*'):
    if path.suffix not in {'.glsl', '.fsh', '.vsh'}:
        continue
    for key, expr in re.findall(r'const\s+vec4\s+(\w+ClearColor)\s*=\s*([^;]+);', path.read_text()):
        value = re.fullmatch(r'vec4\(([^()]+)\)', expr.strip())
        assert value, (path, key, expr)
        rgba = tuple(float(x) for x in value[1].split(','))
        assert len(rgba) == 4, (path, key, 'Iris requires explicit RGBA', rgba)
        clear_colors[key] = rgba
assert clear_colors['colortex2ClearColor'] == (0., 0., 0., 0.)

# Preserve Iris's symbolic format directive even if the GLSL path changes.
composite = Path('shaderpacks/Vesper/shaders/world0/composite.fsh').read_text()
# The format declarations now live in the shared shaft program.
include = '#include "/lib/shafts.glsl"'
assert include in composite and 'RENDERTARGETS: 5' in composite
assert '#define VESPER_SHAFT_PREFILTER' in composite
root = Path('shaderpacks/Vesper/shaders')
resolve = (root/'world0/composite1.fsh').read_text()
assert include in resolve and 'RENDERTARGETS: 0' in resolve
assert 'VESPER_SHAFT_PREFILTER' not in resolve
assert 'size.buffer.colortex5=0.5 0.5' in (root/'shaders.properties').read_text().splitlines()
composite = composite.replace(include, (root/'lib/shafts.glsl').read_text())
assert re.search(r'^const int colortex5Format\s*=\s*RGBA16F\s*;', composite, re.M)
assert re.search(r'^const int colortex0Format\s*=\s*RGBA16F\s*;', composite, re.M)
assert re.search(r'^const int RGBA16F\s*=\s*34842\s*;', composite, re.M)

world = Path('shaderpacks/Vesper/shaders/world0')
deferred = (world/'deferred.fsh').read_text()
water = (world/'gbuffers_water.fsh').read_text()
assert 'RENDERTARGETS: 0,4' in deferred and 'colortex4Format = RGBA16F' in deferred
assert 'textureLod(colortex4,' in water and 'colortex3' not in water
assert 'reflected.a<-.99' in water and 'opaque=vec4(color.rgb,-1.' in deferred
particles = Path('resourcepacks/Vesper-Particles/assets/minecraft/particles')
for name, total in [('bubble',4), ('underwater',4), ('bubble_column_up',2), ('current_down',2)]:
    sprites = json.loads((particles/(name+'.json')).read_text())['textures']
    assert len(sprites) == total and sprites.count('minecraft:vesper_clear') == total-1
