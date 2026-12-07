# #2 데이터 모델과 저장소

도구: Claude Code (Opus 5.5)

## 플랜과 결정

> 프롬프트: 데이터모델 플랜 짜줘 / md 문서로 정리해서

- AI 제안: 5줄 플랜([docs/plans/02-data-model.md](../plans/02-data-model.md))과 결정할 것 3가지.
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
