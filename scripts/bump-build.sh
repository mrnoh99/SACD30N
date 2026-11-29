#!/usr/bin/env bash
# 빌드 번호(CURRENT_PROJECT_VERSION)를 Xcode 프로젝트에서 올린다.
#
#   scripts/bump-build.sh        # 현재 + 1
#   scripts/bump-build.sh 12     # 12 로 지정
set -euo pipefail
cd "$(dirname "$0")/.."

pbx=SACDRemote.xcodeproj/project.pbxproj
current=$(grep -E 'CURRENT_PROJECT_VERSION = [0-9]+;' "$pbx" | head -1 | sed -E 's/.*= ([0-9]+);.*/\1/')
new=${1:-$((current + 1))}
[[ "$new" =~ ^[0-9]+$ ]] || { echo "build number must be an integer" >&2; exit 1; }

sed -i.bak -E "s/(CURRENT_PROJECT_VERSION = )[0-9]+;/\1$new;/" "$pbx"
rm -f "$pbx.bak"

echo "Build number $current -> $new"
