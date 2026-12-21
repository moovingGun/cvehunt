#!/usr/bin/env bash
# CVE 헌팅 파이프라인 설치
# usage: ./cvehunt/bootstrap.sh /path/to/target-repo [LANG]

set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${1:-}"
LANG_HINT="${2:-}"

if [ -z "$TARGET" ]; then
  echo "usage: $0 /path/to/target-repo [LANG]" >&2
  echo "  LANG: go | node | python | rust | php | ruby | java | csharp" >&2
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"

if [ ! -d "$TARGET/.git" ]; then
  echo "ERROR: $TARGET is not a git repository." >&2
  echo "worktree 격리가 git 위에서 동작하므로 git 저장소여야 합니다." >&2
  exit 1
fi

echo "==> cvehunt 설치: $TARGET"
mkdir -p "$TARGET/cvehunt"
for f in START.md OPERATOR.md RUN.md ORCHESTRATE.md PIPELINE.md VERIFY.md REVIEW.md \
         LOOP.md S0_PROFILE.md LANGUAGES.md LESSONS.md MCP.md BENCH.md bootstrap.sh; do
  [ -f "$SRC/$f" ] && cp "$SRC/$f" "$TARGET/cvehunt/$f"
done
chmod +x "$TARGET/cvehunt/bootstrap.sh" 2>/dev/null || true

# 인스턴스 파일은 템플릿에서 (있으면 덮어쓰지 않는다)
for f in FINDINGS.md METRICS.md; do
  if [ ! -f "$TARGET/$f" ] && [ -f "$SRC/templates/$f" ]; then
    cp "$SRC/templates/$f" "$TARGET/$f"
    echo "==> 생성: $f"
  fi
done

cd "$TARGET"

PROJ="$(basename "$TARGET")"
BASE="$(git symbolic-ref --short HEAD 2>/dev/null || echo main)"
REPRO="/tmp/${PROJ}-repro"

# 언어 자동 감지 (힌트가 없으면)
# 매니페스트 존재 순서로 정하면 틀린다 — Python 저장소가 문서 도구용
# package.json 하나 때문에 node로 잡히는 식. 추적 중인 소스 파일 수로 정한다.
if [ -z "$LANG_HINT" ]; then
  best=""; best_n=0
  for pair in "go:go" "py:python" "ts:node" "js:node" "rs:rust" \
              "php:php" "rb:ruby" "java:java" "cs:csharp"; do
    e="${pair%%:*}"; l="${pair##*:}"
    n=$(git ls-files "*.${e}" 2>/dev/null | grep -vcE '(^|/)(test|tests|vendor|node_modules|third_party)/' || true)
    n=${n:-0}
    if [ "$n" -gt "$best_n" ]; then best_n=$n; best=$l; fi
  done
  if [ -n "$best" ] && [ "$best_n" -ge 5 ]; then
    LANG_HINT="$best"
    echo "==> 언어 감지: $LANG_HINT (소스 ${best_n}개)"
  # 소스가 거의 없으면 매니페스트로 fallback
  elif [ -f pyproject.toml ] || [ -f setup.py ] || [ -f requirements.txt ]; then LANG_HINT=python
  elif [ -f go.mod ];        then LANG_HINT=go
  elif [ -f Cargo.toml ];    then LANG_HINT=rust
  elif [ -f composer.json ]; then LANG_HINT=php
  elif [ -f Gemfile ];       then LANG_HINT=ruby
  elif [ -f package.json ];  then LANG_HINT=node
  elif [ -f pom.xml ] || [ -f build.gradle ]; then LANG_HINT=java
  else LANG_HINT=unknown
  fi
fi

case "$LANG_HINT" in
  go)     EXT=".go" ;;
  node)   EXT=".js .ts .jsx .tsx .mjs .cjs" ;;
  python) EXT=".py" ;;
  rust)   EXT=".rs" ;;
  php)    EXT=".php" ;;
  ruby)   EXT=".rb" ;;
  java)   EXT=".java" ;;
  csharp) EXT=".cs" ;;
  *)      EXT="(코디네이터가 LANGUAGES.md 보고 채울 것)" ;;
esac

# MCP 서버 감지 — MCP SDK 의존성이 있으면 KIND=mcp (MCP.md가 단계 위에 덧씌워진다)
# 매니페스트의 의존성 선언만 본다. 소스 grep은 예제·테스트에 걸려 오탐이 난다.
# 매니페스트가 하위 폴더에 있는 저장소(src/mcp/package.json 등)가 있어서 추적 중인 매니페스트 전부를 본다.
# SDK 없이 MCP를 직접 구현한 서버는 못 잡는다 — 그때는 KIND=mcp ./bootstrap.sh ... 로 지정한다.
KIND="${KIND:-}"
if [ -z "$KIND" ]; then
  KIND=app
  EXCL='(^|/)(node_modules|vendor|third_party|examples?|tests?|fixtures)/'
  has() {  # has <파일 glob> <정규식>
    git ls-files "$1" "**/$1" 2>/dev/null | grep -vE "$EXCL" | while read -r f; do
      grep -qE "$2" "$f" && echo hit && break
    done | grep -q hit
  }
  if has package.json '"@modelcontextprotocol/sdk"|"fastmcp"' \
     || has pyproject.toml '^[^#]*["'"'"'](mcp|fastmcp)([<>=~!\[ ;"'"'"']|$)|^[[:space:]]*(mcp|fastmcp)[[:space:]]*=' \
     || has requirements.txt '^(mcp|fastmcp)([<>=~!\[ ]|$)' \
     || has go.mod 'mark3labs/mcp-go|modelcontextprotocol/go-sdk' \
     || has Cargo.toml '^rmcp[[:space:]]*=|^\[(workspace\.)?dependencies\.rmcp\]'; then
    KIND=mcp
  fi
