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

    @Test func passesNetworkErrorThrough() async {
        let client = GitHubSearchRepositoriesClient(http: StubHTTPClient(result: .failure(.badStatus(403))))

        await #expect(throws: NetworkError.badStatus(403)) {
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
