//
//  SearchReducerTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct SearchReducerTests {

    private func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }

    private func state(recent queries: [String]) -> SearchState {
        var recent = RecentSearches()
        for (index, query) in queries.reversed().enumerated() {
            recent.record(query, at: date(TimeInterval(index)))
        }
        return SearchState(query: "", recentSearches: recent)
    }

    @Test(arguments: ["", "   "])
    func showsRecentSearchesOnlyWhenQueryIsBlank(_ query: String) {
        var state = state(recent: ["swift"])

        _ = SearchReducer.reduce(&state, .queryChanged(query))

        #expect(state.isShowingRecentSearches)
    }

    @Test func hidesRecentSearchesWhileTyping() {
        var state = state(recent: ["swift"])

        let commands = SearchReducer.reduce(&state, .queryChanged("sw"))

        #expect(state.isShowingRecentSearches == false)
        #expect(commands == [.scheduleAutoSearch("sw")])
    }

    @Test func submitRecordsSavesAndSearchesNormalizedQuery() {
        var state = state(recent: ["kotlin"])

        let commands = SearchReducer.reduce(&state, .submit("  swift   ui ", searchedAt: date(10)))

        let expected = [
            RecentSearch(query: "swift ui", searchedAt: date(10)),
            RecentSearch(query: "kotlin", searchedAt: date(0))
        ]
        #expect(state.query == "swift ui")
        #expect(state.recentSearches.items == expected)
        #expect(commands == [
            .cancelAutoSearch,
            .saveRecents(expected),
            .fetch(query: "swift ui", page: 1, requestID: 1)
        ])
    }

    @Test func submitWithBlankQueryDoesNothing() {
        var state = state(recent: ["kotlin"])
        let before = state

        let commands = SearchReducer.reduce(&state, .submit("   ", searchedAt: date(10)))

        #expect(state == before)
        #expect(commands.isEmpty)
    }

    @Test func selectingRecentMovesItToTopAndSearches() {
        var state = state(recent: ["rust", "kotlin", "swift"])

        let commands = SearchReducer.reduce(&state, .selectRecent("swift", searchedAt: date(10)))

        #expect(state.query == "swift")
        #expect(state.recentSearches.items.map(\.query) == ["swift", "rust", "kotlin"])
        #expect(state.recentSearches.items.first?.searchedAt == date(10))
        #expect(commands.last == .fetch(query: "swift", page: 1, requestID: 1))
    }

    @Test func deleteRecentRemovesAndSaves() {
        var state = state(recent: ["rust", "swift"])

        let commands = SearchReducer.reduce(&state, .deleteRecent("swift"))

        #expect(state.recentSearches.items.map(\.query) == ["rust"])
        #expect(commands == [.saveRecents(state.recentSearches.items)])
    }

    @Test func clearRecentsEmptiesAndSaves() {
        var state = state(recent: ["rust", "swift"])

        let commands = SearchReducer.reduce(&state, .clearRecents)

        #expect(state.recentSearches.items.isEmpty)
        #expect(commands == [.saveRecents([])])
    }

    @Test func showsEmptyMessageOnlyWhenBlankQueryAndNoRecents() {
        #expect(state(recent: []).isShowingEmptyRecents)
        #expect(state(recent: ["swift"]).isShowingEmptyRecents == false)

        var typing = state(recent: [])
        _ = SearchReducer.reduce(&typing, .queryChanged("sw"))
        #expect(typing.isShowingEmptyRecents == false)
    }

    @Test func visibleRecentsAreHiddenWhileTyping() {
        var state = state(recent: ["rust", "swift"])
        #expect(state.visibleRecents.map(\.query) == ["rust", "swift"])

        _ = SearchReducer.reduce(&state, .queryChanged("sw"))
        #expect(state.visibleRecents.isEmpty)
    }

    // MARK: - 자동완성

    private func searchedKotlin(recent queries: [String]) -> SearchState {
        var state = state(recent: queries)
        _ = SearchReducer.reduce(&state, .submit("kotlin", searchedAt: date(100)))
        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, makePage([1], total: 1)))
        return state
    }

    @Test func showsSuggestionsWhileTypingWithoutResults() {
        var state = state(recent: ["swift ui", "kotlin", "swiftlint"])

        _ = SearchReducer.reduce(&state, .queryChanged("SWI"))

        #expect(state.visibleSuggestions.map(\.query) == ["swift ui", "swiftlint"])
        #expect(state.visibleResults == nil)
    }

    @Test(arguments: ["kotlin", "  Kotlin ", "KOTLIN"])
    func hidesSuggestionsForSearchedQuery(_ query: String) {
        var state = searchedKotlin(recent: ["kotlin ui"])

        _ = SearchReducer.reduce(&state, .queryChanged(query))

        #expect(state.visibleSuggestions.isEmpty)
        #expect(state.visibleResults?.items.map(\.id) == [1])
    }

    @Test func showsSuggestionsOverPreviousResultsWhileEditing() {
        var state = searchedKotlin(recent: ["swift", "swiftlint"])

        let commands = SearchReducer.reduce(&state, .queryChanged("swi"))

        #expect(commands == [.scheduleAutoSearch("swi")])
        #expect(state.visibleSuggestions.map(\.query) == ["swift", "swiftlint"])
        #expect(state.visibleResults?.items.map(\.id) == [1])
    }

    @Test func showsPreviousResultsWhenNoSuggestionMatches() {
        var state = searchedKotlin(recent: ["swift"])

        _ = SearchReducer.reduce(&state, .queryChanged("rust"))

        #expect(state.visibleSuggestions.isEmpty)
        #expect(state.visibleResults?.items.map(\.id) == [1])
    }

    @Test(arguments: ["", "   "])
    func showsRecentsInsteadOfSuggestionsWhenQueryIsBlank(_ query: String) {
        var state = searchedKotlin(recent: ["swift"])

        _ = SearchReducer.reduce(&state, .queryChanged(query))

        #expect(state.visibleSuggestions.isEmpty)
        #expect(state.visibleRecents.map(\.query) == ["kotlin", "swift"])
    }

    // MARK: - 디바운스 자동 검색

    private func typed(_ query: String, recent queries: [String] = ["rust"]) -> SearchState {
        var state = state(recent: queries)
        _ = SearchReducer.reduce(&state, .queryChanged(query))
        return state
    }

    @Test func blankQueryCancelsPendingAutoSearch() {
        var state = typed("sw")

        let commands = SearchReducer.reduce(&state, .queryChanged(""))

        #expect(commands == [.cancelAutoSearch])
    }

    @Test func autoSearchForCurrentQuerySearchesWithoutRecording() {
        var state = typed(" swi ")

        let commands = SearchReducer.reduce(&state, .autoSearch(" swi ", requestedAt: date(10)))

        #expect(commands == [.fetch(query: "swi", page: 1, requestID: 1)])
        #expect(state.results?.query == "swi")
        #expect(state.recentSearches.items.map(\.query) == ["rust"])
        #expect(state.query == " swi ")
    }

    @Test func autoSearchIgnoredWhenQueryChangedSince() {
        var state = typed("swift")
        let before = state

        let commands = SearchReducer.reduce(&state, .autoSearch("swi", requestedAt: date(10)))

        #expect(commands.isEmpty)
        #expect(state == before)
    }

    @Test(arguments: ["kotlin", "  Kotlin ", "KOTLIN"])
    func autoSearchSkipsQueryAlreadyShown(_ query: String) {
        var state = searchedKotlin(recent: [])
        _ = SearchReducer.reduce(&state, .queryChanged(query))
        let before = state

        let commands = SearchReducer.reduce(&state, .autoSearch(query, requestedAt: date(200)))

        #expect(commands.isEmpty)
        #expect(state == before)
    }

    private func rateLimited(resetAt: Date?) -> SearchState {
        var state = state(recent: [])
        _ = SearchReducer.reduce(&state, .submit("kotlin", searchedAt: date(100)))
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .rateLimited(resetAt: resetAt)))
        _ = SearchReducer.reduce(&state, .queryChanged("swift"))
        return state
    }

    @Test func autoSearchWaitsUntilRateLimitResets() {
        var beforeReset = rateLimited(resetAt: date(300))
        var afterReset = beforeReset

        #expect(SearchReducer.reduce(&beforeReset, .autoSearch("swift", requestedAt: date(299))).isEmpty)
        #expect(SearchReducer.reduce(&afterReset, .autoSearch("swift", requestedAt: date(300))).last
            == .fetch(query: "swift", page: 1, requestID: afterReset.requestID))
        #expect(afterReset.results?.query == "swift")
    }

    @Test func autoSearchStopsWhenRateLimitHasNoResetTime() {
        var state = rateLimited(resetAt: nil)

        #expect(SearchReducer.reduce(&state, .autoSearch("swift", requestedAt: date(10_000))).isEmpty)
    }

    @Test func autoSearchStaysPausedAfterClearingQuery() {
        var state = rateLimited(resetAt: date(300))
        _ = SearchReducer.reduce(&state, .queryChanged(""))
        _ = SearchReducer.reduce(&state, .queryChanged("rust"))

        #expect(SearchReducer.reduce(&state, .autoSearch("rust", requestedAt: date(200))).isEmpty)
    }

    @Test func retryAfterEditingQuerySearchesCurrentQuery() {
        var state = rateLimited(resetAt: date(300))

        let commands = SearchReducer.reduce(&state, .retry)

        #expect(commands == [.fetch(query: "swift", page: 1, requestID: state.requestID)])
        #expect(state.results?.query == "swift")
        #expect(state.results?.paging == .loading)
    }

    @Test func successfulResponseResumesAutoSearch() {
        var state = rateLimited(resetAt: date(300))
        _ = SearchReducer.reduce(&state, .submit("swift", searchedAt: date(200)))
        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, makePage([1], total: 1)))
        _ = SearchReducer.reduce(&state, .queryChanged("rust"))

        let commands = SearchReducer.reduce(&state, .autoSearch("rust", requestedAt: date(210)))

        #expect(commands == [.fetch(query: "rust", page: 1, requestID: state.requestID)])
    }

    @Test func submitStillSearchesWhileRateLimited() {
        var state = rateLimited(resetAt: date(300))

        let commands = SearchReducer.reduce(&state, .submit("swift", searchedAt: date(200)))

        #expect(commands.last == .fetch(query: "swift", page: 1, requestID: state.requestID))
    }

    @Test func submitCancelsPendingAutoSearch() {
        var state = typed("swift")

        let commands = SearchReducer.reduce(&state, .submit("swift", searchedAt: date(10)))

        #expect(commands.first == .cancelAutoSearch)
        #expect(commands.last == .fetch(query: "swift", page: 1, requestID: 1))
    }

    @Test func submitForShownQueryOnlyRecords() {
        var state = typed("swift")
        _ = SearchReducer.reduce(&state, .autoSearch("swift", requestedAt: date(10)))
        let resultsBefore = state.results

        let commands = SearchReducer.reduce(&state, .submit(" Swift ", searchedAt: date(20)))

        let recents = state.recentSearches.items
        #expect(commands == [.cancelAutoSearch, .saveRecents(recents)])
        #expect(recents.map(\.query) == ["Swift", "rust"])
        #expect(state.results == resultsBefore)
    }

    @Test func selectRecentForShownQueryOnlyRecords() {
        var state = searchedKotlin(recent: ["swift"])
        let requestID = state.requestID

        let commands = SearchReducer.reduce(&state, .selectRecent("kotlin", searchedAt: date(200)))

        #expect(commands.contains { if case .fetch = $0 { true } else { false } } == false)
        #expect(state.requestID == requestID)
        #expect(state.recentSearches.items.first?.searchedAt == date(200))
    }

    @Test func submitForFailedShownQuerySearchesAgain() {
        var state = typed("swift")
        _ = SearchReducer.reduce(&state, .autoSearch("swift", requestedAt: date(10)))
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .offline))

        let commands = SearchReducer.reduce(&state, .submit("swift", searchedAt: date(20)))

        #expect(commands.last == .fetch(query: "swift", page: 1, requestID: state.requestID))
    }
}
