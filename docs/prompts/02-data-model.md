# #2 데이터 모델과 저장소

도구: Claude Code (Opus 5.5)

## 플랜과 결정

> 프롬프트: 데이터모델 플랜 짜줘 / md 문서로 정리해서

- AI 제안: 5줄 플랜([docs/plans/02-data-model.md](../plans/02-data-model.md))과 결정할 것 3가지.

> 프롬프트: A, B는 기본 가정대로, C는 도메인 객체와 DTO 분리해줘

- 결정:
  - 같은 검색어: 공백 정리 + 대소문자 무시 → 채택 (GitHub 검색도 대소문자를 구분하지 않음)
  - 보관 개수: 10개 → 채택
  - owner 디코딩: AI는 `Repository`가 직접 디코딩하는 쪽을 권장 → **기각**. DTO와 도메인 모델을 분리했다.

## 이름

> 프롬프트: RepositoryDTO 는 뭐야 이름 이렇게 두루뭉술하게 지을래?

- AI가 처음 지은 `RepositoryDTO`·`OwnerDTO`·`Repository`는 무엇의 DTO인지 드러나지 않고, `Repository`는 데이터 계층의 Repository 패턴과 헷갈린다.
- 결정: DTO는 GitHub API 스키마 이름을 따라 `RepoSearchResultItemDTO`·`RepoOwnerDTO`, 도메인 모델은 `GitHubRepo`.

## AI가 고친 것

- `UserDefaults`가 `Sendable`이 아니어서 저장소 프로토콜의 `Sendable` 요구로 빌드가 깨졌다. `@unchecked Sendable`로 덮지 않고, 저장소는 메인 액터에서만 쓰므로 프로토콜에서 `Sendable`을 뺐다.

## 독립 리뷰

> 프롬프트: Run step-review on #2

- 구현 맥락을 넘기지 않은 서브에이전트에게 목표·요구사항·주장 목록·검증 명령만 주고 평가를 받았다.
- 지적(중간): 저장된 최근 검색어를 날짜로 다시 정렬해 쌓는 복원 로직 때문에, 같은 시각 항목의 순서가 앱을 다시 켤 때마다 뒤집힌다. 시계가 되돌아가면 실행 중 순서와 재시작 후 순서가 다르다. 메인 세션에서 코드로 확인했다.
- 지적(과설계): 저장되는 값은 이미 정리된 목록이라 복원 시 재정렬이 필요 없다.
- 결정: 복원은 저장된 순서를 그대로 쓰고 10개로만 자른다. 기록 순서를 최신순의 기준으로 둔다. 재시작 경로 왕복 테스트를 먼저 쓰고 실패를 확인한 뒤 고쳤다.
- 함께 반영: `SearchQuery`의 `Equatable` 제거(`==`와 `isSame` 기준 불일치), 디코딩 테스트에 두 번째 항목 단언 추가.
- 남김: owner가 null이면 페이지 전체 디코딩 실패(GitHub 스키마상 nullable, 실제 응답은 미확인) → 에러 처리 이슈(#4·#6)에서 다룬다. `SearchQuery` 타입은 자동완성(#7)에서 재사용할 수 있어 유지.
