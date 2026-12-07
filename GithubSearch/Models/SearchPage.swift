//
//  SearchPage.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct SearchPage: Equatable, Sendable {
    let totalCount: Int
    let incompleteResults: Bool
    let items: [GitHubRepo]
}
