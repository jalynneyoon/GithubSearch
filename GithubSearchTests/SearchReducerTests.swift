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
        #expect(commands.isEmpty)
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
        #expect(commands == [.saveRecents(expected), .fetch(query: "swift ui", page: 1, requestID: 1)])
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

        #expect(commands.isEmpty)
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
}
