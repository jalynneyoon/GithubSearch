SCHEME ?= GithubSearch
DEST ?= platform=iOS Simulator,name=iPhone 17 Pro
XCB = xcodebuild -scheme $(SCHEME) -destination '$(DEST)' -quiet

check:
	$(XCB) build
	swiftlint --strict
	$(XCB) test -skip-testing:GithubSearchUITests
