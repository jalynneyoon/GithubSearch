//
//  GitHubSearchRepositoriesClientTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

private struct StubHTTPClient: HTTPClient {
    let result: Result<Data, NetworkError>

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let data = try result.get()
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw NetworkError.invalidResponse
        }
        return (data, response)
    }
}

struct GitHubSearchRepositoriesClientTests {

    @Test func decodesPage() async throws {
        let body = Data(#"""
        {"total_count": 1, "incomplete_results": false, "items": [
            {"id": 7, "name": "swift", "html_url": "https://github.com/swiftlang/swift",
             "owner": {"login": "swiftlang", "avatar_url": "https://avatars.githubusercontent.com/u/1"}}
        ]}
        """#.utf8)
        let client = GitHubSearchRepositoriesClient(http: StubHTTPClient(result: .success(body)))

        let page = try await client.search(query: "swift", page: 1)

        #expect(page.totalCount == 1)
        #expect(page.items.map(\.ownerLogin) == ["swiftlang"])
    }

    @Test(arguments: [403, 500])
    func passesBadStatusWithoutRateLimitHeadersThrough(status: Int) async {
        let error = NetworkError.badStatus(status, headers: [:])
        let client = GitHubSearchRepositoriesClient(http: StubHTTPClient(result: .failure(error)))

        await #expect(throws: error) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test(arguments: [403, 429])
    func readsRateLimitReset(status: Int) async {
        let headers = ["x-ratelimit-remaining": "0", "x-ratelimit-reset": "1765000000"]
        let client = GitHubSearchRepositoriesClient(
            http: StubHTTPClient(result: .failure(.badStatus(status, headers: headers)))
        )

        await #expect(throws: SearchRepositoriesClientError.rateLimited(
            resetAt: Date(timeIntervalSince1970: 1_765_000_000)
        )) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test func prefersRetryAfterOverReset() async {
        let headers = ["x-ratelimit-remaining": "0", "x-ratelimit-reset": "1765000000", "retry-after": "30"]
        let client = GitHubSearchRepositoriesClient(
            http: StubHTTPClient(result: .failure(.badStatus(429, headers: headers))),
            now: { Date(timeIntervalSince1970: 100) }
        )

        await #expect(throws: SearchRepositoriesClientError.rateLimited(resetAt: Date(timeIntervalSince1970: 130))) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test func rateLimitWithoutResetWaitsOneMinute() async {
        let client = GitHubSearchRepositoriesClient(
            http: StubHTTPClient(result: .failure(.badStatus(403, headers: ["x-ratelimit-remaining": "0"]))),
            now: { Date(timeIntervalSince1970: 100) }
        )

        await #expect(throws: SearchRepositoriesClientError.rateLimited(resetAt: Date(timeIntervalSince1970: 160))) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test func tooManyRequestsWithoutHeadersWaitsOneMinute() async {
        let client = GitHubSearchRepositoriesClient(
            http: StubHTTPClient(result: .failure(.badStatus(429, headers: [:]))),
            now: { Date(timeIntervalSince1970: 100) }
        )

        await #expect(throws: SearchRepositoriesClientError.rateLimited(resetAt: Date(timeIntervalSince1970: 160))) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test func remainingQuotaIsNotRateLimit() async {
        let error = NetworkError.badStatus(403, headers: ["x-ratelimit-remaining": "3", "x-ratelimit-reset": "1"])
        let client = GitHubSearchRepositoriesClient(http: StubHTTPClient(result: .failure(error)))

        await #expect(throws: error) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test func reportsUnprocessableQuery() async {
        let client = GitHubSearchRepositoriesClient(
            http: StubHTTPClient(result: .failure(.badStatus(422, headers: [:])))
        )

        await #expect(throws: SearchRepositoriesClientError.invalidQuery) {
            try await client.search(query: "swift", page: 1)
        }
    }

    @Test func reportsBrokenBodyAsDecodingError() async {
        let client = GitHubSearchRepositoriesClient(http: StubHTTPClient(result: .success(Data("<html>".utf8))))

        await #expect(throws: SearchRepositoriesClientError.decoding) {
            try await client.search(query: "swift", page: 1)
        }
    }
}
