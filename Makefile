SCHEME ?= GithubSearch
# 기기 이름을 고정하면 그 시뮬레이터가 없는 장비에서 실패한다. DEST를 주지 않으면 설치된 iPhone 시뮬레이터 하나를 고른다.
ifeq ($(origin DEST), undefined)
SIM_ID := $(shell xcrun simctl list devices available | sed -nE 's/^ +iPhone.+ \(([0-9A-F-]{36})\).*/\1/p' | head -1)
DEST := platform=iOS Simulator,id=$(SIM_ID)
endif
XCB = xcodebuild -scheme $(SCHEME) -destination '$(DEST)' -quiet

# 다른 세션의 작업 폴더(.claude/worktrees)가 저장소 안에 생겨도 검사하지 않게 swiftlint 대상 폴더를 정한다.
check:
	$(XCB) build
	swiftlint lint --strict GithubSearch GithubSearchTests GithubSearchUITests
	$(XCB) test -skip-testing:GithubSearchUITests
