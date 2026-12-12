# 르슐랭 가이드

> 낯선 동네에서 **내가 보던 맛집 유튜버가 다녀간 식당**을 지도에서 찾고,
> 원본 영상과 방문자 반응까지 확인하는 서비스.
> 순천향대 AI 빅데이터 캡스톤디자인 2026 · 4조

## 무엇을 하는가

유튜버 10명의 영상 1,541편에서 식당 **1,505곳**을 뽑아 지도에 올리고,
그 영상의 댓글 **273,863건**을 항목별 감성 분류기에 통과시켜
"영상을 보고 몇 명이 다녀왔다고 말했는가"를 보여 줍니다.

대표 지표를 긍정률이 아니라 **방문 반응 수**로 둔 이유: 유튜브 댓글의 맛 긍정률은
94.4%로 천장에 붙어 있어 가게를 가리지 못합니다. 실제로 갈린 것은 방문 언급 수이고,
변별력이 있는 항목은 **대기**(긍정률 1.7%) 하나입니다.

## 데이터

| | 수치 |
|---|---|
| 유튜버 | 10명 (쯔양 1,350만 … 묵짜 19만) |
| 식당 | 1,505곳 (같은 가게 중복 7쌍 합침) |
| 영상 | 1,541편 |
| 댓글 | 273,863건 |
| 방문 명시로 분류 | 12,445건 |
| 항목 집계 | 8,650건 |
| 점수 산출 | 795곳 (그중 근거 충분 592곳) |
| 르슐랭 배지 | 37곳 (95점↑ 4 · 90점↑ 12 · 85점↑ 21) |

댓글·방문 수는 중복 없이 센 값입니다. 지도 화면 합계(댓글 279,487 · 방문 12,754)는
한 영상에 식당이 여럿이면 그 영상 댓글을 식당마다 세기 때문에 조금 큽니다.

**채널마다 가게 정보가 적힌 자리가 다릅니다** — 이게 이 프로젝트의 핵심 제약입니다.

| 방식 | 채널 |
|---|---|
| 설명란 지도 링크 | 정육왕 279 · 김사원세끼 120 |
| `식당명:` · `📍매장명:` 양식 | 회사랑 348 · 상해기 277 · 재슐랭 239 · 묵짜 36 |
| 제목 | 성시경 147 |
| 댓글 빈도 | 또간집 43 · 쯔양 71 |

## 기술 스택

| 구분 | 사용한 것 |
|---|---|
| 화면 | HTML · CSS · JavaScript (프레임워크 없음), 카카오맵 JavaScript SDK |
| 서버 | Next.js 16 (App Router, TypeScript) — API 라우트 · 운영자 화면 |
| DB | PostgreSQL 17 (Supabase), `pg` 드라이버로 직접 접속 (Supabase SDK 미사용) |
| 배포 | Vercel (서울 리전 icn1) |
| 수집·분류 | Python 3 (`psycopg`), 규칙 분류기 + Claude API |
| 점검 | Playwright (실제 브라우저 E2E), Node 스크립트 |

## 구성도

```mermaid
flowchart LR
  subgraph 수집["수집·분류 (로컬, Python)"]
    YT[YouTube Data API v3] --> C[scripts/collect_*.py]
    KL[카카오 로컬 API] --> C
    C --> R[규칙 분류기<br/>visit_lexicon.py]
    R --> L[scripts/load_db.py]
  end
  L --> DB[(PostgreSQL<br/>Supabase)]
  subgraph 서비스["서비스 (Vercel)"]
    API[Next.js API<br/>/api/seed · polls · admin …]
    ADM[운영자 화면 /admin]
  end
  API <--> DB
  ADM <--> DB
  ADM --> CL[Claude API<br/>LLM 판정·요약]
  B[브라우저<br/>index.html · map.html] --> API
  B --> KM[카카오맵 JS SDK]
```

브라우저는 DB 에 직접 붙지 않습니다. 모든 데이터는 Next.js API 를 거치고,
키는 서버 환경변수에만 있습니다(카카오 지도 JS 키 제외 — 아래 ⚠️ 참고).

## 구조

