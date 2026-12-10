//
//  SearchRepositoriesClient.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated protocol SearchRepositoriesClient: Sendable {
    func search(query: String, page: Int) async throws -> SearchPage
}

nonisolated enum SearchRepositoriesClientError: Error, Equatable, Sendable {
    case decoding
    /// resetAt: 다시 요청할 수 있는 시각. 응답에 시각이 없으면 1분 뒤
    case rateLimited(resetAt: Date?)
    /// 검색어를 처리할 수 없다(422). 같은 검색어로 다시 보내도 똑같이 실패한다
    case invalidQuery
}

nonisolated struct GitHubSearchRepositoriesClient: SearchRepositoriesClient {
    static let searchLimitWindow: TimeInterval = 60

    private let http: any HTTPClient
    private let now: @Sendable () -> Date

    init(http: any HTTPClient, now: @escaping @Sendable () -> Date = Date.init) {
        self.http = http
        self.now = now
    }

    func search(query: String, page: Int) async throws -> SearchPage {
        let request = SearchRepositoriesEndpoint.request(query: query, page: page)
        let data: Data
        do {
            (data, _) = try await http.data(for: request)
        } catch NetworkError.badStatus(let status, let headers) {
            throw interpret(status: status, headers: headers) ?? NetworkError.badStatus(status, headers: headers)
        }
        return try await Self.decode(data)
    }

    // 토큰 없는 검색은 한도를 넘으면 403에 remaining 0과 reset(유닉스 초)이 온다.
    // 429와 retry-after(초)는 2차 제한에서 온다. 403은 권한 문제일 수도 있어 헤더로 가린다.
    private func interpret(status: Int, headers: [String: String]) -> SearchRepositoriesClientError? {
        if status == 422 {
            return .invalidQuery
        }
        guard status == 403 || status == 429 else { return nil }
        let retryAfter = headers["retry-after"].flatMap(TimeInterval.init)
        guard status == 429 || retryAfter != nil || headers["x-ratelimit-remaining"] == "0" else { return nil }
        if let retryAfter {
            return .rateLimited(resetAt: now().addingTimeInterval(retryAfter))
        }
        if let reset = headers["x-ratelimit-reset"].flatMap(TimeInterval.init) {
            return .rateLimited(resetAt: Date(timeIntervalSince1970: reset))
        }
        // 검색 한도는 1분 단위로 채워진다. 시각을 모른다고 멈춤을 풀지 않으면 자동 검색이 끝까지 멈춘다.
        return .rateLimited(resetAt: now().addingTimeInterval(Self.searchLimitWindow))
    }

    // 호출자가 MainActor라 nonisolated async도 메인에서 돈다. 디코딩은 백그라운드로 보낸다.
    @concurrent
    private static func decode(_ data: Data) async throws -> SearchPage {
        do {
            return try JSONDecoder().decode(SearchRepositoriesResponseDTO.self, from: data).toDomain()
        } catch {
            throw SearchRepositoriesClientError.decoding
        }
    }
}
