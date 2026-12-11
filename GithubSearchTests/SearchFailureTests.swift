//
//  SearchFailureTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/9/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct SearchFailureTests {

    private let seoul = TimeZone(identifier: "Asia/Seoul")!

    @Test func classifiesClientErrors() {
        let resetAt = Date(timeIntervalSince1970: 1_765_000_000)

        #expect(SearchFailure(error: SearchRepositoriesClientError.rateLimited(resetAt: resetAt))
            == .rateLimited(resetAt: resetAt))
        #expect(SearchFailure(error: SearchRepositoriesClientError.invalidQuery) == .invalidQuery)
    }

    @Test(arguments: [
        URLError.Code.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
        .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed
    ])
    func classifiesOfflineURLErrors(code: URLError.Code) {
        #expect(SearchFailure(error: URLError(code)) == .offline)
    }

    @Test(arguments: [
        URLError(.timedOut),
        URLError(.badServerResponse),
        NetworkError.badStatus(500, headers: [:]),
        SearchRepositoriesClientError.decoding
    ] as [any Error])
    func classifiesOthers(error: any Error) {
        #expect(SearchFailure(error: error) == .other)
    }

    @Test func onlyInvalidQueryIsNotRetryable() {
        #expect(SearchFailure.invalidQuery.isRetryable == false)
        #expect(SearchFailure.rateLimited(resetAt: nil).isRetryable)
        #expect(SearchFailure.offline.isRetryable)
        #expect(SearchFailure.other.isRetryable)
        #expect(SearchFailure.incompleteResults.isRetryable)
    }

    @Test func incompleteResultsMessageAsksToRetry() {
        #expect(SearchFailure.incompleteResults.message()
            == "검색이 오래 걸려 결과를 다 찾지 못했습니다. 다시 시도해 주세요")
    }

    @Test func rateLimitMessageShowsResetTime() {
        // 2025-12-06 03:41:40 UTC = 12:41 KST
        let failure = SearchFailure.rateLimited(resetAt: Date(timeIntervalSince1970: 1_764_992_500))

        #expect(failure.message(timeZone: seoul) == "요청이 많아 잠시 검색할 수 없습니다. 오후 12:41 이후 다시 시도해 주세요")
    }

    @Test func rateLimitMessageWithoutTime() {
        #expect(SearchFailure.rateLimited(resetAt: nil).message(timeZone: seoul)
            == "요청이 많아 잠시 검색할 수 없습니다. 잠시 후 다시 시도해 주세요")
    }
}
