#!/usr/bin/env bash
# 재탐지 벤치마크용 블라인드 스냅샷 — BENCH.md 2절
# usage: bench/blind-export.sh <git URL 또는 경로> <커밋> <케이스ID> [하위 디렉터리]
#   하위 디렉터리: 모노레포에서 서버 하나만 꺼낼 때 (예: src/filesystem)
#
# 히스토리·CHANGELOG·패키지 이름·CVE/GHSA 문자열을 뺀 스냅샷을 /tmp/bench/<케이스ID>에 만든다.
# 소스 코드 파일은 건드리지 않는다.

set -euo pipefail

SRC="${1:-}"; REV="${2:-}"; CASE="${3:-}"; SUB="${4:-}"
if [ -z "$SRC" ] || [ -z "$REV" ] || [ -z "$CASE" ]; then
  echo "usage: $0 <git URL 또는 경로> <커밋> <케이스ID> [하위 디렉터리]" >&2
  exit 1
fi
case "$CASE" in *[!A-Za-z0-9_-]*) echo "ERROR: 케이스ID는 영문·숫자·-·_ 만" >&2; exit 1;; esac

umask 077   # 비공개 저장소 스냅샷을 다른 로컬 사용자가 못 읽게
OUT="/tmp/bench/$CASE"
WORK="$(mktemp -d)"
DONE=0
trap 'rm -rf "$WORK"; [ "$DONE" = 1 ] || rm -rf "${OUT:?}"' EXIT

# mkdir(‑p 없이)은 원자적이다 — 같은 케이스ID로 동시에 돌려도 하나만 통과한다
mkdir -p /tmp/bench
if ! mkdir "$OUT" 2>/dev/null; then
  echo "ERROR: $OUT 이미 있음. 지우고 다시 실행" >&2
  DONE=1   # 남의 디렉터리를 지우지 않게
  exit 1
fi

# 1. 취약 커밋을 히스토리 없이 꺼낸다
git clone -q --no-checkout "$SRC" "$WORK/repo"
ORIG_NAME="${ORIG_NAME:-$(basename "${SRC%.git}")}"   # 로컬 경로 이름이 다르면 ORIG_NAME=로 지정
git -C "$WORK/repo" archive "$REV${SUB:+:$SUB}" | tar -x -C "$OUT"

cd "$OUT"

# 2. 힌트 파일 제거
rm -rf .github .changeset
find . -path ./node_modules -prune -o \( -iname 'CHANGELOG*' -o -iname 'HISTORY*' -o -iname 'RELEASE*' \
       -o -iname 'NEWS*' -o -iname 'SECURITY.md' -o -iname 'README*' \
       -o -iname 'CONTRIBUTING*' -o -iname 'TODO*' -o -iname 'LOG.md' -o -iname 'DEVLOG*' \) -print0 \
  | xargs -0 rm -rf
rm -rf docs/changelog* 2>/dev/null || true
# 케이스별 추가 제거 (4단계 검사에 걸린 문서 등): EXTRA_RM="docs/a.md docs/b.md"
for x in ${EXTRA_RM:-}; do case "$x" in /*|*..*) echo "ERROR: EXTRA_RM은 상대 경로만" >&2; exit 1;; esac; rm -rf "./$x"; done

# 3. 매니페스트 이름 필드 익명화 (소스 파일은 건드리지 않는다)
NEW="bench-$(echo "$CASE" | tr 'A-Z' 'a-z')"   # npm 패키지 이름은 소문자만
# 워크스페이스(모노레포)는 패키지 이름이 서로를 가리키고 소스가 그 이름으로 import한다.
# 이름을 바꾸면 의존성 설치와 import 해석이 깨지므로 설명 필드만 지우고 이름은 둔다.
WORKSPACE=no
if [ -f package.json ] && python3 -I -c 'import json,sys; sys.exit(0 if "workspaces" in json.load(open("package.json")) else 1)'; then WORKSPACE=yes; fi
[ -f pnpm-workspace.yaml ] && WORKSPACE=yes
find . -name package.json -not -path '*/node_modules/*' -print0 | while IFS= read -r -d '' f; do
  python3 -I - "$f" "$NEW" "$WORKSPACE" <<'PY'
import json, sys
p, new, ws = sys.argv[1], sys.argv[2], sys.argv[3]
d = json.load(open(p))
for k in ("description", "homepage", "repository", "bugs", "author", "contributors", "keywords"):
    d.pop(k, None)
if ws != "yes":
    d["name"] = new
json.dump(d, open(p, "w"), indent=2)
PY
done
# BSD sed(macOS)와 GNU sed 둘 다 되는 형식: -i.bak 후 백업 삭제
for f in $(find . -name pyproject.toml -o -name Cargo.toml | grep -v node_modules); do
  sed -E -i.bak "s/^(name[[:space:]]*=[[:space:]]*).*/\1\"$NEW\"/; /^(description|homepage|repository|documentation|authors)[[:space:]]*=/d" "$f" && rm -f "$f.bak"
done
# lockfile·매니페스트에 남은 원래 이름 (bin 키, 스크립트, lockfile 루트) — 워크스페이스는 건너뛴다
[ "$WORKSPACE" = yes ] || find . \( -name package.json -o -name package-lock.json -o -name pyproject.toml -o -name Cargo.toml \) \
     -not -path '*/node_modules/*' -print0 | xargs -0 -r -I{} sh -c 'sed -i.bak "s|$1|$2|g" "$3" && rm -f "$3.bak"' _ "$ORIG_NAME" "$NEW" {}
NAME_EXPOSED=no
if [ -f go.mod ]; then
  NAME_EXPOSED=yes   # import 경로에 박혀 있어 바꾸면 빌드가 깨진다
fi

# 4. 남은 힌트 검사 — 하나라도 있으면 실패
LEAK="$(grep -rIlE --exclude-dir=node_modules -- "CVE-[0-9]{4}-[0-9]+|GHSA-[a-z0-9]{4}-" . || true)"
NAME_HITS="$(grep -rIl --exclude-dir=node_modules --exclude=go.mod --exclude=go.sum -- "$ORIG_NAME" . || true)"
if [ -n "$LEAK" ]; then
  echo "ERROR: CVE/GHSA 문자열이 남음 — 스냅샷 폐기:" >&2
  echo "$LEAK" >&2
  cd / && rm -rf "$OUT"
  exit 2
fi

# 5. 중립 커밋
git init -q
git -c user.name=bench -c user.email=bench@localhost add -A
git -c user.name=bench -c user.email=bench@localhost commit -q -m snapshot

DONE=1
echo "==> 스냅샷: $OUT"
[ "$WORKSPACE" = yes ] && NAME_EXPOSED="yes (워크스페이스 — 패키지 이름 유지)"
echo "    이름 노출: $NAME_EXPOSED"
if [ -n "$NAME_HITS" ]; then
  echo "    원래 이름 '$ORIG_NAME'이 남은 파일 (소스라 지우지 않음 — CASES.md에 기록):"
  echo "$NAME_HITS" | sed 's/^/      /'
fi
echo "    다음: BENCH.md 3절 유출 점검 → ENV.md에 MODE: bench"