```
public/index.html · start.js  시작 화면 (/) — v3: 유튜버별 영상·방문 댓글·카카오맵 + 유튜버 선택
public/map.html · app.js    지도 화면 (/map.html) — 카카오맵 + 자체 클러스터링 · 커뮤니티 창
src/lib/intro.ts            시작 화면 유튜버별 예시 식당 (/api/intro) — 한 가게 영상·가게 이름·방문 말 등으로 거른 댓글만
src/lib/showcase.ts         사람이 원문을 확인한 복춘식당 예시 (성시경 맨 앞)
data/intro_exclude.json     자동 기준은 통과했지만 사람이 읽고 뺀 식당
src/app/api/                seed · intro · showcase · polls · classify · track · feedback · admin
src/app/admin/              운영자 화면 (데이터 · 커뮤니티 · 피드백 · 검수 · AI 비교 · AI 로그)
src/middleware.ts           /admin 접근 막기 (서명된 쿠키 확인)
src/lib/classify.ts         감성 분류기 (TypeScript 이식본, 실시간 호출용)
src/lib/llm.ts              LLM 판정·요약 — 모델 이름, 프롬프트, 프롬프트 버전
src/lib/hybrid.ts           혼합 방식 — 어떤 댓글을 LLM 에 보낼지 정하는 조건
scripts/visit_lexicon.py    감성 분류기 (원본, 배치 처리용)
scripts/ai/                 규칙·LLM·혼합 비교 실행(eval.ts) · 시연 식당 적용(apply.ts)
scripts/                    수집 → 추출 → 지오코딩 → 적재 파이프라인
db/*.sql                    PostgreSQL 스키마 (lockdown.sql = 공개 API 차단)
```

### 분류기가 둘인 이유와 동일성 보장

배치 처리는 Python(`scripts/visit_lexicon.py`), 실시간 호출은
TypeScript(`src/lib/classify.ts`)입니다. Vercel 의 Next 런타임이 Node 라서
Python 을 바로 부를 수 없고, 별도 서비스로 띄우면 무료 티어 콜드스타트가
30~50초라 시연에서 쓸 수 없습니다.

구현이 갈라지지 않게 **동일성 테스트**로 묶었습니다:

```bash
.venv/bin/python scripts/export_golden.py          # 파이썬 판정을 기준으로 뽑기
node --experimental-strip-types scripts/check_parity.ts
#  표본 2,168건 · 방문 0 · 항목 0 · 홍보 0 불일치 → 통과
```

사전을 고칠 때 한쪽만 고치면 이 테스트가 실패합니다.

## AI 모델

| 항목 | 값 |
|---|---|
| 모델 | Anthropic Claude `claude-opus-5-5` (`src/lib/llm.ts` 의 `LLM_MODEL`) |
| 쓰는 곳 | ① 방문 경험 판정 (댓글이 그 식당에 직접 가 본 이야기인가) ② 근거 댓글을 붙인 3줄 요약 |
| 프롬프트 | `src/lib/llm.ts` 안에 있음 — 방문 판정 `visit-v2`, 요약 `summary-v3` (버전마다 바꾼 이유를 주석에 기록) |
| 출력 형식 | JSON 스키마로 고정, 판정 근거로 든 구절이 실제 댓글에 있는지 다시 확인 |
| 혼합 방식 | `src/lib/hybrid.ts` (`route-v1`) — 규칙으로 명확한 댓글은 규칙 결과, 애매한 표현이 있는 댓글만 LLM |
| 기록 | 호출마다 토큰·비용·응답 시간·오류를 `ai_calls`, 판정 결과를 `llm_judgments` 에 저장 (`/admin/ai`) |

전체 27만 건은 규칙 분류기로 처리하고, LLM 은 운영자 화면의 다시 분석 버튼과
시연 식당에만 씁니다.

**비교 결과** — 사람이 라벨링한 평가용 표본 90건(분기 조건·프롬프트를 만들 때 보지 않은 표본):

| 방식 | 정밀도 | 재현율 | F1 | LLM 호출 | 비용 |
|---|---|---|---|---|---|
| 규칙 | 85.1% | 95.2% | 89.9% | 0건 | $0 |
| LLM | 97.1% | 81.0% | 88.3% | 90건 | $0.56 |
| 혼합 | 92.9% | 92.9% | **92.9%** | 18건 (20%) | $0.12 |

```bash
node --experimental-strip-types scripts/ai/eval.ts eval   # 결과는 data/ai_eval/eval.json
```

