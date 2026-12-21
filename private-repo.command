#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
    gh auth login --hostname github.com --web
fi
owner=$(gh api user --jq .login)
repo="$owner/ChiiRoam"
if ! git remote get-url origin >/dev/null 2>&1; then
    gh repo create "$repo" --private --source=. --remote=origin
fi
url=$(git remote get-url --push origin)
case "$url" in
    "git@github.com:$repo.git"|"https://github.com/$repo.git"|"https://github.com/$repo"|"git@github.com:$repo") ;;
    *) echo "origin 주소가 $repo 와 다릅니다. 중단합니다."; exit 1 ;;
esac
if [[ "$(gh repo view "$repo" --json visibility --jq .visibility)" != PRIVATE ]]; then
    echo "비공개 저장소인지 확인할 수 없어 중단합니다."
    exit 1
fi
git -c credential.https://github.com.helper= -c 'credential.https://github.com.helper=!gh auth git-credential' push -u origin main
gh repo view "$repo" --json url,visibility
