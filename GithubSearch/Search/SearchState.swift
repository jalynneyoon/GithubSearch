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
    var results: SearchResults?
    // 응답이 늦게 와도 지금 기다리는 요청인지 가려내기 위한 번호
    var requestID = 0

    var isShowingRecentSearches: Bool {
        SearchQuery(query) == nil
    }

    var visibleRecentQueries: [String] {
        isShowingRecentSearches ? recentSearches.items.map(\.query) : []
    }

    var isShowingEmptyRecents: Bool {
        isShowingRecentSearches && recentSearches.items.isEmpty
    }

    var visibleResults: SearchResults? {
        isShowingRecentSearches ? nil : results
    }
}

nonisolated enum SearchAction: Equatable, Sendable {
    case queryChanged(String)
    case submit(String, searchedAt: Date)
    case selectRecent(String, searchedAt: Date)
    case deleteRecent(String)
    case clearRecents
    case loadNextPage
    case retry
    case searchResponse(requestID: Int, SearchPage)
    case searchFailed(requestID: Int, SearchFailure)
}

nonisolated enum SearchCommand: Equatable, Sendable {
    case saveRecents([RecentSearch])
    case fetch(query: String, page: Int, requestID: Int)
    case cancelFetch
}
