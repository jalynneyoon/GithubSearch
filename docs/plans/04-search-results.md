# #4 검색 결과 목록 — 플랜

- 이슈: #4 (요구사항 1-1, 2-1 ~ 2-3)
- 브랜치: `feature/4-search-results`
- 완료 조건(TODO 3): 검색어를 입력해 검색하면 총 결과 수(천 단위 구분)와 아바타·이름·owner 목록이 보이고, 끝까지 스크롤하면 다음 페이지가 붙는다

## API 확인 (2026-12-08, 토큰 없음)

- 토큰 없는 검색 API는 분당 10회까지다(`x-ratelimit-limit: 10`).
- 결과는 1,000개까지만 받을 수 있다.
  - 기본 `per_page`(30)일 때 34페이지(991~1,000번째)까지 200이다.
  - `per_page=100`일 때 10페이지는 200, 11페이지는 422다.
- 마지막 페이지 판정은 `받은 개수 >= min(total_count, 1000)`으로 한다. `Link` 헤더의 `last`는 늘 오지 않아 쓰지 않는다.

## 1. 바꿀 파일

| 위치 | 파일 | 역할 |
| --- | --- | --- |
| `GithubSearch/Network/` | `HTTPClient.swift` | 전송과 2xx 확인을 맡는 프로토콜, `NetworkError`, `URLSessionHTTPClient`. API를 모른다 |
| | `SearchRepositoriesEndpoint.swift` | `URLComponents`로 URL 생성(공백·`+`·`#`·한글·`:` 인코딩), GitHub 헤더 |
| | `SearchRepositoriesClient.swift` | 프로토콜 + 구현. `HTTPClient`로 보내고 DTO 디코딩 |
| | `DTO/SearchRepositoriesResponseDTO.swift` | owner가 null인 항목 처리 |
| `GithubSearch/Models/` | `SearchPage.swift` | `receivedCount`(뺀 항목까지 센 개수) 추가 |
| `GithubSearch/Search/` | `SearchResults.swift` | 결과 상태(항목, 총 개수, 받은 개수, 다음 페이지, 로딩, 실패)와 페이지 판정 |
| | `SearchState.swift` | 결과 상태와 요청 번호 추가 |
| | `SearchReducer.swift` | 검색 시작·응답·실패·다음 페이지 전이 |
| | `SearchViewModel.swift` | `fetch` Command 실행(Task, 이전 요청 취소) |
| | `SearchViewController.swift` | 결과 섹션, 총 개수 헤더, 끝 도달 시 다음 페이지 요청 |
| | `RepoCell.swift` | 아바타·이름·owner 셀 |
| `GithubSearch/Image/` | `ImageLoader.swift` | 아바타 메모리 캐시, 재사용 시 요청 취소 |
| `GithubSearch/App/` | `SceneDelegate.swift` | 클라이언트 주입 |
| `GithubSearchTests/` | `SearchRepositoriesEndpointTests.swift`, `SearchReducerTests.swift`(결과 전이), `SearchViewModelTests.swift`(클라이언트 대역) | |

## 2. 추가할 모델·함수

- `SearchResults`: `query`, `items: [GitHubRepo]`, `totalCount`, `receivedCount`, `nextPage`, `isLoading`, `requestID`, `failed`
  - `canLoadMore`: `!isLoading && receivedCount < min(totalCount, 1000)`
  - 항목은 `id`로 중복 제거한다(페이지 사이에 순위가 바뀌어 같은 저장소가 다시 올 수 있다).
- `SearchAction` 추가: `searchResponse(requestID, SearchPage)`, `searchFailed(requestID)`, `loadNextPage`
- `SearchCommand` 변경: `search(String)` → `fetch(query, page, requestID)`, `cancelFetch`
- `HTTPClient.data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)`
  - HTTP 응답이 아니면 `NetworkError.invalidResponse`, 2xx가 아니면 `NetworkError.badStatus(Int)`를 던진다.
  - `URLSessionHTTPClient`는 `URLSession`을 주입받는다(기본 `.shared`). 취소는 `URLSession`의 async API가 Task 취소를 따른다.
