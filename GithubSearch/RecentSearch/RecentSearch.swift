//
//  RecentSearch.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct RecentSearch: Codable, Equatable, Sendable {
    let query: String
    let searchedAt: Date
}
