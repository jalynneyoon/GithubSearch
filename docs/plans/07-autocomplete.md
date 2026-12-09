# #7 자동완성 — 플랜

- 이슈: #7 (추가 구현)
- 브랜치: `feature/7-autocomplete`
- 완료 조건(TODO 새 행 6): 검색어를 입력하는 동안 최근 검색어 중 일치하는 항목이 최신순으로 보이고, 각 항목에 검색 날짜가 있으며, 누르면 그 검색어로 검색된다. 검색어 일부를 고치는 동안 제안이 떴다 사라져도 결과 목록의 스크롤 위치가 그대로다. 필터링 테스트 통과
- 이슈 체크리스트: 입력 중 최근 검색어에서 일치 항목 표시(대소문자 무시, 최신순) / 항목에 검색 날짜 표시 / 테스트: 필터링
- 이슈의 결정할 것: 접두어·부분 문자열 일치(결정 A), 일치 부분 강조 여부(결정 B)

## 1. 바꿀 파일

| 위치 | 파일 | 바꿀 것 |
| --- | --- | --- |
| `GithubSearch/RecentSearch/` | `RecentSearch.swift` | 검색어와 일치하는 범위 찾기, 검색 날짜 문구 |
| | `RecentSearches.swift` | 입력한 검색어로 거른 목록 |
| `GithubSearch/Search/` | `SearchState.swift` | 입력 중 보여줄 제안 목록. 결과(`visibleResults`)는 제안과 상관없이 그대로 둔다 |
| | `SuggestionListView.swift` (새 파일) | 결과 목록 위에 겹쳐 띄우는 제안 목록. 자기 컬렉션 뷰와 diffable data source(항목 식별자는 검색어 문자열)를 가지고, 입력이 바뀔 때마다 남아 있는 항목을 다시 구성해 강조를 갱신한다. 선택·삭제를 콜백으로 알린다 |
| | `RecentSearchCellContent.swift` (새 파일) | 최근 검색어 셀 내용(검색어·강조·날짜) 구성. 최근 검색어 목록과 제안 목록이 같이 쓴다 |
| | `SearchViewController.swift` | 제안 뷰를 결과 목록 위에 두고, 제안이 있을 때만 보인다. 최근 검색어 항목은 지금처럼 검색어 문자열로 두고, 셀을 그릴 때 상태에서 `RecentSearch`를 찾아 날짜를 함께 그린다 |
| `GithubSearchTests/` | `RecentSearchesTests.swift` | 필터링, 일치 범위, 날짜 문구 |
| | `SearchReducerTests.swift` | 입력에 따른 제안 표시, 제안이 떠 있어도 결과가 유지되는지 |
| | `AutocompleteViewTests.swift` (새 파일, 리뷰 반영) | 같은 제안의 강조가 입력을 따라 바뀌는지, 제안이 떴다 사라져도 결과 스크롤 위치가 남는지 |
| `TODO.md` | | 5행 완료, 자동완성 행 추가 후 진행, `다음에`의 #7 항목 정리 |

Reducer·ViewModel·Action은 바꾸지 않는다. 제안 탭은 기존 `selectRecent`, × 버튼은 `deleteRecent`를 그대로 쓴다.

## 2. 추가할 모델·함수

- `RecentSearch.matchRange(of query: SearchQuery) -> Range<String.Index>?`
  - 대소문자를 무시하고 부분 문자열로 찾는다(결정 A). 거르기와 강조(결정 B)가 같은 함수를 써서 둘의 기준이 어긋나지 않게 한다.
- `RecentSearches.suggestions(for query: SearchQuery) -> [RecentSearch]`
  - `items` 순서(최신순)를 유지한 채 `matchRange`가 있는 것만 남긴다.
- `RecentSearch.searchedAtText(timeZone:) -> String`
  - ko_KR 고정, 시간대 주입(테스트용). 형식은 결정 C.
