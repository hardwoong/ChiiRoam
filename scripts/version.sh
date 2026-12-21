#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
part='(0|[1-9][0-9]{0,3})'
if ! [[ $version =~ ^$part\.$part\.$part$ ]]; then
    echo "VERSION must be a numeric major.minor.patch" >&2
    exit 1
fi
if [[ $# -gt 0 && $1 != "v$version" ]]; then
    echo "Expected tag v$version" >&2
    exit 1
fi
printf '%s\n' "$version"
