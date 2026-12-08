# #6 에러·빈 상태와 기본 UX — 플랜

- 이슈: #6
- 브랜치: `feature/6-errors-empty-states`
- 완료 조건(TODO 5): 실패·0건·로딩·레이트 리밋(다시 시도 가능 시각) 화면이 있다. 리뷰 지적 반영
- 이슈 체크리스트: 레이트 리밋 시각 안내 / 422·네트워크 실패 문구 / 0건 문구 / 다음 페이지 실패 시 기존 결과 유지와 다시 시도 / 다크 모드·Dynamic Type·키보드 내리기

## API 확인 (2026-12-09, 토큰 없음)

- 같은 검색을 12번 연속 보냈다. 1~10번은 200이고 `x-ratelimit-remaining`이 9에서 0까지 줄었다. 11·12번은 **403**이었다.
- 403 응답에는 `x-ratelimit-remaining: 0`, `x-ratelimit-reset`(유닉스 초, 약 1분 뒤)이 있었다. `Retry-After`는 없었고 429도 오지 않았다.
- 429와 `Retry-After`는 GitHub 문서상 2차 제한에서 올 수 있어 같이 처리한다.
- 422는 #4에서 1,000개를 넘는 페이지로 확인했다. 지금은 1,000개에서 멈추므로 주로 처리할 수 없는 검색어에서 온다.

## 1. 바꿀 파일

| 위치 | 파일 | 역할 |
| --- | --- | --- |
| `GithubSearch/Network/` | `HTTPClient.swift` | `badStatus`에 응답 헤더를 담는다 |
| | `SearchRepositoriesClient.swift` | 403·429 + 레이트 리밋 헤더 → `rateLimited(resetAt:)`, 422 → `invalidQuery`로 해석 |
| `GithubSearch/Search/` | `SearchFailure.swift` (새 파일) | 실패 종류(레이트 리밋·잘못된 검색어·오프라인·그 밖)와 문구 |
| | `SearchResults.swift` | `isLoading`·`hasFailed`·`reachedEmptyPage` → `paging: Paging` 하나로, 0건 판정 |
| | `SearchState.swift`, `SearchReducer.swift` | `searchFailed`에 실패 종류, `retry` 액션 |
| | `SearchViewModel.swift` | 에러를 실패 종류로 바꿔 전달, `retry()` |
| | `SearchViewController.swift` | 첫 페이지 로딩·0건·실패 화면(`StatusView`), 목록 끝 다시 시도 행. #4 리뷰 지적: `Section.results(totalCountText:)`(14번 줄)가 총 개수를 품고 있어 개수가 바뀔 때마다 섹션 전체가 다시 그려지고, 결정 C의 상태 행도 같은 섹션이라 함께 다시 그려진다 → 섹션은 `.results` 하나로 고정하고 보이는 헤더만 갱신한다 |
| `GithubSearch/Shared/` (새 폴더) | `StatusView.swift` (새 파일) | 웹 화면의 실패 화면을 떼어 만든 공용 뷰. 가운데 문구 + 선택적 버튼 + 선택적 로딩 표시 |
| | `URLError+Offline.swift` (새 파일) | 검색·웹 화면이 같이 쓰는 오프라인 판정 `isOffline` |
| `GithubSearch/RepoWeb/` | `WebLoadFailure.swift` | 오프라인 판정을 `URLError.isOffline`으로 바꾼다 |
| | `RepoWebViewController.swift` | 직접 만든 실패 화면(`failureView`·`failureLabel`·`configureFailureView`)을 `StatusView`로 교체, 툴바 겹침 처리(결정 F) |
| `GithubSearchTests/` | HTTPClient·검색 클라이언트·`SearchFailure`·결과 Reducer·ViewModel 테스트 | |
| `TODO.md` | | 4번 완료(#5 머지), 5번 진행 |

## 2. 추가할 모델·함수

- `NetworkError.badStatus(Int, headers: [String: String])` — 헤더 이름은 소문자로 맞춘다
- `SearchRepositoriesClientError`: `.decoding` + `.rateLimited(resetAt: Date?)`, `.invalidQuery`
  - 429는 항상 레이트 리밋. 403은 `x-ratelimit-remaining: 0` 또는 `retry-after`가 있을 때만 레이트 리밋. `retry-after`(초)가 있으면 지금+초, 없으면 `x-ratelimit-reset`, 둘 다 없으면 시각 없음 (리뷰 반영)
- `SearchFailure` (`nonisolated enum`): `.rateLimited(resetAt: Date?)`, `.invalidQuery`, `.offline`, `.other`
  - `init(error:)`: 클라이언트 에러와 `URLError`를 분류
  - `message(timeZone:) -> String`: 예) "요청이 많아 잠시 검색할 수 없습니다. 오후 12:41 이후 다시 시도해 주세요"
