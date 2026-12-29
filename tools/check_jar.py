"""Validate distributable JARs with Python 3.11+ (standard library only)."""
import argparse
import json
import re
import tomllib
import zipfile
from pathlib import Path

PRODUCT = "vesper-pacing"
VERSION = r"(?:0|[1-9][0-9]*)"
FORMAT = re.compile(rf"{VERSION}\.{VERSION}\.{VERSION}(?:-(?:dev|alpha|beta|rc)\.[1-9][0-9]*)?")
META = {"fabric": "fabric.mod.json", "neoforge": "META-INF/neoforge.mods.toml"}


def loaders(product):
    return set(META) if product in {"principia-insight", "principia-ambience", "vesper-pacing"} else {"neoforge"}


def validate(paths, product=PRODUCT, tag=None, loader=None):
    required = loaders(product)
    if loader:
        if loader not in required:
            raise ValueError(f"Unsupported loader: {loader}")
        required = {loader}
    seen = set()
    version = None
    mod_id = "xpotato_core" if product == "principia-core" else product.replace("-", "_")
    for path in paths:
        with zipfile.ZipFile(path) as jar:
            matches = [key for name in jar.namelist() for key, meta in META.items() if name == meta]
            if len(matches) != 1:
                raise ValueError(f"{path}: expected one loader descriptor")
            platform = matches[0]
            data = jar.read(META[platform]).decode("utf-8-sig")
            if platform == "fabric":
                info = json.loads(data)
                actual_id = info["id"]
            else:
                info, = tomllib.loads(data)["mods"]
                actual_id = info["modId"]
        current = info["version"]
        if actual_id != mod_id or not FORMAT.fullmatch(current):
            raise ValueError(f"{path}: invalid ID or version: {actual_id} {current}")
        expected = f"{product}-{platform}-1.21.1-{current}.jar"
        if path.name != expected:
            raise ValueError(f"{path}: expected {expected}")
        if platform in seen or (version and current != version):
            raise ValueError(f"{path}: duplicate loader or mixed versions")
        version = current
        seen.add(platform)
    if seen != required:
        raise ValueError(f"Expected {sorted(required)}, got {sorted(seen)}")
    prefix = "pacing-v" if product == "vesper-pacing" else "v"
    if tag is not None and tag != prefix + version:
        raise ValueError(f"Expected tag {prefix}{version}, got {tag}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag")
    parser.add_argument("--loader", choices=META, help="Single build only")
    parser.add_argument("paths", nargs="+", type=Path)
    args = parser.parse_args()
    if args.tag and args.loader:
        parser.error("Release checks require the complete loader set")
    validate(args.paths, tag=args.tag, loader=args.loader)
