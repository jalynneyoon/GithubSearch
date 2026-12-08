//
//  WebLoadFailureTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct WebLoadFailureTests {

    @Test func ignoresCancelledNavigation() {
        #expect(WebLoadFailure.message(for: URLError(.cancelled)) == nil)
    }

    @Test(arguments: [
        URLError.Code.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
        .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed
    ])
    func reportsOffline(code: URLError.Code) {
        #expect(WebLoadFailure.message(for: URLError(code)) == WebLoadFailure.offlineMessage)
    }

    @Test(arguments: [URLError.Code.timedOut, .badServerResponse, .secureConnectionFailed])
    func reportsOtherURLErrors(code: URLError.Code) {
        #expect(WebLoadFailure.message(for: URLError(code)) == WebLoadFailure.genericMessage)
    }

    @Test func ignoresInterruptedFrameLoad() {
        let error = NSError(domain: "WebKitErrorDomain", code: 102)

        #expect(WebLoadFailure.message(for: error) == nil)
    }

    @Test(arguments: [100, 101, 103, 204])
    func reportsOtherWebKitErrors(code: Int) {
        let error = NSError(domain: "WebKitErrorDomain", code: code)

        #expect(WebLoadFailure.message(for: error) == WebLoadFailure.genericMessage)
    }
}
