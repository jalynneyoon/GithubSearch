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

        case .retry:
            // nextPage는 응답을 받아야 늘어나므로, 실패한 페이지가 그대로 다시 요청된다.
            guard state.results?.failure?.isRetryable == true else { return [] }
            return fetch(&state)

        case .searchResponse(let requestID, let page):
            return receivePage(page, for: requestID, &state)

        case .searchFailed(let requestID, let failure):
            receive(requestID, &state) { $0.fail(failure) }
            return []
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

    private static func receivePage(
        _ page: SearchPage,
        for requestID: Int,
        _ state: inout SearchState
    ) -> [SearchCommand] {
        let countBefore = state.results?.items.count
        guard receive(requestID, &state, update: { $0.append(page) }) else { return [] }
        // 새로 보일 항목이 없으면 마지막 셀이 다시 나타나지 않아 화면이 다음 페이지를 요청하지 못한다.
        let addedNothing = state.results?.items.count == countBefore
        return addedNothing && state.results?.canLoadNextPage == true ? fetch(&state) : []
    }

    private static func fetch(_ state: inout SearchState) -> [SearchCommand] {
        guard var results = state.results else { return [] }
        results.startLoading()
        state.results = results
        state.requestID += 1
        return [.fetch(query: results.query, page: results.nextPage, requestID: state.requestID)]
    }

    // 취소한 요청도 응답이나 CancellationError로 돌아온다. 지금 기다리는 요청의 결과만 반영해 걸러낸다.
    @discardableResult
    private static func receive(
        _ requestID: Int,
        _ state: inout SearchState,
        update: (inout SearchResults) -> Void
    ) -> Bool {
        guard requestID == state.requestID, var results = state.results, results.paging == .loading else {
            return false
        }
        update(&results)
        state.results = results
        return true
    }
}
