//
//  RestoreResultsReducerTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/11/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct RestoreResultsReducerTests {

    private let date = Date(timeIntervalSince1970: 0)

    private func searched(_ query: String = "swift") -> SearchState {
        var state = SearchState()
        _ = SearchReducer.reduce(&state, .submit(query, searchedAt: date))
        return state
    }

    private func loaded(_ query: String = "swift", total: Int = 100) -> SearchState {
        var state = searched(query)
        let page = makePage(Array(1...30), total: total)
        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, page))
        return state
    }

    private func cleared(_ state: SearchState) -> SearchState {
        var state = state
        _ = SearchReducer.reduce(&state, .queryChanged(""))
        return state
    }

    private func retyped(_ query: String, _ state: inout SearchState) -> [SearchCommand] {
        _ = SearchReducer.reduce(&state, .queryChanged(query))
        return SearchReducer.reduce(&state, .autoSearch(query, requestedAt: date))
    }

    @Test func clearingKeepsLoadedResultsAside() {
        let state = cleared(loaded())

        #expect(state.results == nil)
        #expect(state.stashedResults?.items.map(\.id) == Array(1...30))
        #expect(state.isShowingRecentSearches)
    }

    @Test func clearingDropsResultsWithoutFirstPage() {
        var failed = searched()
        _ = SearchReducer.reduce(&failed, .searchFailed(requestID: failed.requestID, .offline))

        #expect(cleared(searched()).stashedResults == nil)
        #expect(cleared(failed).stashedResults == nil)
    }

    @Test func retypingSameQueryRestoresWithoutRequest() {
        var state = cleared(loaded())

        let commands = retyped("Swift", &state)

        #expect(commands.isEmpty)
        #expect(state.visibleResults?.items.map(\.id) == Array(1...30))
        #expect(state.stashedResults == nil)
    }

    @Test func submittingOrSelectingSameQueryRestoresWithoutRequest() {
        for action in [SearchAction.submit("swift", searchedAt: date), .selectRecent("swift", searchedAt: date)] {
            var state = cleared(loaded())

            let commands = SearchReducer.reduce(&state, action)

            #expect(!commands.contains { if case .fetch = $0 { true } else { false } })
            #expect(state.visibleResults?.items.map(\.id) == Array(1...30))
        }
    }

    @Test func otherQueryShowsNothingWhileTypingThenSearchesAndDropsStash() {
        var state = cleared(loaded())

        _ = SearchReducer.reduce(&state, .queryChanged("r"))
        #expect(state.visibleResults == nil)

        let commands = SearchReducer.reduce(&state, .autoSearch("r", requestedAt: date))

        #expect(commands == [.fetch(query: "r", page: 1, requestID: state.requestID)])
        #expect(state.stashedResults == nil)
    }

    @Test func clearingWhileLoadingNextPageIgnoresLateFailureAndCanLoadAgain() {
        var state = loaded()
        _ = SearchReducer.reduce(&state, .loadNextPage)
        let cancelledID = state.requestID
        state = cleared(state)

        _ = SearchReducer.reduce(&state, .searchFailed(requestID: cancelledID, .other))
        _ = retyped("swift", &state)

        #expect(state.results?.failure == nil)
        #expect(state.results?.isLoadingNextPage == false)
        let commands = SearchReducer.reduce(&state, .loadNextPage)
        #expect(commands == [.fetch(query: "swift", page: 2, requestID: state.requestID)])
    }

    @Test func clearingWhileLoadingNextPageIgnoresLateResponse() {
        var state = loaded()
        _ = SearchReducer.reduce(&state, .loadNextPage)
        let cancelledID = state.requestID
        state = cleared(state)
        _ = retyped("swift", &state)

        _ = SearchReducer.reduce(&state, .searchResponse(requestID: cancelledID, makePage([31], total: 100)))

        #expect(state.results?.items.count == 30)
    }

    @Test func firstPageFailureIsSearchedAgainAfterRetyping() {
        var state = searched()
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .offline))
        state = cleared(state)

        let commands = retyped("swift", &state)

        #expect(commands == [.fetch(query: "swift", page: 1, requestID: state.requestID)])
    }

    @Test func submittingSameQueryRestoresNextPageFailureWithRetry() {
        var state = loaded()
        _ = SearchReducer.reduce(&state, .loadNextPage)
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .offline))
        state = cleared(state)

        let commands = SearchReducer.reduce(&state, .submit("swift", searchedAt: date))

        #expect(!commands.contains { if case .fetch = $0 { true } else { false } })
        #expect(state.results?.failure == .offline)
        #expect(SearchReducer.reduce(&state, .retry) == [.fetch(query: "swift", page: 2, requestID: state.requestID)])
    }

    @Test func restoresWhileAutoSearchIsPaused() {
        var state = cleared(loaded())
        state.autoSearchPausedUntil = date.addingTimeInterval(60)

        let commands = retyped("swift", &state)

        #expect(commands.isEmpty)
        #expect(state.visibleResults?.items.count == 30)
    }
}
