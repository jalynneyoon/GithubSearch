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
}

nonisolated struct GitHubSearchRepositoriesClient: SearchRepositoriesClient {
    private let http: any HTTPClient

    init(http: any HTTPClient) {
        self.http = http
    }

    func search(query: String, page: Int) async throws -> SearchPage {
        let request = SearchRepositoriesEndpoint.request(query: query, page: page)
        let (data, _) = try await http.data(for: request)
        return try await Self.decode(data)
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
