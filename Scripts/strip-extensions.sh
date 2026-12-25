#!/usr/bin/env bash
# YouTube.app 정리 스크립트
#  앱 확장(App Extension, .appex) 및 위젯 전체 삭제
#  - PlugIns/, Extensions/ 안의 모든 .appex (위젯, Share, Notification, Siri, Safari 등)
#  - 앱 번들 어디에 있든 남은 .appex
#  - 비어버린 PlugIns/, Extensions/ 폴더
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: strip-extensions.sh YouTube.app" >&2
  exit 2
fi

APP="$(cd "$1" && pwd)"
test -d "$APP"

removed=0

# 앱 번들 전체에서 .appex 삭제 (위젯 포함, 중첩 경로도 처리)
while IFS= read -r appex; do
  rm -rf "$appex"
  removed=$((removed + 1))
done < <(find "$APP" -type d -name '*.appex' -prune)

# 확장 전용 폴더 정리 (비어 있을 때만 삭제, 다른 파일은 보존)
while IFS= read -r dir; do
  rmdir "$dir" 2>/dev/null || true
done < <(find "$APP" -depth -type d \( -name 'PlugIns' -o -name 'Extensions' \))

# 확인: .appex 가 하나도 남아 있으면 실패
if find "$APP" -name '*.appex' -print -quit | grep -q .; then
  echo "strip-extensions: .appex still present" >&2
  exit 1
fi

echo "strip-extensions: removed $removed app extensions/widgets"
