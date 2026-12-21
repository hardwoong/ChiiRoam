#!/bin/bash
# Push a committed main and its matching tag. The workflow only creates a draft.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
repo=hardwoong/ChiiRoam
tag="v$(bash scripts/version.sh)"
fail() { echo "$1" >&2; exit 1; }
[[ $(git branch --show-current) == main && -z $(git status --porcelain) ]] ||
    fail "변경 사항을 먼저 커밋하고 main에서 실행하세요."
case "$(git remote get-url --push origin)" in
    "git@github.com:$repo.git"|"https://github.com/$repo.git"|"https://github.com/$repo") ;;
    *) fail "origin이 $repo 와 달라 중단합니다." ;;
esac
sha=$(git rev-parse HEAD)
if git show-ref --verify --quiet "refs/tags/$tag"; then
    [[ $(git rev-parse "$tag^{commit}") == "$sha" ]] || fail "이미 다른 커밋에 붙은 태그입니다. VERSION을 올려 주세요."
else
    git tag "$tag" "$sha"
fi
visibility=$(gh repo view "$repo" --json visibility --jq .visibility) ||
    fail "GitHub 연결과 gh auth status를 확인하세요. 아직 푸시하지 않았어요."
[[ "$visibility" == PRIVATE ]] || fail "비공개 저장소인지 확인할 수 없어 중단합니다."
if ! git -c credential.https://github.com.helper= -c 'credential.https://github.com.helper=!gh auth git-credential' \
     push --atomic origin main "refs/tags/$tag"; then
    fail "푸시 실패. workflow 권한 오류라면 gh auth refresh -h github.com -s workflow 실행 후 다시 시도하세요."
fi
echo "빌드 진행 상황 https://github.com/$repo/actions/workflows/release.yml"
for attempt in {1..18}; do
    run=$(gh run list --repo "$repo" --commit "$sha" --limit 30 \
        --json workflowName,headBranch,databaseId --jq "[.[] | select(.workflowName == \"Release draft\" and .headBranch == \"$tag\")][0].databaseId // empty")
    if [[ -n "$run" ]]; then break; fi
    sleep 5
done
[[ -n "$run" ]] || fail "아직 실행 기록이 없습니다. Actions에서 태그와 실행 상태를 확인하세요."
gh run watch "$run" --repo "$repo" --exit-status --compact --interval 10
gh api --paginate "repos/$repo/releases?per_page=100" \
    --jq ".[] | select(.tag_name == \"$tag\") | {draft, html_url, files: [.assets[].name]}"