- `SearchResults.Paging` (`nonisolated enum`): `.ready`, `.loading`, `.failed(SearchFailure)`, `.finished`
  - 세 Bool이 함께 바뀌어야 하는 조합(로딩 중이면서 실패 등)을 타입으로 막는다
  - `canLoadNextPage`는 `.ready`이고 첫 페이지를 받은 뒤일 때만 참
- `SearchResults`: `hasNoResults`(첫 페이지를 받았고 총 0건)
  - 다음 페이지의 422는 실패가 아니라 `.finished`로 끝낸다. 이미 결과가 보이는 상태라 "검색어를 바꿔" 안내가 맞지 않다 (리뷰 반영)
- `SearchAction.retry`: 실패한 페이지(첫 페이지면 1, 아니면 다음 페이지)를 다시 요청
- `StatusView` (`UIView`): 화면 전체를 덮는 배경 + 가운데 스택
  - `show(message:actionTitle:action:)`, `showLoading()`, `hide()` — 버튼은 제목과 동작이 있을 때만 보인다
  - 지금 웹 화면 실패 화면의 동작을 그대로 옮긴다: `systemBackground` 배경, `accessibilityViewIsModal`, 읽기 폭 안에서 안전 영역 세로 가운데, Dynamic Type 본문 글꼴
  - 웹 화면: 실패 문구 + "다시 시도" / 검색 화면: 로딩, 0건 문구(버튼 없음), 실패 문구 + "다시 시도"
- `SearchFailure.isRetryable`: `.invalidQuery`만 거짓. 같은 검색어로 다시 보내도 똑같이 실패하기 때문이다
- 결과 헤더 갱신: `Section`은 `.recent`, `.results`로 고정한다. 헤더 등록 핸들러는 섹션 식별자 대신 현재 결과의 `totalCountText`를 읽는다. 총 개수가 바뀌면 `supplementaryView(forElementKind:at:)`로 보이는 헤더만 찾아 문구를 바꾼다. 화면 밖 헤더는 다시 꺼낼 때 등록 핸들러가 최신 값으로 그린다
- 오프라인 판정은 `WebLoadFailure`와 같은 코드 목록을 쓰므로 `URLError` 확장 하나(`isOffline`)로 합친다
  - 지금 목록: `notConnectedToInternet`, `networkConnectionLost`, `dataNotAllowed`
  - 추가: `cannotFindHost`, `cannotConnectToHost`, `dnsLookupFailed`
  - `timedOut`은 결정 H

## 3. 화면 흐름

1. 검색 실행 → 첫 페이지를 받는 동안 가운데 로딩 표시
2. 0건 → "'검색어'에 대한 검색 결과가 없습니다"
3. 첫 페이지 실패 → 가운데 실패 문구. `isRetryable`이면 "다시 시도" 버튼을 붙인다
   - 422(`invalidQuery`) → 버튼 없이 "검색어를 바꿔 다시 검색해 주세요" 같은 문구만 보인다
4. 다음 페이지 실패 → 기존 결과를 두고 목록 끝에 실패 문구 행. `isRetryable`이면 "다시 시도" 행이 되고, 누르면 그 페이지를 다시 요청
5. 레이트 리밋 → 문구에 다시 시도할 수 있는 시각
6. 키보드: 목록을 끌면 내리고(이미 적용), 검색 실행·최근 검색어 선택 시 내린다(이미 적용). 둘 다 동작 확인만 한다
7. 다크 모드·Dynamic Type(가장 큰 크기 포함)에서 검색·결과·웹 화면을 점검하고, 깨지는 곳만 고친다
8. #3에서 미룬 빈 최근 검색어 문구 위치를 키보드가 올라온 상태에서 확인한다

## 4. 테스트할 것

- `URLSessionHTTPClient`: 2xx가 아니면 상태 코드와 헤더를 함께 던진다
- 검색 클라이언트: 403+remaining 0 → `rateLimited(reset 시각)`, 429+retry-after → 지금+초, 레이트 리밋 헤더 없는 403 → `badStatus` 그대로, 422 → `invalidQuery`
- `SearchFailure`: 분류(오프라인 `URLError`, 클라이언트 에러, 그 밖)와 문구(시각 있음·없음, 고정 시간대), `isRetryable`(`.invalidQuery`만 거짓)
- `URLError.isOffline`: 추가한 `cannotFindHost`·`cannotConnectToHost`·`dnsLookupFailed`가 오프라인으로 분류된다
- `WebLoadFailureTests` 기대값 변경: 지금 "그 밖의 URL 에러 → genericMessage" 인자에 있는 `cannotFindHost`를 오프라인 테스트 인자로 옮기고 `cannotConnectToHost`·`dnsLookupFailed`도 오프라인 쪽에 더한다. `timedOut`은 결정 H에 따라 둘 중 한쪽에 둔다
- Reducer: 요청 시작 → `.loading`, 응답 → `.ready` 또는 끝이면 `.finished`, 실패 → `.failed(종류)`, 첫 페이지 실패 후 `retry` → 1페이지, 다음 페이지 실패 후 `retry` → 그 페이지, 실패가 아니거나 `isRetryable`이 거짓이면 `retry` 무시, 0건 판정
- ViewModel: 클라이언트 대역이 던진 에러가 실패 종류로 반영된다
- `StatusView`는 UI라 단위 테스트 대신 시뮬레이터로 확인한다. 웹 화면 실패·다시 시도가 #5와 같게 동작하는지(임시 빌드) 다시 본다
- 시뮬레이터: 총 개수가 바뀔 때 헤더 문구만 바뀌고 목록과 상태 행은 다시 그려지지 않는다
- 시뮬레이터: 레이트 리밋(실제로 11번 검색), 0건, 실패 화면은 #5처럼 임시 빌드, 다크 모드·Dynamic Type

