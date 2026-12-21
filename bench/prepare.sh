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
# 두 번째 실행이면 bootstrap이 ENV.md.new(MODE: normal)를 남긴다 — 워커가 헷갈린다 (v3 워커 지적)
rm -f cvehunt/ENV.md.new
# 인스턴스 템플릿은 비어 있어도 워커가 정답 유출로 의심한다 (v1 워커 8/9가 지적). 벤치에선 뺀다.
git rm -q --cached FINDINGS.md METRICS.md 2>/dev/null || true
# 의존성 소스 — 워커는 네트워크 금지라 S3가 모듈 캐시를 못 만든다 (v2 NEEDS_HUMAN의 주원인).
# 설치 스크립트는 돌리지 않는다. node_modules는 커밋하지 않는다.
if [ "${BENCH_NO_DEPS:-0}" != 1 ]; then
  # lockfile이 있는 폴더에만 설치한다 (워크스페이스 하위 패키지에 따로 설치하면 workspace: 참조가 깨진다).
  # lockfile이 하나도 없으면(모노레포의 하위 폴더만 꺼낸 경우) 가장 얕은 package.json에 설치한다.
  DIRS="$(git ls-files | grep -E '(^|/)(package-lock\.json|bun\.lockb?|pnpm-lock\.yaml|yarn\.lock)$' | grep -v node_modules | xargs -r -n1 dirname | sort -u)"
  [ -n "$DIRS" ] || DIRS="$(git ls-files package.json '**/package.json' | grep -v node_modules | awk -F/ '{print NF, $0}' | sort -n | awk 'NR==1{m=$1} $1==m{print $2}' | xargs -r -n1 dirname)"
  for d in $DIRS; do
    # lockfile의 resolved 호스트가 미러(npmmirror 등)여도 기본 레지스트리로 받는다
    NPMFLAGS="--ignore-scripts --no-audit --no-fund --replace-registry-host=always"
    if [ -f "$d/package-lock.json" ]; then (cd "$d" && npm ci $NPMFLAGS >/dev/null 2>&1) || echo "WARN: npm ci 실패 $d"
    elif [ -f "$d/bun.lock" ] || [ -f "$d/bun.lockb" ]; then
      # workspace: 프로토콜은 npm이 못 읽는다 — bun을 npm에서 받아 쓴다
      # npx를 워크스페이스 안에서 부르면 npm이 워크스페이스를 해석하다 실패한다 → 밖에 한 번 설치해 둔다
      BUN_PREFIX="${HOME}/.cache/bench-bun"
      [ -x "$BUN_PREFIX/node_modules/.bin/bun" ] || npm i --prefix "$BUN_PREFIX" bun >/dev/null 2>&1
      (cd "$d" && "$BUN_PREFIX/node_modules/.bin/bun" install --ignore-scripts >/dev/null 2>&1) || echo "WARN: bun install 실패 $d"
    else
      (cd "$d" && npm install $NPMFLAGS >/dev/null 2>&1) || echo "WARN: npm install 실패 $d"
    fi
  done
  grep -qx 'node_modules/' .gitignore 2>/dev/null || echo 'node_modules/' >> .gitignore
fi
rm -f FINDINGS.md METRICS.md
git add -A
git -c user.name=bench -c user.email=bench@localhost commit -q -m "bench setup" || true
grep -E '^\| (LANG|KIND|MODE) ' cvehunt/ENV.md | tr -s ' ' | tr '\n' ' '; echo
