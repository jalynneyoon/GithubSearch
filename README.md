# GithubSearch

GitHub 저장소 검색 iOS 앱

## 실행 환경
- Xcode 26.3, iOS 16.0 이상
- Swift 6 (strict concurrency, 기본 격리 MainActor)
- 외부 라이브러리 없음
- 검사: `make check` (빌드 → SwiftLint → 단위 테스트)
  - SwiftLint가 필요하다: `brew install swiftlint`
  - 설치된 iPhone 시뮬레이터 하나를 골라 실행한다. 기기를 정하려면 `make check DEST='platform=iOS Simulator,name=iPhone 17'`

## 구현 범위
- [ ] 검색 화면: 최근 검색어(최대 10개, 최신순, 개별·전체 삭제, 앱 재시작 후 유지, 선택 시 검색)
- [ ] 검색 결과 화면: 목록, 총 결과 수, 아바타·이름·owner, 선택 시 WebView
- [ ] 추가 구현: 자동완성, 다음 페이지 미리 호출, 로딩 상태

## 구조
작성 예정

## 설계 결정과 근거
작성 예정

## 알려진 한계
작성 예정

## AI 활용
- 작업 규칙: [AGENTS.md](AGENTS.md)
- 프롬프트 기록: [docs/prompts/](docs/prompts/) (이슈 단위)