## 5. 범위 밖

- 다음 페이지를 받는 동안 목록 끝 로딩 표시, 끝에 닿기 전 미리 호출 → #8
- 레이트 리밋 시각이 되면 자동으로 다시 요청하기
- 토큰 인증으로 한도 늘리기

## 결정 (승인 대기)

- A. 레이트 리밋 정보 전달: `badStatus`에 헤더를 담고 검색 클라이언트가 해석 / `HTTPClient`가 직접 레이트 리밋을 판정
  - 권장: 앞쪽. `HTTPClient`는 API를 모르는 채로 두고, GitHub 헤더 해석은 GitHub 클라이언트에 둔다.
- B. 페이징 상태: `isLoading`·`hasFailed`·`reachedEmptyPage`를 `Paging` enum 하나로 합치고 실패 종류는 `.failed(SearchFailure)`에 담는다 / Bool은 두고 `failure: SearchFailure?`만 더한다
  - 권장: `Paging` enum. 불가능한 조합이 사라지고, 문구와 시각 계산은 `SearchFailure`에서 따로 테스트할 수 있다.
- C. 다음 페이지 실패 표시: 목록 끝 상태 행(diffable 항목) / 컬렉션 뷰 푸터(supplementary)
  - 상태 행: 같은 스냅샷으로 그리고, 탭은 셀 선택 하나로 처리한다. #8의 로딩 행도 같은 방식으로 붙일 수 있다.
  - 푸터: 섹션 구성과 별도로 다시 그려야 해 상태가 바뀔 때마다 푸터 갱신을 따로 챙겨야 한다.
  - 권장: 상태 행.
- D. 레이트 리밋 다시 시도: 시각 안내 + 버튼 항상 활성 / 시각까지 버튼 비활성 / 시각에 자동 재시도
  - 권장: 시각 안내 + 버튼 항상 활성. 비활성은 타이머가 필요하고, 자동 재시도는 사용자가 다른 화면에 있을 때도 요청이 나간다.
- E. 0건 문구에 검색어 넣기: 넣는다 / 넣지 않는다
  - 권장: 넣는다. 어떤 검색어가 0건인지 바로 보인다.
- F. 웹 화면 툴바 겹침(iOS 26): 웹 아래 끝을 툴바 위로 올린다 / 시스템 기본(웹이 툴바 뒤까지)대로 둔다
  - 권장: 구현하며 두 방식을 시뮬레이터로 비교한다. GitHub 아래 고정 바("Code" 버튼)가 툴바에 가려 누를 수 없으면 올리고, 누를 수 있으면 기본대로 둔다.
- G. 상태 화면 공유: 웹 화면의 실패 화면을 `StatusView`로 떼어 두 화면이 같이 쓴다 / 검색 화면용 `SearchStatusView`를 따로 만든다
  - 공유: 문구·버튼 모양과 접근성 처리가 한 곳에 있다. 웹 화면 코드를 함께 바꾸므로 #5 동작을 다시 확인해야 한다.
  - 따로: 웹 화면은 그대로지만 거의 같은 뷰가 둘 생긴다.
  - 사용자 요청: 공유.
- H. `timedOut` 분류: 오프라인에 넣는다 / 그 밖(`.other`, 일반 문구 + 다시 시도)에 둔다 / 별도 종류 `.timedOut`("응답이 늦습니다")을 만든다
  - 오프라인: 연결이 아주 느릴 때는 맞지만, 연결된 상태에서 서버가 느려도 "인터넷에 연결되어 있지 않습니다"로 잘못 안내한다.
  - 그 밖: 원인을 단정하지 않고 다시 시도를 준다. 종류와 문구가 늘지 않는다.
  - 별도 종류: 안내가 가장 정확하지만 검색·웹 화면 모두에 문구와 테스트가 하나씩 늘어난다.
  - 권장: 그 밖. 지금 `WebLoadFailureTests`의 기대값(일반 문구)도 그대로 유지된다.
