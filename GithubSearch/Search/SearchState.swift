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
    // 검색어를 지우면 결과와 실패도 화면에서 빠지므로, 자동 검색을 멈출 시각은 결과 밖에 따로 둔다.
    var autoSearchPausedUntil: Date?
    // 검색어를 지울 때 받아 둔 결과. 같은 검색어를 다시 검색하면 요청 없이 되살린다.
    // results에 그대로 두면 다른 검색어를 치는 동안에도 옛 목록이 보여 따로 둔다.
    var stashedResults: SearchResults?

    var isShowingRecentSearches: Bool {
        SearchQuery(query) == nil
    }

    var visibleRecents: [RecentSearch] {
        isShowingRecentSearches ? recentSearches.items : []
    }

    // 결과를 받은 검색어와 입력이 같으면 검색을 마친 상태로 보고, 다를 때만 새로 입력 중인 것으로 본다.
    var visibleSuggestions: [RecentSearch] {
        guard let query = SearchQuery(query) else { return [] }
        if let results, query.isSame(as: results.query) { return [] }
        return recentSearches.suggestions(for: query)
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
    /// 입력을 멈추고 디바운스 시간이 지났다
    case autoSearch(String, requestedAt: Date)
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
    case scheduleAutoSearch(String)
    case cancelAutoSearch
}
