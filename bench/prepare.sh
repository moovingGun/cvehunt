#!/usr/bin/env bash
# 블라인드 스냅샷에 cvehunt를 벤치 모드로 설치 — BENCH.md 4절
# usage: bench/prepare.sh /tmp/bench/<케이스ID>
#   SDK 없이 MCP를 직접 구현한 서버면: KIND=mcp bench/prepare.sh ...
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIR="$(cd "${1:?usage: $0 /tmp/bench/<케이스ID>}" && pwd)"
cd "$DIR"
"$SRC/bootstrap.sh" "$DIR" >/dev/null
sed -i.bak 's/^| MODE | normal |/| MODE | bench |/' cvehunt/ENV.md && rm -f cvehunt/ENV.md.bak
# 인스턴스 템플릿은 비어 있어도 워커가 정답 유출로 의심한다 (v1 워커 8/9가 지적). 벤치에선 뺀다.
git rm -q --cached FINDINGS.md METRICS.md 2>/dev/null || true
# 의존성 소스 — 워커는 네트워크 금지라 S3가 모듈 캐시를 못 만든다 (v2 NEEDS_HUMAN의 주원인).
# 설치 스크립트는 돌리지 않는다. node_modules는 커밋하지 않는다.
if [ "${BENCH_NO_DEPS:-0}" != 1 ]; then
  git ls-files package.json '**/package.json' | grep -v node_modules | while read -r pj; do
    d="$(dirname "$pj")"
    if [ -f "$d/package-lock.json" ]; then (cd "$d" && npm ci --ignore-scripts --no-audit --no-fund >/dev/null 2>&1) || echo "WARN: npm ci 실패 $d"
    elif [ -f "$d/pnpm-lock.yaml" ] || [ -f "$d/bun.lock" ] || [ -f "$d/bun.lockb" ]; then
      (cd "$d" && npm install --ignore-scripts --no-audit --no-fund >/dev/null 2>&1) || echo "WARN: npm install 실패 $d"
    fi
  done
  grep -qx 'node_modules/' .gitignore 2>/dev/null || echo 'node_modules/' >> .gitignore
fi
rm -f FINDINGS.md METRICS.md
git add -A
git -c user.name=bench -c user.email=bench@localhost commit -q -m "bench setup" || true
grep -E '^\| (LANG|KIND|MODE) ' cvehunt/ENV.md | tr -s ' ' | tr '\n' ' '; echo
