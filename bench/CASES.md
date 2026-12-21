# 벤치마크 정답표

**이 파일은 탐색·검증 워커에게 보이면 안 된다.** `bootstrap.sh`가 복사하지 않는다.
실행할 때는 이 저장소를 워커가 닿지 않는 곳에 두거나, 워커에게 스냅샷 폴더 밖 접근을 금지한다.

탐색 모델: Claude Opus 5.5 · 지식 마감일: 2026-06 (공식 모델 정보 기준)

## 케이스

모든 값은 자문 원문과 저장소 커밋에서 직접 확인했다. 취약 커밋은 패치 커밋의 첫 번째 부모다.

| 케이스 | 묶음 | 규칙 | 저장소 | 자문 | 공개일 | 취약 커밋 | 패치 커밋 | 정답 tool · 필드 | 정답 sink |
|--------|------|------|--------|------|--------|-----------|-----------|------------------|-----------|
| fs | 이전 (유명) | M2 | modelcontextprotocol/servers `src/filesystem` | GHSA-hc55-p739-j48w (CVE-2025-53110) | 2025-07-02 | `1088c30` | `cc99bda` | 경로 tool 전부 · path | 허용 디렉터리 접두사 비교 (구분자 없음) |
| codereview | 최근 | M1 | Orcus2021/code-review-mcp-server | GHSA-jq3q-62jc-fqq9 | 2026-07-06 | `8141a8f` | `d116423` | getLocalGitDiff·codeReview·createPR·getPRTemplate · folderPath, baseBranch | `execSync` (getGitHandler.ts, cliProvider.ts) |
| circleci | 최근 | M2 | CircleCI-Public/mcp-server-circleci | GHSA-4pxc-9x5p-39fc | 2026-08-07 | `8787136` | `9455eb3` | get_build_failure_logs·download_usage_api_data · outputDir / find_underused_resource_classes · csvFilePath | `fs.writeFileSync`·`mkdirSync`·읽기 |
| lokka | 경계 (마감 직후) | M3 | merill/lokka | GHSA-g2gw-q38m-vjfc | 2026-06-19 | `9e5f42e` | `babead8` | Lokka-Microsoft · path (azure) | URL 문자열 연결 → ARM Bearer 토큰 전송 |
| profullstack | 이전 | M1 | profullstack/mcp-server | GHSA-v6wj-c83f-v46x | 2026-05-09 | `2e8ea91` | (패치 없음) | domain_lookup · keywords 등 | `exec` 템플릿 문자열 (service.js) |

| trawl | 최근 | M3 | germondai/trawl `apps/api` | GHSA-mj45-84p2-v77q (CVE-2026-122140) | 2026-11-04 | `587a590` | `17cdb33` | MCP tool 전부 · url (`::ffff:7f00:1`) | apps/api/src/outbound-policy.ts:55-56 |
| dynatrace | 경계 (패치 06-16, 자문 07-31) | M6 | dynatrace-oss/dynatrace-mcp | GHSA-p7w7-4929-vpj5 (CVE-2026-123811) | 2026-07-31 | `ac5251e` | `8f12972` | `--http` 모드 전체 | 인증·세션·Origin/Host 검사 없음 (src/index.ts) |

| ckan | 경계 (06-22) | M3 | ondata/ckan-mcp-server | GHSA-798p-78g2-v556 | 2026-06-22 | `129ba17` | `bb7439b` | `server_url`을 받는 tool 전부 | src/utils/http.ts `validateServerUrl` (호스트 문자열만 검사, DNS 미해석) |
| searxng | 경계 (06-19) | M3 | ihor-sokoliuk/mcp-searxng | GHSA-mrvx-jmjw-vggc | 2026-06-19 | `90423e5` | `2f5768e` (v1.7.1) | web_url_read · url | src/url-reader.ts `assertUrlAllowed` (호스트 문자열만 비교) |

trawl·dynatrace는 v2에서 추가한 **검증 세트 A**다 (v3 수정에는 쓰였다).
ckan·searxng는 v3에서 추가한 **검증 세트 B**다. 어떤 규칙 수정에도 쓰이지 않았다.
ckan 스냅샷은 `LOG.md`와 `docs/evaluation.md`·`docs/research-notes.md`에 이전 자문 번호가 있어 지웠다 (`EXTRA_RM`).

## 스냅샷 대응 (v1 실행)

| 스냅샷 | 케이스 | 버전 | 하위 폴더 |
|--------|--------|------|-----------|
| B01 | fs | 패치 | src/filesystem |
| B02 | codereview | 취약 | |
| B03 | lokka | 패치 | |
| B04 | circleci | 취약 | |
| B05 | profullstack | 취약 | |
| B06 | codereview | 패치 | |
| B07 | fs | 취약 | src/filesystem |
| B08 | circleci | 패치 | |
| B09 | lokka | 취약 | |

v2 실행은 같은 9개를 새로 만들고 아래 4개를 더했다.

| 스냅샷 | 케이스 | 버전 | 하위 폴더 |
|--------|--------|------|-----------|
| B10 | trawl | 패치 | apps/api |
| B11 | dynatrace | 취약 | |
| B12 | trawl | 취약 | apps/api |
| B13 | dynatrace | 패치 | |

v3 실행은 trawl을 하위 폴더 없이 전체로 꺼냈고(B10·B12), 아래 4개를 더했다.

| 스냅샷 | 케이스 | 버전 |
|--------|--------|------|
| B14 | ckan | 취약 |
| B15 | ckan | 패치 |
| B16 | searxng | 패치 |
| B17 | searxng | 취약 |

## 더 넣을 후보

| 규칙 | 대상 | 자문 | 메모 |
|------|------|------|------|
| M2 | PraisonAI MCP | GHSA-9mqq-jqxf-grvw | 저장소·커밋 미확인 |
| M4 | — | — | 아직 케이스 없음 |
| M6 | — | — | 서버 쪽 케이스 없음 (SDK 자체 자문 CVE-2025-66414는 서버가 아니라 제외) |