표본이 90건이라 오차가 큽니다. 개발용 표본(1차 196건)은 분기 조건과 프롬프트를
만드는 데 썼으므로 비교에 넣지 않았습니다.

## 외부 API

| API | 용도 | 어디서 부르나 | 제한 |
|---|---|---|---|
| YouTube Data API v3 | 채널 영상 목록 · 조회수 · 댓글 | 수집 스크립트 (로컬) | 하루 쿼터 10,000 |
| 카카오 로컬 API (REST) | 가게 이름 → 좌표·주소 | 수집 스크립트 (로컬) | 서버 전용 키 |
| 카카오맵 JavaScript SDK | 지도 표시 | 브라우저 | 도메인 허용목록으로 보호 |
| Anthropic Claude API | 방문 판정 · 3줄 요약 | 운영자 화면, `scripts/ai/` | 호출마다 비용 기록 |
| Supabase (PostgreSQL) | 데이터 저장 | Next.js 서버, 적재 스크립트 | 공개 API(REST)는 `db/lockdown.sql` 로 차단 |

## 데이터 출처

| 데이터 | 출처 | 저장소에 포함 |
|---|---|---|
| 영상 정보 · 댓글 | YouTube Data API v3 (공개 영상) | ✗ — `data/raw/` (86MB), 수집 파이프라인으로 다시 받음 |
| 영상 썸네일 | YouTube 공개 썸네일 | ✗ — `public/img/vid/` (90MB), 없으면 화면이 i.ytimg.com 에서 바로 받음 |
| 가게 좌표 · 주소 | 카카오 로컬 API | ✓ — 가공 결과만 |
| 감성 사전 | 르몽 리뷰 데이터에서 뽑은 표현 | 사전만 포함, 원본 리뷰는 ✗ |
| 사람 라벨 | 팀원 라벨링 (1차 196건 · 2차 90건) | 점수만 포함, 라벨링 원본(`labeling/`)은 ✗ |

빠진 폴더는 모두 `.gitignore` 에 있습니다.

## 실행

### 1. 환경변수

```bash
cp .env.example .env.local
```

| 키 | 받는 곳 | 노출 |
|---|---|---|
| `NEXT_PUBLIC_KAKAO_MAP_KEY` | 카카오 개발자 → JavaScript 키 | 브라우저 (도메인 등록으로 보호) |
| `KAKAO_REST_API_KEY` | 카카오 개발자 → REST API 키 | **서버 전용** |
| `YOUTUBE_API_KEY` | Google Cloud → YouTube Data API v3 | **서버 전용** |
| `DATABASE_URL` | Supabase → Connect → Session pooler | **서버 전용** |
| `ADMIN_SECRET` | 직접 생성 (아래) | **서버 전용** |
| `ANTHROPIC_API_KEY` | Anthropic Console → API Keys | **서버 전용** (없으면 LLM 기능만 꺼짐) |

```bash
python3 -c "import secrets;print(secrets.token_urlsafe(48))"   # ADMIN_SECRET
```

### 2. 설치

```bash
npm install
python3 -m venv .venv && .venv/bin/pip install "psycopg[binary]" Pillow
```

수집 스크립트는 파이썬 표준 라이브러리만 씁니다. `psycopg` 는 DB 적재, `Pillow` 는 썸네일 받기(`scripts/fetch_thumbs.py`)에 필요합니다.
`scripts/build_seed.py` 는 르몽 데이터로 만들던 초기 시드용이라(`duckdb` 필요) 지금 파이프라인에서는 쓰지 않습니다.

### 3. DB 만들기

```bash
set -a; source .env.local; set +a
.venv/bin/python scripts/db_init.py                       # 기본 13개 테이블
for f in db/polls.sql db/usage.sql db/admin.sql db/manage.sql db/feedback.sql db/ailog.sql db/ai.sql db/score.sql; do
  .venv/bin/python scripts/db_init.py --file "$f"
done
.venv/bin/python scripts/load_db.py                       # 적재 + 분류기 실행 + 점수 계산
.venv/bin/python scripts/make_admin.py you@example.com    # 관리자 계정
.venv/bin/python scripts/db_init.py --file db/lockdown.sql   # Supabase 공개 API 차단 (표를 새로 만들면 다시 실행)
```

