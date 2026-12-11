# #4 검색 결과 목록

도구: Claude Code (Opus 5.5)

## 플랜과 결정

> 프롬프트: Plan #4

- AI 제안: 5줄 플랜([docs/plans/04-search-results.md](../plans/04-search-results.md))과 결정할 것 4가지. 실제 API를 호출해 1,000개 제한과 페이지 경계(30개씩 34페이지, 100개씩 11페이지는 422)를 확인했다.
- 결정: 4가지 모두 권장안 채택
  - `per_page`: 기본값(30). AGENTS.md의 API 명세를 따른다
  - 결과 상태: 기존 Reducer에 하위 상태로 둔다
  - 입력 중: 이전 결과를 유지하고, 검색창을 비우면 최근 검색어로 돌아간다
  - owner가 null인 항목: 목록에서 빼되 받은 개수에는 센다

## 네트워크 계층

> 프롬프트: SearchRepositoriesClient 은 어떻게 구현할 계획이야 / 추후 확장성을 위해 HTTPClient 는 따로 분리했으면 좋겠는데 / (코드 이미지) 이렇게 구현하면 좋겠어

- AI 제안: Endpoint(요청 생성)와 검색 클라이언트(상태 코드·디코딩)로 나누고, 테스트는 `URLProtocol` 스텁으로 한다.
- 사용자 결정: 전송을 맡는 `HTTPClient`를 따로 둔다. 2xx 확인도 `HTTPClient`가 맡고 `NetworkError.badStatus`를 던진다 → 채택
  - 검색 클라이언트는 디코딩만 하게 되었고, 아바타 로더도 같은 `HTTPClient`를 쓴다.
  - AI가 지적한 점: `badStatus(Int)`에는 헤더가 없어 #6의 레이트 리밋 시각(`X-RateLimit-Reset`)을 전달할 방법을 그때 정해야 한다.

## 구현 메모

- `URLComponents.queryItems`는 `&`, `=`, `#`은 인코딩하지만 `+`는 그대로 둔다. 서버는 쿼리의 `+`를 공백으로 읽으므로 `queryItems`로 만든 뒤 `+`만 `%2B`로 바꿨다. (처음에는 `&`, `=`도 인코딩되지 않는다고 잘못 적고 값을 직접 인코딩했다가 바로잡음)
- 총 개수는 섹션 식별자에 넣었다. 개수가 바뀔 때만 헤더가 다시 그려지고, 페이지를 붙일 때 셀 전체를 다시 그리지 않는다.

## 수정 요청

> 프롬프트: 몇 가지 수정하자
>
> 1. `SearchRepositoriesEndpoint` 주석과 달라 `queryItems`를 쓰고 `+`만 `%2B`로 바꾸기. 문서 `docs/prompts/04`의 같은 설명도 고치기
> 2. `SearchRepositoriesClient` JSON 디코딩이 메인 스레드에서 돌아 `@concurrent`를 붙여
> 3. `SearchViewController` `animatingDifferences: false`로 바뀌어 최근 검색어(#3) 삭제 애니메이션이 사라짐 → 3번을 고친 뒤 `true`로 되돌려

- 결정: 세 가지 모두 사용자 지적대로 고쳤다.
  - 디코딩은 `@concurrent` 함수로 분리했다. 프로토콜 요구사항은 그대로 둔다.
  - 시뮬레이터 녹화로 삭제 애니메이션이 돌아온 것을 확인했다.

## 독립 리뷰

> 프롬프트: Run step-review → Keep requestID only

- AI 제안: 높음은 없었다. 중간 1건, 낮음 3건, 과설계 1건이 나왔다.
- 결정:
  - 다음 페이지가 모두 중복이거나 걸러진 항목뿐이면 마지막 셀이 다시 보이지 않아 페이징이 멈춘다 → 채택. 새 항목이 없고 더 받을 페이지가 있으면 Reducer가 바로 다음 페이지를 요청한다.
  - 늦은 응답을 요청 번호와 `Task.isCancelled` 두 곳에서 막는다 → 요청 번호만 남겼다. Task·취소·응답이 모두 MainActor라 하나로 충분하고, 요청 번호는 Reducer 테스트로 확인할 수 있다.
  - 같은 아바타 동시 다운로드, 캐시 이미지의 한 프레임 깜빡임, 입력마다 스냅샷 재생성 → 보류. 지금 규모에서 영향이 작다.
