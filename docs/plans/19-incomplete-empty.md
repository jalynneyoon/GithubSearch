# 19. `incomplete_results`로 결과 0개가 올 때 안내

- 이슈: #19
- 전체 순서와 다른 항목: `docs/plans/next-items.md`

- 바꿀 파일: `SearchResults.swift`(첫 페이지의 `incompleteResults` 보관), `SearchViewController.swift`(안내 문구), `SearchResultsReducerTests.swift`, `TODO.md`
- 추가할 것: `SearchResults.isIncompleteEmpty`(첫 페이지를 받았고 0개이며 `incompleteResults`가 참)
- 화면 흐름: 0개이고 시간 초과로 덜 찾은 경우 "검색이 오래 걸려 결과를 다 찾지 못했습니다" + 다시 시도 버튼. 다시 시도는 1페이지를 다시 요청한다. 그냥 0개면 지금처럼 "결과가 없습니다"
- 테스트: 0개+incomplete면 안내 상태, 0개+complete면 결과 없음, 결과가 있으면 incomplete여도 목록 그대로, 다시 시도가 1페이지를 요청
- 범위 밖: 결과가 있는데 incomplete인 경우 따로 알리기
- 결정 A. 결과가 있으면서 incomplete일 때: **알리지 않음** 권장 → 승인(목록은 정상으로 보이고 GitHub 웹도 따로 알리지 않는다)

## 구현에서 바꾼 것

- `isIncompleteEmpty`와 화면 코드 변경 대신, 덜 찾은 0개 첫 페이지를 실패 종류 `SearchFailure.incompleteResults`로 넣었다. 바꾼 파일은 `SearchResults.swift`, `SearchFailure.swift`와 테스트 3개다. 기존 실패 표시와 다시 시도 흐름을 그대로 쓰기 때문이다