fi
[ "$KIND" = mcp ] && echo "==> KIND=mcp — cvehunt/MCP.md 적용"

# 안전검사용 정규식: 점 제거 후 | 로 결합.
# EXT를 그대로 쓰면 '\.(.go)$' 가 되어 어떤 파일도 매치되지 않는다.
if [ "$LANG_HINT" = "unknown" ]; then
  EXT_RE="__없음__"
else
  EXT_RE="$(echo "$EXT" | tr -d '.' | tr ' ' '|')"
fi

# ENV.md는 코디네이터가 START_CMD/STOP_CMD/PORTS를 채워 넣는 파일이다.
# 재실행이 그걸 지우면 첫 재현 이후 자동 진행이 깨진다.
ENV_OUT="$TARGET/cvehunt/ENV.md"
ENV_NOTE=""
if [ -f "$ENV_OUT" ]; then
  ENV_OUT="$TARGET/cvehunt/ENV.md.new"
  ENV_NOTE="기존 ENV.md 보존 — 새로 만든 것은 ENV.md.new. 다르면 직접 병합할 것"
  # KIND/MODE는 이 버전에서 생긴 키라 옛 ENV.md에 없다. 없으면 기존 파일에 넣는다
  # (코디네이터가 채운 START_CMD 등은 그대로 둔다). 없으면 MCP 모드가 꺼진 채로 돈다.
  if ! grep -q '^| KIND |' "$TARGET/cvehunt/ENV.md"; then
    awk -v kind="$KIND" '{print} /^\| LANG \|/ && !d {print "| KIND | " kind " |"; print "| MODE | normal |"; d=1}' \
      "$TARGET/cvehunt/ENV.md" > "$TARGET/cvehunt/ENV.md.tmp" && mv "$TARGET/cvehunt/ENV.md.tmp" "$TARGET/cvehunt/ENV.md"
    ENV_NOTE="$ENV_NOTE (KIND=$KIND, MODE=normal은 기존 ENV.md에 추가함)"
  fi
fi

cat > "$ENV_OUT" <<EOF
# 이 타겟의 환경

bootstrap.sh가 생성. 값이 틀리면 코디네이터가 확인 후 고친다.

| 키 | 값 |
|----|-----|
| PROJECT | $PROJ |
| REPO | $TARGET |
| BASE | \`$BASE\` |
| LANG | $LANG_HINT |
| KIND | $KIND |
| MODE | normal |
| SOURCE_EXT | $EXT |
| REPRO_ROOT | \`$REPRO\` |
| INSTALLED_AT | $(git rev-parse --short HEAD 2>/dev/null || echo unknown) |

## BASE
모든 문서에서 "base 브랜치"는 \`$BASE\`를 뜻한다.
워크트리 동기화는 \`git merge $BASE\`.

## KIND
\`mcp\`면 \`cvehunt/MCP.md\`가 S0·S1·S2 위에 덧씌워진다 (tool 인벤토리, 규칙 M1~M7, G7-MCP).

## MODE
\`normal\` 또는 \`bench\`. \`bench\`는 정답을 아는 블라인드 스냅샷을 돌릴 때만 —
자문 수집·웹 검색이 금지된다 (cvehunt 저장소의 \`BENCH.md\` 4절).

## REPRO_ROOT
S5의 파괴적 작업은 전부 \`$REPRO\` 안에서만. 그 밖은 금지.

## SOURCE_EXT
안전 검사용. 코디네이터는 매 턴 아래를 확인한다:

\`\`\`bash
git status --short | grep -E '\\.(${EXT_RE})\$' && echo "규칙 위반 — 정지"
\`\`\`

## 미확정 — 코디네이터가 채울 것

| 키 | 값 |
|----|-----|
| START_CMD | (S5 서버 기동 명령) |
| STOP_CMD | (S5 종료·포트 정리) |
| PORTS | (기동에 쓰는 포트) |

저장소의 CONTRIBUTING.md / Makefile / docker-compose.yml /
.claude/CLAUDE.md / AGENTS.md 에서 찾는다. S5 전에 확정한다.
EOF

[ -n "$ENV_NOTE" ] && echo "==> $ENV_NOTE"
git add cvehunt FINDINGS.md METRICS.md 2>/dev/null || git add cvehunt
if git diff --cached --quiet; then
  echo "==> 변경 없음 (이미 최신)"
else
  git commit -q -m "add cvehunt pipeline"
  echo "==> 커밋: $(git rev-parse --short HEAD)"
fi

cat <<EOF

설치 완료.

  프로젝트: $PROJ
  base 브랜치: $BASE
  언어: $LANG_HINT  (소스 확장자: $EXT)
  종류: $KIND
  재현 격리: $REPRO

언어 감지가 틀렸으면: $0 $TARGET <lang>

다음 단계:
  1. Orca에서 이 저장소를 열고 'coordinator' 워크트리를 만든다 (base = $BASE)
  2. 그 세션에 아래 한 줄:

     cvehunt/START.md 를 읽고 그대로 수행해라.

  코디네이터가 STATE.md가 없는 것을 보고 S0 프로파일링부터 시작한다.
  반복 결함 클래스가 0건이면 정지 — 그 저장소는 밭이 아니다.
  (KIND=mcp면 대신 tool 인벤토리로 밭을 정한다 — cvehunt/MCP.md)
EOF
