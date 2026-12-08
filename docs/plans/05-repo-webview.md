# #5 저장소 WebView — 플랜

- 이슈: #5 (요구사항 2-4)
- 브랜치: `feature/5-repo-webview`
- 완료 조건(TODO 4): 결과를 누르면 WKWebView로 `html_url`이 열리고, 로딩 진행과 실패 표시가 보인다
- 이슈 체크리스트: 결과 선택 시 `html_url` 열기 / 로딩 진행 표시, 실패 처리 / 뒤로·앞으로 이동

## 1. 바꿀 파일

| 위치 | 파일 | 역할 |
| --- | --- | --- |
| `GithubSearch/RepoWeb/` | `RepoWebViewController.swift` (새 파일) | `WKWebView`, 진행 막대, 실패 화면, 뒤로·앞으로·새로고침 툴바 |
| | `WebLoadFailure.swift` (새 파일) | 탐색 에러를 "보여줄 실패 / 무시할 취소"로 나누는 순수 함수 |
| `GithubSearch/Search/` | `SearchViewController.swift` | 결과 셀 선택 시 웹 화면으로 push, 돌아오면 선택 해제 |
| `GithubSearchTests/` | `WebLoadFailureTests.swift` (새 파일) | 에러 분류 |
| `TODO.md` | | 3번 완료(#4 머지), 4번 진행 |

## 2. 추가할 모델·함수

- `RepoWebViewController(url: URL, title: String)`
  - `WKWebView`의 `estimatedProgress`, `canGoBack`, `canGoForward`, `isLoading`을 KVO로 관찰해 진행 막대와 툴바 버튼 상태를 갱신한다.
  - `WKNavigationDelegate`의 `didFailProvisionalNavigation`, `didFail`에서 실패를 받는다.
  - `target="_blank"` 링크는 `WKUIDelegate`에서 같은 웹 화면에 연다. 처리하지 않으면 눌러도 아무 일이 없다.
- `WebLoadFailure.message(for error: Error) -> String?` (`nonisolated`)
  - `NSURLErrorCancelled`(빠르게 다른 링크를 누를 때 이전 탐색이 취소됨)는 `nil`, 실패로 보이지 않는다.
  - 오프라인(`NSURLErrorNotConnectedToInternet` 등)과 그 밖의 에러는 문구를 다르게 준다.

## 3. 화면 흐름

1. 결과 셀 탭 → 웹 화면 push. 제목은 저장소 이름
2. 로딩 중 → 내비게이션 바 아래 진행 막대가 차오르고, 끝나면 숨긴다
3. 실패 → 웹 위에 문구와 "다시 시도" 버튼. 누르면 같은 URL을 다시 불러온다
4. 하단 툴바: 뒤로·앞으로(가능할 때만 활성), 새로고침
5. 내비게이션 바 뒤로 버튼·화면 가장자리 스와이프 → 검색 화면으로 돌아가고, 결과 목록과 스크롤 위치는 그대로

## 4. 테스트할 것

- 단위: `WebLoadFailure`가 취소는 무시하고, 오프라인과 그 밖의 에러에 각각 문구를 준다
- 시뮬레이터:
  - 결과 탭 → 저장소 페이지가 열리고 진행 막대가 보였다가 사라진다
  - 페이지 안 링크 이동 후 뒤로·앞으로 버튼 활성 상태와 동작
  - 실패: 시뮬레이터에서 네트워크를 끊기 어렵다면 잘못된 URL로 임시 확인하고, 확인 방법을 기록에 남긴다
  - 돌아오면 목록·스크롤 위치 유지
- 웹 화면 자체(KVO, 델리게이트)는 단위 테스트하지 않는다. `WKWebView`를 대역으로 바꾸려면 감싸는 계층이 필요해 지금 규모에 비해 과하다.

## 5. 범위 밖

- Safari로 열기, 공유 버튼 → TODO `다음에` 후보
- 웹 페이지 캐시·오프라인 보기 (범위 밖: 오프라인 결과 저장)
- 검색 화면의 실패·0건·로딩 화면 → #6

## 결정 (승인됨: 권장안대로)

- A. 여는 방식: 내비게이션 push / 모달
  - push: 뒤로 버튼과 가장자리 스와이프로 자연스럽게 돌아가고, 검색 화면이 그대로 남는다.
  - 모달: 닫기 버튼이 필요하고, 웹 안의 뒤로 가기와 화면 닫기가 헷갈리지 않는다.
  - 권장: push.
- B. 화면 전환 위치: `SearchViewController`가 직접 push / 화면 전환을 밖(SceneDelegate 등)에서 주입
  - 권장: 직접 push. 이동할 화면이 하나뿐이라 전환 계층을 따로 두면 쓰는 곳이 한 곳뿐인 추상화가 된다.
- C. 실패 표시: 웹 위에 문구와 "다시 시도" 버튼 / 알림창(alert)
  - 권장: 웹 위 문구와 버튼. 알림창은 닫으면 빈 화면만 남는다.
- D. 웹 안 스와이프 뒤로 가기(`allowsBackForwardNavigationGestures`): 켠다 / 끈다
  - 켜면: Safari와 같은 조작. 대신 웹 기록이 있을 때 가장자리 스와이프가 화면 닫기가 아니라 웹 뒤로 가기가 된다.
  - 끄면: 가장자리 스와이프는 항상 검색 화면으로 돌아가고, 웹 안 이동은 툴바 버튼으로만 한다.
  - 권장: 끈다. 두 동작이 같은 제스처를 두고 겹치지 않게 하고, 툴바로 이슈의 뒤로·앞으로 요구를 채운다.
