import json
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from check_jar import FORMAT, META, validate


class JarTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def make(self, loader, version="1.0.0", product="vesper-pacing", mod_id="vesper_pacing"):
        path = self.root / f"{product}-{loader}-1.21.1-{version}.jar"
        with ZipFile(path, "w") as jar:
            content = json.dumps(dict(id=mod_id, version=version)) if loader == "fabric" else (
                f'[[mods]]\nmodId="{mod_id}"\nversion="{version}"\n')
            jar.writestr(META[loader], content)
        return path

    def test_versions(self):
        for suffix in ("", "-dev.1", "-alpha.2", "-beta.3", "-rc.4"):
            self.assertRegex("1.2.3" + suffix, FORMAT.pattern + r"\Z")
        for bad in ("v1.2.3", "1.2.3-dev", "1.2.3-rc.0", "1.2.3-beta.01", "1.2.3-dev.1-wind.1"):
            self.assertIsNone(FORMAT.fullmatch(bad))

    def test_release(self):
        neo, fabric = self.make("neoforge"), self.make("fabric")
        validate([neo, fabric], "vesper-pacing", "pacing-v1.0.0")
        validate([self.make("neoforge", product="principia-core", mod_id="xpotato_core")],
                 "principia-core", "v1.0.0")
        for files, tag in (([neo], "pacing-v1.0.0"), ([neo, fabric], "v1.0.0"),
                           ([neo, fabric], "pacing-v1.0.1"), ([neo, neo, fabric], None),
                           ([neo, self.make("fabric", "1.0.1")], None)):
            with self.assertRaises(ValueError):
                validate(files, "vesper-pacing", tag)

    def test_wrong_file(self):
        for name in ("Vesper-Pacing-1.0.0-fabric-1.21.1.jar", "vesper-pacing-fabric-1.21.1-1.0.1.jar",
                     "vesper-pacing-neoforge-1.21.1-1.0.0.jar", "vesper-pacing-fabric-1.21.4-1.0.0.jar"):
            with self.assertRaises(ValueError):
                validate([self.make("fabric").rename(self.root / name)], "vesper-pacing", loader="fabric")
        with self.assertRaises(ValueError):
            validate([self.make("fabric", mod_id="other")], "vesper-pacing", loader="fabric")


if __name__ == "__main__":
    unittest.main()
