"""Check Vesper ZIPs against the release source without extracting them."""
import argparse
import json
from pathlib import Path
from zipfile import ZipFile

from check_jar import FORMAT

ROOTS = {"shaders": "shaderpacks/Vesper", "particles": "resourcepacks/Vesper-Particles"}


def verify(paths, tag, root=Path("."), both=False):
    props = dict(line.split("=", 1) for line in (root / "gradle.properties").read_text().splitlines()
                 if "=" in line)
    version = props["vesperVersion"]
    mc = props["minecraftVersion"]
    if not FORMAT.fullmatch(version) or tag != "v" + version or mc != "1.21.1":
        raise ValueError(f"Inconsistent tag or version: {tag}, {version}, Minecraft {mc}")
    allowed = {f"vesper-{kind}-{mc}-{version}.zip": kind for kind in ROOTS}
    seen = set()
    for path in paths:
        kind = allowed.get(path.name)
        if not kind or kind in seen:
            raise ValueError(f"Unexpected or duplicate {path.name}, expected {list(allowed)}")
        seen.add(kind)
        source = root / ROOTS[kind]
        files = {p.relative_to(source).as_posix(): p for p in source.rglob("*") if p.is_file()}
        files["LICENSE"] = root / "LICENSE"
        required = ("shaders/shaders.properties" if kind == "shaders" else "pack.mcmeta")
        if required not in files:
            raise ValueError(f"Missing {required} in source")
        with ZipFile(path) as archive:
            names = [n for n in archive.namelist() if not n.endswith("/")]
            if sorted(names) != sorted(files):
                raise ValueError(f"{path}: missing, extra or duplicate files")
            for name, original in files.items():
                if archive.read(name) != original.read_bytes():
                    raise ValueError(f"{path}: contents differ for {name}")
            if kind == "particles" and json.loads(archive.read("pack.mcmeta"))["pack"]["pack_format"] != 34:
                raise ValueError("Expected pack_format 34")
        print(f"OK {path.name} ({len(files)} files)")
    if not seen or (both and seen != set(ROOTS)):
        raise ValueError("Missing release ZIPs")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--both", action="store_true")
    parser.add_argument("paths", nargs="+", type=Path)
    args = parser.parse_args()
    verify(args.paths, args.tag, args.root, args.both)
