//
//  URLSessionHTTPClientTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

// 테스트가 병렬로 돌아도 공유 상태가 없도록 요청 URL의 마지막 경로를 상태 코드로 쓴다.
private final class StatusStubProtocol: URLProtocol {
    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let status = Int(url.lastPathComponent),
              let response = HTTPURLResponse(
                url: url,
                statusCode: status,
                httpVersion: nil,
                headerFields: ["X-RateLimit-Remaining": "0"]
              ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("body".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

struct URLSessionHTTPClientTests {

    private let client: URLSessionHTTPClient = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StatusStubProtocol.self]
        return URLSessionHTTPClient(session: URLSession(configuration: configuration))
    }()

    private func request(status: Int) throws -> URLRequest {
        URLRequest(url: try #require(URL(string: "https://stub.test/status/\(status)")))
    }

    @Test(arguments: [200, 204, 299])
    func passesSuccessfulStatus(_ status: Int) async throws {
        let (data, response) = try await client.data(for: request(status: status))

        #expect(response.statusCode == status)
        #expect(data == Data("body".utf8))
    }

    @Test(arguments: [304, 403, 422, 429, 500])
    func throwsBadStatusWithLowercasedHeadersOtherwise(_ status: Int) async throws {
        let request = try request(status: status)

        let error = await #expect(throws: NetworkError.self) {
            try await client.data(for: request)
        }

        guard case .badStatus(let code, let headers) = error else {
            Issue.record("badStatus가 아니다: \(String(describing: error))")
            return
        }
        #expect(code == status)
        #expect(headers["x-ratelimit-remaining"] == "0")
    }
}
