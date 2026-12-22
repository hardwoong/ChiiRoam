import struct
import tempfile
import unittest
import zipfile
from pathlib import Path

import pack


def png(width=1536, height=2288):
    return b"\x89PNG\r\n\x1a\n" + struct.pack(">I4sII", 13, b"IHDR", width, height) + b"\0" * 9


class PackTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.skins = self.root / "Sprites"

    def archive(self, entries):
        path = self.root / "pack.zip"
        with zipfile.ZipFile(path, "w") as z:
            for name, data in entries.items():
                z.writestr(name, data)
        return path

    def test_import(self):
        source = self.archive({
            "usagi/spritesheet.png": png(), "all/chiikawa/spritesheet.png": png(),
            "chiikawa/pet.json": b"{}", "rakko/spritesheet.png": png(1536, 1872),
            "stranger/spritesheet.png": png(), "../../siren/spritesheet.png": png(),
            "__MACOSX/momonga/._spritesheet.png": png()})
        self.assertEqual(pack.install(source, self.skins), ["chiikawa", "usagi", "siren"])
        saved = sorted(p.relative_to(self.root).as_posix() for p in self.root.rglob("*") if p.is_file())
        self.assertEqual(saved, ["Sprites/chiikawa/spritesheet.png", "Sprites/siren/spritesheet.png",
                                 "Sprites/usagi/spritesheet.png", "pack.zip"])
        self.assertEqual(pack.install(source, self.skins), ["chiikawa", "usagi", "siren"])

    def test_rejects(self):
        with self.assertRaises(pack.PackError):
            pack.install(self.archive({"readme.txt": b"hi"}), self.skins)
        broken = self.root / "broken.zip"
        broken.write_bytes(b"not a zip")
        with self.assertRaises(pack.PackError):
            pack.install(broken, self.skins)
        with self.assertRaises(pack.PackError):
            pack.install(self.root / "missing.zip", self.skins)
        self.assertFalse(self.skins.exists())
