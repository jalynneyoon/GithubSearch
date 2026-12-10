//
//  GatedHTTPClient.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/10/26.
//

import Foundation
@testable import GithubSearch

/// 응답을 테스트가 보낼 때까지 붙잡아 두고, URL별 요청 수와 취소된 요청 수를 센다.
/// 응답을 보낸 뒤 같은 URL로 다시 오는 요청은 바로 돌려줘, 합치기가 깨졌을 때 테스트가 멈추지 않고 요청 수로 드러나게 한다.
actor GatedHTTPClient: HTTPClient {
    private(set) var requestCounts: [URL: Int] = [:]
    private(set) var cancelledCount = 0
    private var pending: [URL: [CheckedContinuation<Data, Error>]] = [:]
    private var responded: Set<URL> = []

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        requestCounts[url, default: 0] += 1
        if responded.contains(url) {
            return (makeImageData(), response)
        }
        let data = try await withCheckedThrowingContinuation { pending[url, default: []].append($0) }
        if Task.isCancelled {
            cancelledCount += 1
        }
        return (data, response)
    }

    func waitingCount(for url: URL) -> Int {
        pending[url]?.count ?? 0
    }

    func respond(to url: URL) {
        responded.insert(url)
        pending.removeValue(forKey: url)?.forEach { $0.resume(returning: makeImageData()) }
    }

    func fail(_ url: URL) {
        pending.removeValue(forKey: url)?.forEach { $0.resume(throwing: URLError(.badServerResponse)) }
    }
}
