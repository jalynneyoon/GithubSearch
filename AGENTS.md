# AGENTS.md

## 제품
iOS 사용자가 키워드로 GitHub 저장소를 검색하고, 최근 검색어로 다시 검색하며, 결과를 앱 안 WebView로 연다.
- 핵심 기능: 최근 검색어 / 검색 결과 목록 / 저장소 열기(WebView)
- 범위 밖: 앱 자체 저장소 상세 화면, 오프라인 결과 저장
- 기간: 2026-12-07 ~ 2026-12-11. 날짜별 배정 없이 TODO.md 순서대로 최대한 구현한다.

## 스택과 구조
- 스택: UIKit(코드 UI), iOS 16+, Swift 6 strict concurrency, 외부 라이브러리 없음 / 저장소: UserDefaults(JSON, 최근 검색어만) / 배포: 로컬 시뮬레이터, 제출은 Public GitHub 저장소
- API: `GET https://api.github.com/search/repositories?q={keyword}&page={page}`, 토큰 없음
- 핵심 데이터: `RecentSearch(query, searchedAt)`, `Repository(id, name, ownerLogin, avatarURL, htmlURL)`, `SearchPage(totalCount, incompleteResults, items)`
- 폴더와 의존 방향: 앱 타깃 하나. 폴더 구성은 골격 작업의 5줄 설계에서 정한다.
- 의존 방향 검사 없음. 기본 격리가 MainActor이므로 모델·DTO·순수 로직 타입은 `nonisolated`를 명시한다.

## 금지
- 승인 없는 커밋·푸시·의존성 추가
- 비밀값을 코드에 쓰기. 토큰을 쓰게 되면 저장소에 커밋하지 않는다
- 생성 파일 직접 수정 (`*.xcodeproj` 내부는 Xcode 또는 승인된 변경으로만)
- 범위 밖 기능 구현. 새 아이디어는 TODO.md `다음에`로 보낸다
- 테스트를 통과시키려고 단언을 약하게 바꾸거나 테스트를 끄기
- 코드를 되풀이하는 주석. 겉으로 드러나지 않는 "왜"만 남긴다

## 작업 순서
1. 기능을 시작하기 전에 5줄 설계를 제시하고 승인을 받는다.
   바꿀 파일 / 추가할 모델·함수 / 화면 흐름 / 테스트할 것 / 범위 밖으로 둔 것
2. 기능은 GitHub 이슈 단위로 브랜치를 만들어 작업하고 PR로 머지한다.
3. 구현한다. 새 `.swift` 파일 헤더는 Xcode 형식으로 `Created by JohyeonYoon on M/D/YY`를 쓴다.
4. 프롬프트 기록을 작업하면서 바로 남긴다. 물은 것 / AI 제안 / 채택·기각과 이유.
5. 완료 기준을 확인하고 TODO.md 상태를 갱신한다.
6. 커밋은 기능 단위로 한다. `feat:`·`fix:`·`refactor:`·`perf:`·`test:`·`docs:` 접두어 + 한국어 요약으로 메시지를 정한다. 작업 범위를 직접 stage한 뒤 커밋 메시지와 함께 승인을 받고 커밋한다.
7. 사용자에게는 한국어로 설명한다. 설계 결정은 사용자가 하고, AI는 검토·대안·측정·리뷰·반복 작업을 돕는다.

## 완료 기준
- `make check` 통과
- TODO.md 해당 기능의 완료 조건을 하나씩 근거와 함께 확인
- 핵심 흐름을 바꾼 기능은 구현 맥락이 없는 리뷰 1회 (서브에이전트 또는 /code-review)
- 확인하지 못한 것은 "미확인"으로 적는다. 통과라고 쓰지 않는다.

## 규칙 추가
같은 실수가 두 번 나오면 이 문서의 금지 또는 작업 순서에 한 줄 추가한다.
이 문서가 150줄을 넘으면 `docs/ai/`로 나누고 이 문서는 라우터로 줄인다.
