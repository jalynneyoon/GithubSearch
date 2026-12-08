//
//  SearchState.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct SearchState: Equatable, Sendable {
    var query = ""
    var recentSearches = RecentSearches()

    var isShowingRecentSearches: Bool {
        SearchQuery(query) == nil
    }

    var visibleRecentQueries: [String] {
        isShowingRecentSearches ? recentSearches.items.map(\.query) : []
    }

    var isShowingEmptyRecents: Bool {
        isShowingRecentSearches && recentSearches.items.isEmpty
    }
}

nonisolated enum SearchAction: Equatable, Sendable {
    case queryChanged(String)
    case submit(String, searchedAt: Date)
    case selectRecent(String, searchedAt: Date)
    case deleteRecent(String)
    case clearRecents
}

nonisolated enum SearchCommand: Equatable, Sendable {
    case saveRecents([RecentSearch])
    case search(String)
}
