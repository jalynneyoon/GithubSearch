//
//  SearchRepositoriesResponseDTO.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct SearchRepositoriesResponseDTO: Decodable, Sendable {
    let totalCount: Int
    let incompleteResults: Bool
    let items: [RepoSearchResultItemDTO]

    enum CodingKeys: String, CodingKey {
        case totalCount = "total_count"
        case incompleteResults = "incomplete_results"
        case items
    }

    func toDomain() -> SearchPage {
        SearchPage(
            totalCount: totalCount,
            incompleteResults: incompleteResults,
            items: items.compactMap { $0.toDomain() },
            receivedCount: items.count
        )
    }
}

nonisolated struct RepoSearchResultItemDTO: Decodable, Sendable {
    let id: Int
    let name: String
    let htmlURL: URL
    // API 스키마에서 owner는 nullable이다. 한 항목 때문에 페이지 전체 디코딩이 실패하지 않게 한다.
    let owner: RepoOwnerDTO?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case htmlURL = "html_url"
        case owner
    }

    func toDomain() -> GitHubRepo? {
        guard let owner else { return nil }
        return GitHubRepo(
            id: id,
            name: name,
            ownerLogin: owner.login,
            avatarURL: owner.avatarURL,
            htmlURL: htmlURL
        )
    }
}

nonisolated struct RepoOwnerDTO: Decodable, Sendable {
    let login: String
    let avatarURL: URL

    enum CodingKeys: String, CodingKey {
        case login
        case avatarURL = "avatar_url"
    }
}
