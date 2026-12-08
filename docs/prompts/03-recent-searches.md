# #3 최근 검색어 화면

도구: Claude Code (Opus 5.5)

## 플랜과 결정

> 프롬프트: Plan #3

- AI 제안: 5줄 플랜([docs/plans/03-recent-searches.md](../plans/03-recent-searches.md))과 결정할 것 4가지. 상태 관리는 단순한 ViewModel을 권장했다.

> 프롬프트: A. 검색 실행 순간에 저장하도록 하고
> B. 테스트가 용이하도록 Reducer + Command 구조로 진행
> C. 같은 화면에서 전환되도록
> D. 삭제버튼 노출되도록 작업해

- 결정:
  - 기록 시점: 검색을 실행한 순간 → 채택
  - 상태 관리: ViewModel 권장 → **기각**. 테스트가 쉽도록 Reducer + Command 구조로 진행
  - 결과 위치: 같은 화면에서 최근 검색어와 결과를 전환 → 채택
  - 삭제 UI: 셀마다 삭제 버튼과 "전체 삭제" 버튼을 노출 → 채택

## 구현 메모

- 시각은 Action에 담아(`submit(query, searchedAt:)`) Reducer를 순수 함수로 유지했다. 현재 시각은 ViewModel이 주입받는다.
- 검색 실행은 `search` Command로만 내보내고, API 호출은 #4에서 붙인다.
- 기본 격리(MainActor) 때문에 diffable data source의 섹션 타입에 `nonisolated`가 필요했다.

## 독립 리뷰

> 프롬프트: Run step-review → Yes, fix them

- AI 제안: 높음·중간 문제는 없었다. 낮음 3건과 빠진 테스트가 나왔다.
- 결정:
  - 저장 데이터에 중복이 있으면 목록 갱신 중 크래시가 날 수 있다 → 채택. 복원할 때 정규화하고 중복을 제거한다.
  - 빈 상태 표시 조건을 화면에서 `SearchState`로 옮겨 테스트한다 → 채택
  - ViewModel의 선택·삭제·재실행 테스트를 추가한다 → 채택
  - `submit`과 `selectRecent`를 합치는 제안 → 보류. 자동완성(#7)에서 두 경로를 구분할 수 있다.
  - 빈 상태 문구 위치 → #6에서 화면으로 확인한다.
