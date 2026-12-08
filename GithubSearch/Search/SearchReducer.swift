//
//  SearchReducer.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated enum SearchReducer {

    static func reduce(_ state: inout SearchState, _ action: SearchAction) -> [SearchCommand] {
        switch action {
        case .queryChanged(let query):
            state.query = query
            return []

        case .submit(let raw, let date), .selectRecent(let raw, let date):
            guard let query = SearchQuery(raw) else { return [] }
            state.query = query.text
            state.recentSearches.record(query.text, at: date)
            return [.saveRecents(state.recentSearches.items), .search(query.text)]

        case .deleteRecent(let query):
            state.recentSearches.remove(query)
            return [.saveRecents(state.recentSearches.items)]

        case .clearRecents:
            state.recentSearches.clear()
            return [.saveRecents([])]
        }
    }
}
