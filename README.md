# cvehunt

오픈소스 저장소에서 취약점 후보를 찾아 **조율된 공개(coordinated disclosure)**
리포트까지 만드는 다중 에이전트 파이프라인.

목적은 취약점을 "찾는" 것이 아니라, 후보를 사실로 검증하고
**반려당하지 않을 리포트**로 만드는 것이다.

---

## 이 도구가 푸는 문제

AI로 취약점을 찾는 건 쉽다. 문제는 그 결과가 대부분 오탐이라는 것이다.
curl은 AI 슬롭 리포트에 시달리다 2026년 버그바운티를 접었다.

이 파이프라인의 값어치는 속도가 아니라 **오탐과 과장을 걸러내는 것**이다.
두 사이클 동안 교차 검토가 잡아낸 13건은 **전부** 과장·부정확이었고
새 발견은 0건이었다. 그리고 그 13건이 안 걸러졌으면 전부 반려당했을 것이다.

---

## 이 파이프라인으로 공개한 취약점

세 건 모두 메인테이너와 조율해 패치가 나온 뒤 공개했다. 역할은 각 권고의 크레딧 기준이다.

| 대상 | 취약점 | 심각도 | 역할 | 패치 | 공개 |
|------|--------|--------|------|------|------|
| [daptin](https://github.com/daptin/daptin) (Go) | 경로 탐색 — 실행 권한만으로 root_path 밖 파일 삭제 · [GHSA-ww75-g8rr-cqqv](https://github.com/daptin/daptin/security/advisories/GHSA-ww75-g8rr-cqqv) | High 8.1 | Reporter | 0.13.8 | 2026-09-11 |
| [FreeScout](https://github.com/freescout-help-desk/freescout) (PHP) | 임시 저장 수명주기 인가 우회 — 기존 대화 이력 삭제 · [GHSA-6ff4-3w2c-mjj8](https://github.com/freescout-help-desk/freescout/security/advisories/GHSA-6ff4-3w2c-mjj8) | High 8.1 | Analyst (팀 공동) | 1.8.241 | 2026-09-26 |
| [WsgiDAV](https://github.com/mar10/wsgidav) (Python) | Digest 인증 — 가로챈 Authorization 헤더로 다른 리소스 요청 인증 · [GHSA-f5cp-8cfh-8rxx](https://github.com/mar10/wsgidav/security/advisories/GHSA-f5cp-8cfh-8rxx) | High 7.4 | Reporter | 4.4.0 | 2026-10-31 |

CVE는 세 건 모두 아직 부여되지 않았다. 같은 기간 교차 검토에서 기각된 13건은 위 "푸는 문제" 절에 있다.

---

## 설치

```bash
./bootstrap.sh /path/to/target-repo [LANG]
```

- 타겟이 git 저장소인지 확인
- 기본 브랜치·언어 자동 감지 → `cvehunt/ENV.md` 생성
- 도구 파일 복사 + 템플릿 배치 + 커밋

`LANG`: `go` `node` `python` `rust` `php` `ruby` `java` `csharp`
(생략하면 매니페스트로 자동 감지)

## 실행 — 순서가 중요하다

**1. 설치** (커밋이 생긴다)

```bash
./bootstrap.sh /path/to/target-repo
```

**2. 워크트리 두 개를 만든다**

| 이름 | base | 에이전트 |
|------|------|----------|
| `coordinator` | bootstrap이 알려준 기본 브랜치 | 작성자 모델 |
| `review` | 같음 | **검토자 모델 — 작성자와 달라야 한다** |

> **워크트리는 `origin/<base>`에서 갈라진다.** bootstrap 커밋은 로컬에만 있으므로
> 설치 뒤에 만들어도 `cvehunt/`가 따라가지 않는다. 그래서 아래 3번의 시작 명령이
> `git merge`로 시작한다 — 이걸 빼면 코디네이터가 `START.md`조차 못 읽는다.
>
> `review`를 미리 만드는 이유는 모델을 사람이 직접 고르기 위해서다.
> 나머지(`profile` `hunt` `repro`)는 코디네이터가 필요할 때 만든다.

**3. 코디네이터 세션에 한 줄**

```
git merge <base 브랜치> 를 먼저 실행해라. 그다음 cvehunt/START.md 를 읽고 그대로 수행해라.
```

`git merge`가 앞에 붙는 이유는 위 경고 참조. 이후의 동기화는 코디네이터가 알아서 한다.

`STATE.md`의 `NEXT`를 따라 `human` 또는 `DONE`이 나올 때까지 스스로 돈다.

**4. 사람이 불려나오면** — 재현 승인이거나 제출이다. 아래 표 참조.

**5. 툴킷을 고쳤으면** `bootstrap.sh`를 각 타겟에 다시 돌린다.
   기존 워크트리는 코디네이터의 0단계 동기화가 알아서 가져간다.

## 사람이 등장하는 지점

| | 언제 | 왜 |
|---|---|---|
| **재현 승인** (S4→S5) | **위험한 재현만** — 격리 폴더 밖 경로가 나오거나(C 등급), 이 타겟의 첫 재현이거나, `sudo`·시스템 경로·외부 네트워크가 걸릴 때 | 프롬프트의 경로 제약은 부탁이지 강제가 아니다. 에이전트가 YOLO 모드일 수 있다 |
| **제출** | 항상 | 되돌릴 수 없다. 파이프라인은 절대 제출하지 않는다 |

읽기·HTTP·임시 DB만 쓰는 재현(A 등급)과 격리 폴더 안 파일 조작(B 등급)은
첫 재현만 지나면 **자동으로 흐른다.** 등급은 S4가 `REPRO_PLAN.md`에 적고
코디네이터가 경로를 직접 검증한다 — 판정은 `ORCHESTRATE.md`의 재현 게이트 절.

그 외 S0~S4, S6~S7은 개입 없이 진행한다.

---

## 단계

```mermaid
flowchart TD
    S0["S0 프로파일링<br/>TARGET.md"]
    X(["정지 — 밭이 아니다"])
    S1["S1 탐색<br/>CVE_HUNT.md"]
    S2["S2 게이트 검증<br/>VERIFY_RESULT.md · G1–G9"]
    S3["S3 외부 모듈<br/>TRIAGE_EXTERNAL.md"]
    S4["S4 재현 계획<br/>REPRO_PLAN.md · 부작용 등급"]
    HM{{"사람 승인"}}
    S5["S5 재현 실행<br/>REPRO_RESULT.md"]
    S6["S6 리포트 초안<br/>REPORT_DRAFT.md"]
    S7["S7 교차 검토<br/>LOOP_STATE.md · 다른 모델이 반증"]
    SUB{{"제출 — 사람 전용"}}

    S0 -->|"반복 결함 클래스 0건"| X
    S0 --> S1
    S1 --> S2
    S2 -->|"전부 FAIL"| S1
    S2 -->|"외부 모듈"| S3
    S2 -->|"PASS · NEEDS_REPRO"| S4
    S3 --> S4
    S4 -->|"등급 A · B"| S5
    S4 -->|"등급 C · 첫 재현"| HM
    HM --> S5
    S5 --> S6
    S6 --> S7
    S7 -->|"미해결 [F] 있음 · 최대 3라운드"| S6
    S7 -->|"새 관찰 필요 · NEEDS_REPRO"| S4
    S7 -->|"미해결 [F] 0건"| SUB

    linkStyle 1,2,4,5,6,7,10,11 stroke:#1F6FEB,stroke-width:2px
    linkStyle 3,12,13 stroke:#D1242F,stroke-width:2.5px
    linkStyle 8,9,14 stroke:#BF8700,stroke-width:2.5px
    linkStyle 0 stroke:#6E7781,stroke-width:2px
```

<sub>■ 파랑 = 진행 · ■ 빨강 = 결과 보고 되돌아감 · ■ 노랑 = 사람 · ■ 회색 = 정지</sub>

**빨간 화살표 세 개가 이 파이프라인의 본체다.** S0은 저장소당 한 번만 돌리고,
두 번째 발견부터는 S1에서 다시 시작한다.

## 설계 원칙 세 개

**작성자와 검토자는 다른 모델이어야 한다.** 같은 모델의 자기 검토는
"미검증"이라고 적어두고 넘어간 항목을 다시 열지 못한다.

**검토자에게 "검토해줘"가 아니라 "메인테이너가 되어 기각할 이유를 찾아라".**
일반 검토를 시키면 포맷 잡음이 나온다.

**종료 조건은 "둘 다 동의"가 아니라 "미해결 [F] 0건".**
왕복시키면 결국 수렴하는데, 그건 합의로 수렴하는 것이지 정확해져서가 아니다.

---

## MCP 서버 모드

MCP 서버는 LLM이 부르는 tool 묶음이라 기존 흐름을 그대로 쓰면 두 군데서 막힌다.
과거 자문이 거의 없어 S0에서 "밭이 아니다"로 정지하고, "LLM에게 시키면 된다"는
후보가 쏟아지는데 그건 사용자가 원래 할 수 있는 일이라 전부 반려된다.

`bootstrap.sh`가 MCP SDK 의존성을 보면 `ENV.md`에 `KIND: mcp`를 적고 `MCP.md`가 덧씌워진다.

- **S0**: 반복 결함 클래스 대신 **tool 인벤토리**(입력 필드 → 핸들러 → sink, 서버가 약속한 경계)로 밭을 정한다
- **S1·S2**: 규칙 M1~M6(+ 그 밖 M0)마다 PASS에 필요한 최소 증거를 정해 두었다. 공통으로
  **공격자 제어 경로**(원격 무인증 / 간접 프롬프트 인젝션 / 약속한 경계 우회 / 외부 데이터 직접 흐름)를 못 적으면 FAIL
- **M7 숨은 지시**는 제보 대상이 아니다. 작성자가 넣은 지시는 그 저장소가 위험하다는 뜻이지
  그 저장소의 취약점이 아니다. `findings/SUPPLY_CHAIN.md`에 공급망 감사 결과로 따로 모은다

| 규칙 | 대상 | PASS의 핵심 조건 |
|------|------|------------------|
| M1 명령 실행 | tool 입력 → exec·셸 | 셸 해석 또는 옵션 주입이 코드로 보임. 실행이 tool 목적이면 약속한 제한이 우회될 때만 |
| M2 경로 탐색 | 경로 입력 → 파일 시스템 | 약속한 허용 디렉터리를 넘는 입력, 또는 파일 접근이 목적이 아닌 tool의 경로 인자(outputDir 등)가 검사 없이 닿음 |
| M3 SSRF | URL 입력 → HTTP 클라이언트 | 약속한 차단 우회, 원격 운영, 또는 자격 증명을 공격자 호스트로 전송 |
| M4 쿼리 주입 | 입력 → SQL·쿼리 | 읽기 전용 선언 tool에서 쓰기 통과, 또는 매개변수화 tool의 연결 |
| M5 선언 불일치 | annotations·설명 vs 동작 | 코드상 선언과 실제 쓰기·삭제가 다르고 그게 승인 판단을 바꿈 |
| M6 원격 노출 | HTTP/SSE transport | 무인증 바인드 또는 Host·Origin 검사 없음 + 부작용 있는 tool |
| M7 숨은 지시 | 설명·스키마·응답 | 제보 안 함 — 공급망 감사 |

### 재탐지 벤치마크 — 기억 효과 빼기

이미 공개된 MCP 취약점에 다시 돌려 파이프라인이 찾는지 잰다. 유명한 CVE는 모델이
저장소 이름이나 커밋 로그만 보고 맞힐 수 있어서, `bench/blind-export.sh`로
히스토리·CHANGELOG·패키지 이름·CVE 문자열을 뺀 스냅샷에서 돌린다. 벤치 모드에선
자문 조회와 웹 검색도 금지다. 케이스는 모델 지식 마감일 이후 공개분을 절반 이상 넣고,
패치된 버전을 음성 대조로 함께 돌려 오탐을 잰다. 절차는 `BENCH.md`.

---

## 파일

| 파일 | 역할 |
|------|------|
| `START.md` | 코디네이터 기동. 이 한 줄로 전체가 돈다 |
| **`OPERATOR.md`** | **운영자용. 루프가 어떻게 도는지, 내가 언제 불려 나오는지** |
| `RUN.md` | 파이프라인 설계와 절대 규칙 |
| `ORCHESTRATE.md` | Orca 배선, NEXT 매핑, 워커 계약, 안전 정지 |
| `S0_PROFILE.md` | 타겟 프로파일링 → TARGET.md |
| `PIPELINE.md` | S1~S6 절차와 게이트 |
| `VERIFY.md` | G1~G9 검증 게이트 + 심각도 표현 규칙 |
| `REVIEW.md` | 교차 검토 역할 배정과 조정 규칙 |
| `LOOP.md` | 작성자⇄검토자 왕복과 종료 조건 |
| `LANGUAGES.md` | 언어별 의존성·확장자·sink 패턴 |
| `MCP.md` | MCP 서버 모드 — tool 인벤토리, 규칙 M1~M7, 공격자 제어 경로 |
| `BENCH.md` · `bench/` | 블라인드 재탐지 벤치마크 (정답표 `bench/CASES.md`는 타겟에 복사 안 됨, 결과 `bench/RESULTS.md`) |
| **`LESSONS.md`** | **실전 교훈 19개. 새 저장소 전에 읽어라** |
| `templates/` | 타겟마다 복사되는 빈 틀 |
| `bootstrap.sh` | 설치 |

`ENV.md`(타겟 환경)와 `FINDINGS.md`·`METRICS.md`(인스턴스)는
bootstrap이 타겟에 생성한다. 이 원본 폴더에는 없다.

---

## 툴킷 관리

```
<이 폴더>              ← 원본. 여기서만 고친다
<타겟>/cvehunt/        ← 사본. bootstrap이 복사, git이 추적
```

**타겟 안에도 있어야 한다.** 워커가 워크트리에서 상대경로로 읽고,
git 동기화로 따라가야 하기 때문이다.

툴킷을 고쳤으면 각 타겟에 다시 뿌린다:

```bash
./bootstrap.sh /path/to/target-repo
```

재실행해도 `ENV.md` · `FINDINGS.md` · `METRICS.md`는 덮어쓰지 않는다.
`ENV.md`가 이미 있으면 새로 만든 것은 `ENV.md.new`로 따로 쓴다 —
코디네이터가 채운 `START_CMD` 등이 날아가지 않게 하기 위해서다.

---

## 절대 규칙

- 소스 코드를 수정하지 않는다
- 익스플로잇을 배포하지 않는다. 재현 절차는 리포트에만
- 파괴적 작업은 `ENV.md`의 `REPRO_ROOT` 안에서만
- **남의 인스턴스는 건드리지 않는다.** 자기가 띄운 로컬만
- 파이프라인은 리포트를 제출하지 않는다