- `SearchRepositoriesClient.search(query:page:) async throws -> SearchPage`
  - 기본 구현 `GitHubSearchRepositoriesClient`가 `HTTPClient`를 주입받는다.
  - 전송·상태 코드 에러는 `NetworkError`를 그대로 넘기고, 디코딩 실패만 따로 구분한다. 레이트 리밋 해석은 #6.
- `ImageLoader.image(for:) async -> UIImage?` (`HTTPClient` 재사용, NSCache, 썸네일로 줄여 캐시)

## 3. 화면 흐름

1. 검색 실행(키보드 검색, 최근 검색어 탭) → 이전 요청 취소, 결과를 비우고 1페이지 요청
2. 응답 → "검색 결과 452,000개" 헤더와 목록(아바타, 이름, owner)
3. 마지막 셀이 보이면 다음 페이지 요청 → 목록 뒤에 붙인다. 로딩 중이거나 끝이면 요청하지 않는다
4. 늦게 온 응답(요청 번호가 다름)은 무시한다
5. 검색창을 비우면 요청을 취소하고 최근 검색어로 돌아간다
6. 실패하면 로딩을 멈추고 간단한 문구만 보인다. 자세한 문구와 다시 시도는 #6

## 4. 테스트할 것

- Endpoint: 공백, `+`, `#`, 한글, `:`가 든 검색어와 page가 올바르게 인코딩된다
- `URLSessionHTTPClient`: 2xx는 통과, 그 밖의 상태 코드는 `badStatus`(`URLProtocol` 스텁 세션)
- `GitHubSearchRepositoriesClient`: `HTTPClient` 대역으로 정상 디코딩, `NetworkError` 전달, 깨진 본문을 구분한다
- Reducer: 검색 시작 시 요청 번호 증가·결과 초기화, 응답 반영, 다음 페이지 붙이기, `id` 중복 제거, 마지막 페이지 판정(`min(total, 1000)`), 로딩 중 중복 요청 방지, 늦게 온 응답 무시, 검색창 비우면 취소
- ViewModel: 클라이언트 대역으로 검색 → 결과 반영, 새 검색이 이전 요청을 취소
- DTO: owner가 null인 항목 처리

## 5. 범위 밖

- 레이트 리밋·422·0건 문구, 다음 페이지 실패 시 다시 시도 버튼 → #6
- 중간에서 미리 호출, 푸터 로딩 표시 → #8
- 결과 탭 시 WebView → #5

## 결정 (승인됨: 권장안대로)

- A. `per_page`: 기본값(30) 사용 / 100 지정
  - 30: AGENTS.md의 API 명세(`q`, `page`)를 그대로 따른다. 첫 응답과 아바타 요청이 가볍다.
  - 100: 분당 10회 제한에서 스크롤로 받을 수 있는 양이 많다. 대신 첫 응답이 무겁다.
  - 권장: 30. 명세를 따르고, 레이트 리밋은 #6에서 안내한다.
- B. 결과 상태 위치: 지금 `SearchReducer`에 결과 상태를 더한다 / 결과용 Reducer를 따로 둔다
  - 권장: 같은 Reducer에 `SearchResults`를 하위 상태로 둔다. 검색 실행이 기록과 요청을 같이 일으키므로 한 곳에서 다루는 편이 단순하다.
- C. 입력 중 화면: 이전 결과를 그대로 둔다 / 입력하면 결과를 숨긴다
  - 권장: 그대로 둔다. 검색창을 완전히 비우면 최근 검색어로 돌아간다. #7 자동완성이 들어오면 입력 중 화면을 다시 정한다.
- D. owner가 null인 항목: 목록에서 뺀다 / 기본 아바타와 빈 owner로 보여준다
  - 권장: 뺀다. 페이지 전체 디코딩은 실패하지 않게 하고, 해당 항목만 버린다. 받은 개수 계산에는 포함해 페이지 판정이 어긋나지 않게 한다.