- `SearchState`
  - `visibleSuggestions: [RecentSearch]`: 검색어가 비어 있지 않고, 지금 결과의 검색어와 다를 때(= 새로 입력 중일 때)만 `suggestions(for:)`를 돌려준다. 별도 "편집 중" 플래그를 두지 않고 `query`와 `results?.query`로 판단한다.
  - `visibleResults`: 지금처럼 최근 검색어 화면일 때만 `nil`. 제안이 떠 있어도 결과는 아래 목록에 그대로 남는다.
  - `visibleRecentQueries: [String]` → `visibleRecents: [RecentSearch]` (결정 D에 따라 날짜를 함께 그리기 위해).
- `SuggestionListView: UIView`
  - `apply(_ suggestions: [RecentSearch], query: SearchQuery)`, `onSelect: (String) -> Void`, `onDelete: (String) -> Void`.
  - 항목 식별자는 검색어 문자열이다. `RecentSearch`에 `Hashable`을 붙여 식별자로 쓰지 않는다. 그렇게 하면 입력이 바뀌어도 같은 항목이 계속 일치할 때 diffable이 "변경 없음"으로 보고 셀을 다시 그리지 않아, 강조가 이전 입력에 머문다.
  - 그래서 `apply`는 받은 목록과 입력을 뷰에 저장하고, 스냅샷을 만든 뒤 남아 있는 항목 전부를 `reconfigureItems`로 표시한다. 셀은 저장된 입력으로 강조를 다시 계산한다. 항목을 지웠다 다시 넣지 않으므로 타이핑마다 셀이 깜빡이거나 삽입 애니메이션이 돌지 않는다.
  - 배경은 `systemBackground`로 아래 결과를 가린다. VoiceOver가 아래 결과를 읽지 않게 `accessibilityViewIsModal`을 켠다.
- `RecentSearchCellContent.make(for:highlighting:) -> UIListContentConfiguration`: 날짜는 `valueCell`의 보조 문구, 일치 구간은 `attributedText`로 굵게. 강조할 입력이 없으면(빈 검색창 목록) 굵게 하지 않는다.
- `SearchViewController`의 최근 검색어 목록도 항목 식별자는 검색어 문자열 그대로 둔다. 다시 검색하면 검색어가 비어 있지 않아 목록이 스냅샷에서 빠지고, 다시 비울 때 새로 들어오므로 날짜는 따로 다시 그리지 않아도 갱신된다(리뷰 반영).

## 3. 화면 흐름

1. 검색창이 비어 있음 → 지금과 같이 최근 검색어 목록(헤더 "최근 검색어"·"전체 삭제"). 각 항목에 검색 날짜가 함께 보인다(결정 D).
2. 글자를 입력 → 일치하는 최근 검색어가 있으면 결과 목록 위에 제안 뷰가 뜬다. 최신순, 헤더 없음, 각 항목에 일치 부분 강조·검색 날짜·× 버튼.
   - 한 글자씩 더 입력하거나 지우면 남아 있는 항목의 강조 구간이 입력을 따라 늘고 준다(`sw` → `swi`).
