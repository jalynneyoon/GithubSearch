# #2 데이터 모델과 저장소 — 플랜

- 이슈: #2
- 브랜치: `feature/2-data-model`
- 완료 조건(TODO 1): RecentSearch 저장·조회 테스트 통과, GitHubRepo·SearchPage 실제 응답 픽스처 디코딩 테스트 통과

## 1. 바꿀 파일

| 위치 | 파일 | 역할 |
| --- | --- | --- |
| `GithubSearch/RecentSearch/` | `SearchQuery.swift` | 검색어 정규화, "같은 검색어" 판단 |
| | `RecentSearch.swift` | 최근 검색어 모델 |
| | `RecentSearches.swift` | 기록·정렬·개수 제한·삭제 순수 로직 |
| | `RecentSearchStorage.swift` | 저장소 프로토콜 + UserDefaults(JSON) 구현 |
| `GithubSearch/Models/` | `GitHubRepo.swift` | 저장소 도메인 모델 |
| | `SearchPage.swift` | 검색 결과 한 페이지 도메인 모델 |
| `GithubSearch/Network/DTO/` | `SearchRepositoriesResponseDTO.swift` | API 응답 DTO와 도메인 매핑 |
| `GithubSearchTests/` | `RecentSearchesTests.swift` | 기록 로직 테스트 |
| | `RecentSearchStorageTests.swift` | 저장·복원 테스트 |
| | `SearchRepositoriesResponseDTOTests.swift` | 픽스처 디코딩·매핑 테스트 |
| | `Fixtures/search_repositories.json` | 실제 API 응답 픽스처 |

## 2. 추가할 모델·함수

- `RecentSearch(query: String, searchedAt: Date)` — Codable
- `SearchQuery` — `init?(_ raw:)`(빈 검색어면 nil), `isSame(as:)`
- `RecentSearches`
  - `record(_ query:, at date:)` — 같은 검색어면 날짜만 갱신하고 맨 위로
  - `remove(_:)`, `clear()`
  - `items` — 최신순 최대 10개(저장 개수와 같음)
- `RecentSearchStorage` 프로토콜 — `load() -> [RecentSearch]`, `save(_:)`
  - `UserDefaultsRecentSearchStorage` — JSON 인코딩, 손상된 데이터는 빈 목록
- `GitHubRepo(id, name, ownerLogin, avatarURL, htmlURL)`, `SearchPage(totalCount, incompleteResults, items)` — 도메인 모델, Codable 아님
- DTO: `SearchRepositoriesResponseDTO` → `toDomain() -> SearchPage`
- 모델·순수 로직 타입은 `nonisolated`(기본 격리가 MainActor라서)
- 날짜는 `at: Date`로 주입해 테스트에서 시각을 고정

## 3. 화면 흐름

없음. 이번 단계는 모델과 저장소만 만든다.

## 4. 테스트할 것

- 기록: 같은 검색어 재검색 시 날짜 갱신·맨 위 이동, 최신순 정렬, 개수 제한, 개별·전체 삭제, 빈 검색어 무시
- 저장소: 저장 후 복원(테스트 전용 UserDefaults suite), 손상된 데이터면 빈 목록
- 디코딩·매핑: 실제 응답 픽스처(GitHub API를 비인증으로 한 번 호출해 받음)

## 5. 범위 밖

- 네트워크(Endpoint, HTTPClient), 화면 상태 → #3, #4
- 자동완성 필터 → #7

## 결정

- A. 같은 검색어: 앞뒤 공백 제거, 연속 공백은 하나로, 대소문자 무시. 목록에는 마지막에 입력한 형태를 보여준다.
- B. 보관 개수: 10개. 화면과 저장 개수를 같게 둔다.
- C. owner 디코딩: DTO와 도메인 분리. `SearchRepositoriesResponseDTO`·`RepoSearchResultItemDTO`·`RepoOwnerDTO`(API 모양 그대로) → `SearchPage`·`GitHubRepo`(앱 모델)로 매핑한다.
- D. 이름: DTO는 GitHub API 스키마 이름(`repo-search-result-item`)을 따른다. 도메인 모델은 Repository 패턴과 헷갈리지 않게 `GitHubRepo`로 한다.

## 승인 후 함께 할 것

- #3 이슈 체크리스트의 "테스트: 기록, 중복 갱신, 정렬, 10개 제한, 삭제"를 이 이슈로 옮기고, #3에는 UI 연결만 남긴다.
