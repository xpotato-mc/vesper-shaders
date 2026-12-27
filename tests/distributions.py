"""Compare both release archives against the source tree, including licensing."""
from pathlib import Path
from zipfile import ZipFile
import json
props = dict(line.split('=', 1) for line in Path('gradle.properties').read_text().splitlines() if '=' in line)
suffix = f"v{props['vesperVersion']}-mc{props['minecraftVersion']}.zip"
for kind, source in [('Shaders','shaderpacks/Vesper'), ('Particles','resourcepacks/Vesper-Particles')]:
    root = Path(source)
    files = {p.relative_to(root).as_posix():p for p in root.rglob('*') if p.is_file()}
    files['LICENSE'] = Path('LICENSE')
    with ZipFile('build/distributions/Vesper-' + kind + '-' + suffix) as z:
        assert sorted(files) == sorted(n for n in z.namelist() if not n.endswith('/'))
        for n, path in files.items():
            assert z.read(n) == path.read_bytes(), n
            if '/particles/' in n and n.endswith('.json'):
                for sprite in json.loads(z.read(n))['textures']:
                    namespace, name = sprite.split(':')
                    assert f'assets/{namespace}/textures/particle/{name}.png' in files
        if kind == 'Particles':
            assert json.loads(z.read('pack.mcmeta'))['pack']['pack_format'] == 34
    print(kind, suffix, len(files))
