# #3 최근 검색어 화면 — 플랜

- 이슈: #3 (요구사항 1-2 ~ 1-6)
- 브랜치: `feature/3-recent-searches`
- 완료 조건(TODO 2): 검색창이 비면 최근 검색어 최대 10개가 최신순으로 보이고, 개별·전체 삭제가 되며, 앱을 다시 켜도 남아 있고, 누르면 그 검색어로 검색된다

## 1. 바꿀 파일

| 위치 | 파일 | 역할 |
| --- | --- | --- |
| `GithubSearch/Search/` | `SearchState.swift` | 화면 상태, 동작(Action), 부수 효과 요청(Command) |
| | `SearchReducer.swift` | 동작을 받아 상태를 바꾸고 Command를 돌려주는 순수 함수 |
| | `SearchViewModel.swift` | Reducer 실행, Command 실행(저장·검색 이벤트), 현재 시각 주입 |
| | `SearchViewController.swift` | 검색창(`UISearchController`), 최근 검색어 목록, 빈 상태 문구 |
| | `RecentSearchHeaderView.swift` | 목록 헤더("최근 검색어" + "전체 삭제" 버튼) |
| `GithubSearch/App/` | `SceneDelegate.swift` | 루트 화면을 `SearchViewController`로 교체, 의존성 조립 |
| `GithubSearchTests/` | `SearchReducerTests.swift` | 상태 전이와 Command 테스트 |
| | `SearchViewModelTests.swift` | Command 실행 테스트(메모리 저장소 대역) |

## 2. 추가할 모델·함수

- `SearchState`: 입력 중인 검색어, 최근 검색어(`RecentSearches`), 최근 검색어를 보여줄지(검색어가 비었을 때만)
- `SearchAction`: `queryChanged`, `submit(query, at:)`, `selectRecent(query, at:)`, `deleteRecent`, `clearRecents`
- `SearchCommand`: `saveRecents([RecentSearch])`, `search(String)`
- `SearchReducer.reduce(_ state: inout SearchState, _ action:) -> [SearchCommand]`: 시각은 Action에 담아 순수 함수로 유지
- `SearchViewModel`: 동작별 메서드(`queryChanged`, `submit`, `selectRecent`, `deleteRecent`, `clearRecents`), 상태 변경 알림, Command 실행. `search`는 `onSearch` 이벤트로 내보내고, API 호출은 #4에서 붙인다.
- 의존성: `RecentSearchStorage`, 현재 시각 `now: () -> Date`

## 3. 화면 흐름

1. 앱 실행 → 내비게이션 바에 검색창, 아래에 최근 검색어 목록(최신순, 최대 10개)
2. 최근 검색어가 없으면 빈 상태 문구("최근 검색어가 없습니다")
3. 검색창에 입력하면 목록을 숨긴다(자동완성은 #7). 지우면 다시 보인다.
4. 키보드의 검색 버튼 → 기록 후 검색 실행(#3에서는 결과 영역이 비어 있다)
5. 최근 검색어 탭 → 검색창에 채우고 같은 방식으로 검색 실행
6. 개별 삭제 / 전체 삭제 → 목록 갱신, 모두 지우면 빈 상태 문구

## 4. 테스트할 것 (`SearchReducerTests`, `SearchViewModelTests`)

- 시작 시 저장소의 최근 검색어를 최신순으로 보여준다
- 검색어가 비어 있을 때만 목록을 보여준다(공백만 있어도 빈 것으로 본다)
- 검색 실행: 기록되고 저장소에 저장되며 `onSearch`가 정규화된 검색어로 불린다
- 공백만 있는 검색어로 검색하면 아무 일도 없다
- 최근 검색어 선택: 맨 위로 올라가고 날짜가 갱신되며 검색이 실행된다
- 개별 삭제·전체 삭제 후 저장소에도 반영되고, 비면 빈 상태가 된다

UI는 직접 실행해 확인한다(시뮬레이터). UI 테스트는 `make check`에 넣지 않는다.

## 5. 범위 밖

- 검색 API 호출, 결과 목록, 페이징 → #4
- 자동완성 → #7
- 에러·로딩 상태 → #6

## 결정

- A. 기록 시점: 검색을 실행한 순간에 기록·저장한다.
- B. 상태 관리: Reducer + Command. 상태 전이를 순수 함수로 테스트한다.
- C. 결과 위치: 같은 화면에서 최근 검색어와 검색 결과를 전환한다.
- D. 삭제 UI: 셀마다 삭제(×) 버튼, 헤더에 "전체 삭제" 버튼을 노출한다.
