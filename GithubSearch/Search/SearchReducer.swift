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
            return changeQuery(to: query, &state)

        case .submit(let raw, let date), .selectRecent(let raw, let date):
            return search(raw, at: date, &state)

        case .deleteRecent(let query):
            state.recentSearches.remove(query)
            return [.saveRecents(state.recentSearches.items)]

        case .clearRecents:
            state.recentSearches.clear()
            return [.saveRecents([])]

        case .loadNextPage:
            guard state.results?.canLoadNextPage == true else { return [] }
            return fetch(&state)

        case .searchResponse(let requestID, let page):
            return receive(requestID, &state) { $0.append(page) }

        case .searchFailed(let requestID):
            return receive(requestID, &state) { $0.fail() }
        }
    }

    private static func changeQuery(to query: String, _ state: inout SearchState) -> [SearchCommand] {
        state.query = query
        guard SearchQuery(query) == nil, state.results != nil else { return [] }
        state.results = nil
        return [.cancelFetch]
    }

    private static func search(_ raw: String, at date: Date, _ state: inout SearchState) -> [SearchCommand] {
        guard let query = SearchQuery(raw) else { return [] }
        state.query = query.text
        state.recentSearches.record(query.text, at: date)
        state.results = SearchResults(query: query.text)
        return [.saveRecents(state.recentSearches.items)] + fetch(&state)
    }

    private static func fetch(_ state: inout SearchState) -> [SearchCommand] {
        guard var results = state.results else { return [] }
        results.startLoading()
        state.results = results
        state.requestID += 1
        return [.fetch(query: results.query, page: results.nextPage, requestID: state.requestID)]
    }

    // 취소가 응답보다 늦게 처리될 수 있어, 지금 기다리는 요청의 결과만 반영한다.
    private static func receive(
        _ requestID: Int,
        _ state: inout SearchState,
        update: (inout SearchResults) -> Void
    ) -> [SearchCommand] {
        guard requestID == state.requestID, var results = state.results, results.isLoading else { return [] }
        update(&results)
        state.results = results
        return []
    }
}
