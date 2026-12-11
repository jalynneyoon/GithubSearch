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

        case .autoSearch(let raw, let now):
            return autoSearch(raw, at: now, &state)

        case .submit(let raw, let date), .selectRecent(let raw, let date):
            return search(raw, at: date, &state)

        case .deleteRecent, .clearRecents:
            return editRecents(action, &state)

        case .loadNextPage:
            guard state.results?.canLoadNextPage == true else { return [] }
            return fetch(&state)

        case .retry:
            return retry(&state)

        case .searchResponse(let requestID, let page):
            return receivePage(page, for: requestID, &state)

        case .searchFailed(let requestID, let failure):
            receiveFailure(failure, for: requestID, &state)
            return []
        }
    }

    // nextPage는 응답을 받아야 늘어나므로, 실패한 페이지가 그대로 다시 요청된다.
    private static func retry(_ state: inout SearchState) -> [SearchCommand] {
        guard let results = state.results, results.failure?.isRetryable == true else { return [] }
        // 첫 페이지 실패 화면에는 지킬 목록이 없다. 레이트 리밋 멈춤이나 디바운스 대기 중에 검색어를 고쳤다면 고친 검색어로 받는다.
        if results.nextPage == 1, let query = SearchQuery(state.query), !query.isSame(as: results.query) {
            state.results = SearchResults(query: query.text)
            state.stashedResults = nil
        }
        return fetch(&state)
    }

    private static func editRecents(_ action: SearchAction, _ state: inout SearchState) -> [SearchCommand] {
        if case .deleteRecent(let query) = action {
            state.recentSearches.remove(query)
        } else {
            state.recentSearches.clear()
        }
        return [.saveRecents(state.recentSearches.items)]
    }

    private static func changeQuery(to query: String, _ state: inout SearchState) -> [SearchCommand] {
        state.query = query
        guard SearchQuery(query) == nil else { return [.scheduleAutoSearch(query)] }
        guard var results = state.results else { return [.cancelAutoSearch] }
        // 첫 페이지도 받지 못한 결과는 보여 준 적이 없어 되살릴 것이 없다.
        if results.nextPage > 1 {
            results.cancelLoading()
            state.stashedResults = results
        } else {
            state.stashedResults = nil
        }
        state.results = nil
        return [.cancelAutoSearch, .cancelFetch]
    }

    private static func restoreStash(for query: SearchQuery, _ state: inout SearchState) -> Bool {
        guard let stashed = state.stashedResults, query.isSame(as: stashed.query) else { return false }
        state.results = stashed
        state.stashedResults = nil
        return true
    }

    private static func search(_ raw: String, at date: Date, _ state: inout SearchState) -> [SearchCommand] {
        guard let query = SearchQuery(raw) else { return [] }
        state.query = query.text
        state.recentSearches.record(query.text, at: date)
        let recorded: [SearchCommand] = [.cancelAutoSearch, .saveRecents(state.recentSearches.items)]
        if restoreStash(for: query, &state) { return recorded }
        // 자동 검색으로 이미 받았거나 받는 중인 검색어면 다시 받지 않는다. 같은 결과를 두 번 받고 목록이 처음으로 돌아가기 때문이다.
        if let results = state.results, query.isSame(as: results.query), results.failure == nil {
            return recorded
        }
        state.results = SearchResults(query: query.text)
        state.stashedResults = nil
        return recorded + fetch(&state)
    }

    // 사용자가 고른 검색이 아니므로 최근 검색어에 남기지 않는다. 치다 멈춘 중간 검색어가 목록을 채우지 않게 한다.
    private static func autoSearch(_ raw: String, at now: Date, _ state: inout SearchState) -> [SearchCommand] {
        guard raw == state.query, let query = SearchQuery(raw) else { return [] }
        if restoreStash(for: query, &state) { return [] }
        // 한도를 넘긴 동안 입력을 멈출 때마다 요청하면 403만 되풀이해 받는다.
        if let pausedUntil = state.autoSearchPausedUntil, now < pausedUntil { return [] }
        if let results = state.results, query.isSame(as: results.query) { return [] }
        state.results = SearchResults(query: query.text)
        state.stashedResults = nil
        return fetch(&state)
    }

    private static func receivePage(
        _ page: SearchPage,
        for requestID: Int,
        _ state: inout SearchState
    ) -> [SearchCommand] {
        let countBefore = state.results?.items.count
        guard receive(requestID, &state, update: { $0.append(page) }) else { return [] }
        state.autoSearchPausedUntil = nil
        // 새로 보일 항목이 없으면 마지막 셀이 다시 나타나지 않아 화면이 다음 페이지를 요청하지 못한다.
        let addedNothing = state.results?.items.count == countBefore
        return addedNothing && state.results?.canLoadNextPage == true ? fetch(&state) : []
    }

    private static func receiveFailure(_ failure: SearchFailure, for requestID: Int, _ state: inout SearchState) {
        guard receive(requestID, &state, update: { $0.fail(failure) }) else { return }
        if case .rateLimited(let resetAt) = failure {
            state.autoSearchPausedUntil = resetAt ?? .distantFuture
        }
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
