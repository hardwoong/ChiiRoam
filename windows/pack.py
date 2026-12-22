"""Imports character sheets the user downloaded. No artwork ships with the app."""
import os
import struct
import zipfile
import zlib
from pathlib import PurePosixPath

from meadow import SHEET_IDS

PAGE = "https://github.com/heelee912/chiikawa-dots-pets/releases/latest"
LIMIT = 20_000_000


class PackError(Exception):
    pass


def valid(data):
    return (data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR" and
            struct.unpack(">II", data[16:24]) == (1536, 2288))


def install(source, skins):
    """Copy every known sheet from the ZIP into the Sprites folder and return its ids."""
    found = {}
    try:
        with zipfile.ZipFile(source) as archive:
            for item in archive.infolist():
                parts = PurePosixPath(item.filename).parts
                if len(parts) < 2 or parts[-1] != "spritesheet.png" or item.file_size > LIMIT:
                    continue
                key = parts[-2]
                if key in SHEET_IDS and key not in found:
                    data = archive.read(item)
                    if valid(data):
                        found[key] = data
    except (OSError, zipfile.BadZipFile, zlib.error, RuntimeError, EOFError) as error:
        raise PackError("ZIP 파일을 열지 못했어요. 다시 내려받아 주세요.") from error
    if not found:
        raise PackError("캐릭터 그림을 찾지 못했어요. chiikawa-dots-pets-all.zip 파일을 골라 주세요.")
    try:
        for key, data in found.items():
            folder = skins / key
            folder.mkdir(parents=True, exist_ok=True)
            temp = folder / "spritesheet.tmp"
            temp.write_bytes(data)
            os.replace(temp, folder / "spritesheet.png")
    except OSError as error:
        raise PackError("그림 폴더에 저장하지 못했어요.") from error
    return [key for key in SHEET_IDS if key in found]