3. 일치하는 항목이 없음 → 제안 뷰를 숨긴다. 아래에 있던 이전 결과가 그대로 보인다.
4. 제안 탭 → 키보드를 내리고 그 검색어로 검색(기존 최근 검색어 탭과 같다. 맨 위로 올라가고 날짜 갱신). 새 결과가 오므로 결과 목록은 처음부터 보인다.
5. 키보드의 검색 버튼 → 입력한 검색어로 검색. 결과의 검색어와 입력이 같아지므로 제안 뷰가 사라진다.
6. 결과를 보다가 검색어 일부를 고치기 시작 → 제안 뷰가 결과 위에 뜬다. 고친 내용을 지워 원래 검색어로 돌아오면 제안 뷰가 사라지고, 결과 목록은 고치기 전 스크롤 위치 그대로다(결과 목록의 스냅샷을 건드리지 않으므로).
   - 검색어를 모두 지우면 기존(#4) 규칙대로 결과를 지우고 최근 검색어로 돌아간다. 그 뒤 같은 검색어를 다시 입력해도 결과는 돌아오지 않는다(TODO `다음에`).
7. 제안의 × → 그 검색어를 지우고 제안 목록이 갱신된다. 남은 제안이 없으면 제안 뷰를 숨긴다.

## 4. 테스트할 것

`RecentSearchesTests`
- 대소문자를 무시하고 일치 항목만 남는다 (`"Swift"` 입력 → `"swiftui"`, `"SwiftLint"`)
- 부분 문자열로 찾는다 (`"ui"` → `"swiftui"` 포함)
- 결과는 최신순을 유지한다
- 입력의 앞뒤·중복 공백은 정규화해서 비교한다 (`" swift  ui "` → `"swift ui"` 일치)
- 일치 항목이 없으면 빈 배열
- `matchRange`가 원래 문자열의 대소문자 그대로 일치 구간을 가리킨다
- `searchedAtText`: 고정 시간대에서 기대 문구 (자정 경계 포함)

`SearchReducerTests`
- 결과 없이 입력 중이면 제안이 보인다
- 검색 후 같은 검색어(공백·대소문자만 다른 경우 포함)면 제안이 비고 결과가 보인다
- 결과를 보다가 다른 글자를 입력하면 제안이 보이고, 그동안 `visibleResults`는 이전 결과 그대로다
- 일치하는 제안이 없으면 제안은 비고 이전 결과가 보인다(기존 `typingKeepsPreviousResults` 유지)
- 검색어가 비면 제안은 비고 최근 검색어 목록이 보인다
- 제안 선택은 기존 `selectRecent` 테스트가 덮는다(추가하지 않는다)

`AutocompleteViewTests` (리뷰 반영, 창에 실제 뷰를 올려 확인)
- `sw` → `swi`로 바뀌면 같은 제안 셀의 굵은 구간이 2글자에서 3글자로 늘어난다. 일치가 없으면 제안 뷰가 숨는다
- 결과를 내려 둔 채 제안을 띄웠다가 원래 검색어로 돌아오면 결과 목록의 스크롤 위치가 같다

UI는 시뮬레이터로 확인한다: 한 글자씩 입력·삭제할 때 같은 항목의 강조 구간이 따라 바뀌는지, 결과를 내려 본 뒤 검색어를 고쳤다가 되돌려 스크롤 위치가 유지되는지, 강조 표시, 날짜 위치, 다크 모드, 가장 큰 Dynamic Type에서 날짜가 잘리지 않는지, VoiceOver가 제안이 떠 있을 때 아래 결과를 읽지 않는지.

## 5. 범위 밖

- 최근 검색어 외의 추천(GitHub API 자동완성, 인기 검색어)
- 초성·자모 검색, 오타 허용 같은 퍼지 매칭
- 빈 검색창의 최근 검색어 목록을 제안 뷰로 옮기기(지금 자리를 유지한다)
- 다음 페이지 미리 호출·로딩 표시 → #8

## 결정

- A. 일치 방식: 부분 문자열 → 승인
- B. 일치 부분 강조: 첫 일치 구간만 굵게(`attributedText`) → 승인
  - 사용자 요청: 강조가 입력을 따라가야 한다. `RecentSearch`에 `Hashable`을 붙여 항목 식별자로 쓰는 안은 뺀다. 식별자는 검색어 문자열로 두고, 입력이 바뀔 때마다 남은 항목을 `reconfigureItems`로 다시 구성한다.
- D. 빈 검색창의 최근 검색어 목록에도 날짜 표시: 함께 표시, 셀 내용 구성 하나를 두 목록이 같이 쓴다 → 승인
- E. 제안 표시 위치: 결과 목록 위에 겹쳐 띄우는 별도 뷰(`SuggestionListView`) → 사용자 요청
  - 결과 목록의 스냅샷을 바꾸지 않으므로 제안이 떴다 사라져도 스크롤 위치가 유지된다.
  - 일치하는 제안이 없으면 제안 뷰를 숨겨 이전 결과가 보인다.
  - 대신 컬렉션 뷰가 하나 늘고, 최근 검색어 셀 구성을 두 곳에서 쓰도록 떼어 낸다.
- C. 날짜 형식: 항상 `yy. M. d.`(예: `26. 12. 9.`), 셀 오른쪽 보조 문구(`valueCell`) → 승인. 현재 시각이 필요 없고 화면에 떠 있는 동안 낡지 않는다.
