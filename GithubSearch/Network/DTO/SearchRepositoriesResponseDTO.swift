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
            items: items.map { $0.toDomain() }
        )
    }
}

nonisolated struct RepoSearchResultItemDTO: Decodable, Sendable {
    let id: Int
    let name: String
    let htmlURL: URL
    let owner: RepoOwnerDTO

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case htmlURL = "html_url"
        case owner
    }

    func toDomain() -> GitHubRepo {
        GitHubRepo(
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