`db/score.sql` 은 `load_db.py` 보다 먼저 실행해야 합니다 — 적재 마지막에 점수 함수를 부릅니다.

`load_db.py` 는 저장소에 있는 `data/seed_real.json` 으로 식당·영상·집계·대표 댓글을 넣습니다.
댓글 원문(`data/raw/youtube/comments2.json`)은 저장소에 없어서 이 단계에서는 건너뜁니다 —
지도와 식당 상세는 그대로 보이지만, 운영자 화면의 검수·AI 비교 목록은 비어 있습니다.
댓글까지 넣으려면 아래 [수집 파이프라인](#수집-파이프라인) ⑤를 먼저 실행하세요 (YouTube API 키 필요).

### 4. 띄우기

```bash
npm run dev          # 시작 화면 http://localhost:3000  ·  지도 http://localhost:3000/map.html
npm run build        # 운영 빌드 — DATABASE_URL 이 있어야 합니다 (/admin 을 빌드할 때 DB 를 읽음)
```

화면 점검(실제 브라우저):

```bash
node scripts/check-intro.mjs [주소]      # 시작 화면 예시 식당 API (댓글 출처·거르기 기준)
node scripts/check-showcase.mjs [주소]   # 복춘식당 예시 API
node scripts/e2e-start.mjs [주소]        # 시작 화면 → 지도 → 상세 → 길찾기 (33개 시나리오)
node scripts/e2e-map-search.mjs [주소]   # 지도 검색 · 필터 · 커뮤니티 창
node scripts/probe.mjs [주소]            # 지도 화면 콘솔 오류·영상 클릭
```

`?store=<식당 id>` 를 붙이면 지도가 그 식당 상세를 바로 엽니다. `?pick=1` 은 유튜버 고르기 창을 띄웁니다.

운영자 화면은 `/login`.

## 수집 파이프라인

처음부터 데이터를 다시 모으려면 순서대로 실행합니다. 모두 **증분 실행**이라
이미 받은 것은 건너뜁니다.

```bash
set -a; source .env.local; set +a

# ① 채널 영상 목록 (50편당 쿼터 1)
python3 scripts/collect_channel.py c6 UC-x55HF1-IilhxZOzwJm7JA "김사원세끼"

# ② 식당 뽑기 — 채널 양식에 따라 셋 중 하나
python3 scripts/extract_candidates.py && python3 scripts/kakao_geocode.py   # 제목
python3 scripts/collect_newch.py                                            # 네이버 링크·주소 양식
python3 scripts/collect_struct.py                                           # 📍매장명 양식
python3 scripts/comment_names.py c2                                         # 댓글 빈도
python3 scripts/ddogan.py                                                   # 또간집

# ③ 합치고 중복 제거 (350m 안에서 상호 핵심이 같으면 한 가게)
python3 scripts/build_stores.py

# ④ 조회수·재생시간
python3 scripts/collect_stats.py

# ⑤ 댓글 (영상당 최대 400개, 쿼터 4)
python3 scripts/collect_comments.py --max-pages 4

# ⑥ 분류기 적용 → seed_real.json
python3 scripts/build_real_seed.py

# ⑦ DB 적재
.venv/bin/python scripts/load_db.py

# ⑧ 같은 가게 중복 등록 숨기기 (data/store_merges.json — 숨김은 재적재해도 유지됩니다)
.venv/bin/python scripts/merge_stores.py --write

# ⑨ 썸네일 (선택 — 없으면 화면이 i.ytimg.com 에서 바로 받음)
.venv/bin/python scripts/fetch_thumbs.py
```

식당 상세의 대표 댓글(좋았다/아쉬웠다) 규칙은 `scripts/quotes.py` 한 곳에 있습니다.
줄 선 이야기만 있는 칭찬은 "아쉬운 점"으로 세지 않고, 진짜 불만이 없으면 그 칸을 비웁니다.
규칙을 바꾼 뒤 DB 의 대표 댓글만 다시 계산하려면(전체 재적재 없이):

```bash
.venv/bin/python scripts/test_quotes.py              # 규칙 테스트
.venv/bin/python scripts/rebuild_quotes.py           # 미리보기
.venv/bin/python scripts/rebuild_quotes.py --write   # 저장
```

## 배포 (Vercel)

```bash
npx vercel          # 첫 배포
npx vercel --prod
```

환경변수 6개를 Vercel 프로젝트 설정에 넣어야 합니다.

썸네일(`public/img/vid/`)은 `.gitignore` 에 있어서 Git 연동 배포에는 빠집니다.
운영 배포는 `scripts/deploy-prod.sh` 로 하며, 이 스크립트가 커밋된 코드에 썸네일을 더해 올립니다.

### ⚠️ 카카오 지도 키

JS 키는 **설계상 숨길 수 없습니다** — 브라우저가 카카오에 직접 요청하므로
개발자도구로는 늘 보입니다. 보호 장치는 비밀 유지가 아니라
**카카오 콘솔의 도메인 허용목록**입니다.

배포 순서를 지켜야 합니다:

1. Vercel 프로젝트 이름을 먼저 정해 최종 주소를 확정
2. 카카오 개발자 콘솔 → 앱 설정 → 플랫폼 → Web 에 그 주소 등록
3. 배포

키는 `/api/mapkey` 가 환경변수에서 읽어 내려주므로 **소스코드와 저장소에는
남지 않습니다**. `localhost` 는 콘솔에 등록할 수 없어
로컬에서만 리퍼러를 끕니다(`setMapReferrer()` in `public/app.js`) —
배포 도메인에서는 끄지 않습니다. 끄면 링크를 아는 누구나 이 키를 쓸 수 있습니다.

## 측정으로 끝난 것

재시도하지 않기 위해 적어 둡니다.

**르몽 리뷰 데이터와의 연결 (0.3%)** — 유튜버 방문 식당 617곳 중 2곳만
르몽 매장 32,449곳과 겹쳤습니다. 르몽은 14,903,204건 중 98.5%가 배달 리뷰이고
유튜버가 가는 노포는 배달을 안 합니다. 두 모집단이 서로를 배제하므로
데이터가 늘어도 교집합은 커지지 않습니다. → 르몽은 **감성 사전의 출처**로만 씁니다.

**대형 먹방 채널 추가** — 구독 100만 이상 9개를 재보니 가게 추출 가능성이
거의 0입니다(입짧은햇님 1.0% · 문복희 4.0% · 홍사운드 0% · 승우아빠 0% ·
백종원 50.5%지만 전부 해외편). 인지도와 추출 가능성이 반대입니다.
가게 정보를 적는 쪽은 20~50만 규모 맛집 리뷰 채널입니다.

**히밥은 8곳이 천장** — 제목·설명란·댓글 어디에도 가게 단서가 없습니다
(댓글 표본 12편 전부 실패).

## 한계 및 미완성 기능

- 서울 편중 — 1,505곳 중 906곳(60%)
- 댓글의 "다녀왔다"는 **텍스트 분류**이지 방문 인증이 아닙니다
- 분류기 정확도는 사람 검수 기준이며 `/admin` 에서 실시간 계산됩니다
- 익명 식별이 localStorage 기반이라 시크릿 창에서는 새 사용자가 됩니다
- 커뮤니티 글·답글에 욕설·스팸 필터가 없습니다 (운영자가 가리거나 지울 수는 있습니다)
- 방문 분류의 재현율은 표본이 작아 오차가 큽니다 — 층화 가중 재현율은 규칙 46.7% 로 추정되며 확정하지 못했습니다
- 한 영상에 식당이 여럿이면 댓글을 식당별로 나누지 못하고 각 식당에 같이 붙습니다 (또간집처럼 여러 곳을 들르는 편)
- 점수는 계산됐지만 근거가 부족한 식당 203곳이 지도에 점수와 "근거 부족"을 함께 보입니다 — 표시 기준을 하나로 정리해야 합니다
- 운영자가 식당을 숨기거나 고쳐도 지도에는 최대 10분 늦게 반영됩니다 (`/api/seed` 의 CDN 캐시)
- 휴대폰 화면에 맞춘 지도 레이아웃이 없습니다
- 데이터는 마지막 수집 시점 기준으로 멈춰 있습니다. 자동 갱신이 없고, 상용화하려면 YouTube API 서비스 약관의 데이터 보관·갱신 조건을 확인해 정기 갱신 작업을 만들어야 합니다
