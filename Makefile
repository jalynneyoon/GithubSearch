SCHEME ?= GithubSearch
DEST ?= platform=iOS Simulator,name=iPhone 17 Pro
XCB = xcodebuild -scheme $(SCHEME) -destination '$(DEST)' -quiet

# 다른 세션의 작업 폴더(.claude/worktrees)가 저장소 안에 생겨도 검사하지 않게 swiftlint 대상 폴더를 정한다.
check:
	$(XCB) build
	swiftlint lint --strict GithubSearch GithubSearchTests GithubSearchUITests
	$(XCB) test -skip-testing:GithubSearchUITests
