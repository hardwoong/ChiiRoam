#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build/local
swiftc Sources/ChiiRoam/{Hunt,Meadow,Pack,TokenTracker,Updates,Walker}.swift Tests/ChiiRoamTests/MeadowTests.swift -o .build/local/checks
.build/local/checks
swiftc Sources/ChiiRoam/Spirit.swift Tests/ExportFrames.swift -o .build/local/export
.build/local/export > .build/local/frames.json
cmp .build/local/frames.json windows/frames.json
python3 -m unittest discover -s windows
PYTHONPATH=windows python3 - <<'PY'
import subprocess, tempfile, json
from pathlib import Path
from meadow import Meadow
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)/"state.json"
    state = Meadow(coins=31, characters=["rakko", "hachiware", "usagi"],
                   found=["chiikawa", "rakko", "hachiware"], friends=3, footprints=7, theme="egg", wide=False,
                   closet=["sprout", "cape"], wear=["", "cape", ""])
    state.care[1].love = 11
    state.save(path)
    for old in [False, True]:
        if old:
            data = json.loads(path.read_text(encoding="utf8"))
            for key in ("fullness", "riceTokens", "meals", "care", "found", "footprints", "theme", "wide", "closet", "wear"):
                data.pop(key, None)
            path.write_text(json.dumps(data), encoding="utf8")
        subprocess.run([".build/local/checks", str(path)], check=True)
        m = Meadow.load(path)
        assert m.characters == state.characters
        assert (m.footprints, m.theme, m.wide) == ((0, "diary", True) if old else (7, "egg", False))
        assert (m.closet, m.wear) == (([], [""]*3) if old else (["sprout", "cape"], ["", "cape", ""]))
        assert m.care[0].love == 1 and m.care[0].nap == 600
        assert m.care[1].love == (0 if old else 11)
        assert (m.meals, m.fullness, m.coins) == (1, 80, 31)
print("Windows -> macOS -> Windows state round trip passed")
PY
