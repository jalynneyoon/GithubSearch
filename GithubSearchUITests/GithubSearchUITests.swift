//
//  GithubSearchUITests.swift
//  GithubSearchUITests
//
//  Created by JohyeonYoon on 12/7/26.
//

import XCTest

final class GithubSearchUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchShowsSearchScreen() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["GitHub 검색"].waitForExistence(timeout: 5))
    }
}
