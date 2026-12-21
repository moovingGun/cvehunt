# 벤치마크 정답표

**이 파일은 탐색·검증 워커에게 보이면 안 된다.** `bootstrap.sh`가 복사하지 않는다.

탐색 모델: (모델명) · 지식 마감일: (공식 문서 기준 날짜)

## 케이스

후보는 공개 자문 기준이며 아직 하나씩 검증하지 않았다. 고를 때 자문 원문에서
취약 버전·패치 커밋·sink 파일을 확인하고 표를 채운다.

| ID | 묶음 | 규칙 | 저장소 | 자문 | 공개일 | 취약 커밋 | 패치 커밋 | 정답 tool | 정답 sink 파일 | 이름 노출 | 유출 점검 |
|----|------|------|--------|------|--------|-----------|-----------|-----------|----------------|-----------|-----------|
| | | | | | | | | | | | |

## 후보 (미검증)

| 규칙 | 대상 | 자문 |
|------|------|------|
| M1 | code-review-mcp-server | GHSA-jq3q-62jc-fqq9 |
| M1 | @profullstack/mcp-server (domain_lookup) | GHSA-v6wj-c83f-v46x |
| M2 | CircleCI MCP server | GHSA-4pxc-9x5p-39fc |
| M2 | PraisonAI MCP | GHSA-9mqq-jqxf-grvw |
| M2 | MCP filesystem server (이전 묶음, 유명) | CVE-2025-53110 |
| M3 | (SSRF + Bearer 토큰 유출) | GHSA-g2gw-q38m-vjfc |
| M6 | MCP TypeScript SDK DNS 리바인딩 (SDK 자체 — 서버 아님, 참고) | CVE-2025-66414 |
