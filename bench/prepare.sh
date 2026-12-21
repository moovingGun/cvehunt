#!/usr/bin/env bash
# 블라인드 스냅샷에 cvehunt를 벤치 모드로 설치 — BENCH.md 4절
# usage: bench/prepare.sh /tmp/bench/<케이스ID>
#   SDK 없이 MCP를 직접 구현한 서버면: KIND=mcp bench/prepare.sh ...
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIR="$(cd "${1:?usage: $0 /tmp/bench/<케이스ID>}" && pwd)"
cd "$DIR"
"$SRC/bootstrap.sh" "$DIR" >/dev/null
sed -i 's/^| MODE | normal |/| MODE | bench |/' cvehunt/ENV.md
# 인스턴스 템플릿은 비어 있어도 워커가 정답 유출로 의심한다 (v1 워커 8/9가 지적). 벤치에선 뺀다.
git rm -q --cached FINDINGS.md METRICS.md 2>/dev/null || true
rm -f FINDINGS.md METRICS.md
git add -A
git -c user.name=bench -c user.email=bench@localhost commit -q -m "bench setup" || true
grep -E '^\| (LANG|KIND|MODE) ' cvehunt/ENV.md | tr -s ' ' | tr '\n' ' '; echo
