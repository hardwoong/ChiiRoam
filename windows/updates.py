"""User-initiated update checks. The GitHub CLI handles private repository access."""
import os
from pathlib import Path
import re
import subprocess
import sys

RELEASES = "https://github.com/hardwoong/ChiiRoam/releases"
ROOT = Path(__file__).resolve().parent
CURRENT = ((ROOT if getattr(sys, "frozen", False) else ROOT.parent) / "VERSION").read_text().strip()
UNAVAILABLE = "공개된 버전이나 접근 권한을 확인할 수 없어요. 릴리스 목록을 확인해 주세요."


def components(version):
    if re.fullmatch(r"(?:0|[1-9][0-9]{0,3})(?:\.(?:0|[1-9][0-9]{0,3})){2}", version):
        return tuple(map(int, version.split(".")))
    return None


def compare(current, tag):
    local = components(current)
    latest = components(tag[1:]) if tag.startswith("v") else None
    if not local or not latest:
        return UNAVAILABLE
    if local == latest:
        return "최신 버전이에요."
    return f"새 버전 {tag}이 있어요." if local < latest else "설치된 버전이 더 최신이에요."


def check():
    paths = [Path(os.environ[key]) / "GitHub CLI" / "gh.exe"
             for key in ("ProgramFiles", "ProgramW6432", "ProgramFiles(x86)") if key in os.environ]
    gh = next((p for p in paths if p.is_file()), None)
    if not gh:
        return "GitHub CLI가 없어요. 릴리스 목록에서 버전을 확인해 주세요."
    try:
        out = subprocess.run(
            [str(gh), "api", "--hostname", "github.com", "repos/hardwoong/ChiiRoam/releases/latest",
             "--jq", ".tag_name"], timeout=12, check=True,
            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            env=dict(os.environ, GH_PROMPT_DISABLED="1", GH_NO_UPDATE_NOTIFIER="1"),
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        return compare(CURRENT, out.stdout.decode("utf8").strip())
    except (OSError, UnicodeError, subprocess.SubprocessError):
        return UNAVAILABLE
