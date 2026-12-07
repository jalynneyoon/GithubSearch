//
//  RecentSearchesTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct RecentSearchesTests {

    private func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }

    @Test func recordsNewestFirst() {
        var searches = RecentSearches()
        searches.record("swift", at: date(1))
        searches.record("kotlin", at: date(2))

        #expect(searches.items.map(\.query) == ["kotlin", "swift"])
    }

    @Test func reSearchUpdatesDateAndMovesToTop() {
        var searches = RecentSearches()
        searches.record("swift ui", at: date(1))
        searches.record("kotlin", at: date(2))
        searches.record("  Swift   UI ", at: date(3))

        #expect(searches.items == [
            RecentSearch(query: "Swift UI", searchedAt: date(3)),
            RecentSearch(query: "kotlin", searchedAt: date(2))
        ])
    }

    @Test func keepsAtMostTen() {
        var searches = RecentSearches()
        for index in 0..<12 {
            searches.record("query\(index)", at: date(TimeInterval(index)))
        }

        #expect(searches.items.count == RecentSearches.limit)
        #expect(searches.items.first?.query == "query11")
        #expect(searches.items.last?.query == "query2")
    }

    @Test(arguments: ["", "   ", "\n\t"])
    func ignoresBlankQuery(_ raw: String) {
        var searches = RecentSearches()
        searches.record(raw, at: date(1))

        #expect(searches.items.isEmpty)
    }

    @Test func removeMatchesSameQuery() {
        var searches = RecentSearches()
        searches.record("swift", at: date(1))
        searches.record("kotlin", at: date(2))
        searches.remove(" SWIFT ")

        #expect(searches.items.map(\.query) == ["kotlin"])
    }

    @Test func clearRemovesAll() {
        var searches = RecentSearches()
        searches.record("swift", at: date(1))
        searches.clear()

        #expect(searches.items.isEmpty)
    }

    @Test func rebuildsStoredItemsWithSameRules() {
        let stored = [
            RecentSearch(query: "swift", searchedAt: date(1)),
            RecentSearch(query: "  ", searchedAt: date(5)),
            RecentSearch(query: "kotlin", searchedAt: date(3)),
            RecentSearch(query: "Swift", searchedAt: date(2))
        ]

        let searches = RecentSearches(stored)

        #expect(searches.items == [
            RecentSearch(query: "kotlin", searchedAt: date(3)),
            RecentSearch(query: "Swift", searchedAt: date(2))
        ])
    }
}
