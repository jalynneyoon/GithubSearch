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

    @Test func keepsStoredOrderEvenWithSameDate() {
        var original = RecentSearches()
        original.record("a", at: date(1))
        original.record("b", at: date(1))

        let restored = RecentSearches(original.items)

        #expect(restored.items.map(\.query) == ["b", "a"])
    }

    @Test func trimsStoredItemsToLimit() {
        let stored = (0..<15).map { RecentSearch(query: "query\($0)", searchedAt: date(TimeInterval(15 - $0))) }

        let searches = RecentSearches(stored)

        #expect(searches.items == Array(stored.prefix(RecentSearches.limit)))
    }

    @Test func dropsDuplicateAndBlankStoredItemsKeepingFirst() {
        let stored = [
            RecentSearch(query: "swift", searchedAt: date(3)),
            RecentSearch(query: "  ", searchedAt: date(2)),
            RecentSearch(query: "Swift", searchedAt: date(2)),
            RecentSearch(query: "swift", searchedAt: date(1)),
            RecentSearch(query: " kotlin  ui ", searchedAt: date(0))
        ]

        let searches = RecentSearches(stored)

        #expect(searches.items == [
            RecentSearch(query: "swift", searchedAt: date(3)),
            RecentSearch(query: "kotlin ui", searchedAt: date(0))
        ])
    }

    // MARK: - 자동완성

    private func searches(_ queries: [String]) -> RecentSearches {
        var searches = RecentSearches()
        for (index, query) in queries.reversed().enumerated() {
            searches.record(query, at: date(TimeInterval(index)))
        }
        return searches
    }

    private func suggestionQueries(_ searches: RecentSearches, for raw: String) throws -> [String] {
        searches.suggestions(for: try #require(SearchQuery(raw))).map(\.query)
    }

    @Test func suggestionsIgnoreCase() throws {
        let searches = searches(["SwiftLint", "kotlin", "swiftui"])

        #expect(try suggestionQueries(searches, for: "Swift") == ["SwiftLint", "swiftui"])
    }

    @Test func suggestionsMatchSubstring() throws {
        let searches = searches(["swiftui", "uikit", "kotlin"])

        #expect(try suggestionQueries(searches, for: "ui") == ["swiftui", "uikit"])
    }

    @Test func suggestionsKeepNewestFirst() throws {
        var searches = RecentSearches()
        searches.record("swift a", at: date(1))
        searches.record("kotlin", at: date(2))
        searches.record("swift b", at: date(3))
        searches.record("swift a", at: date(4))

        #expect(try suggestionQueries(searches, for: "swift") == ["swift a", "swift b"])
    }

    @Test func suggestionsNormalizeWhitespace() throws {
        let searches = searches(["swift ui", "swiftui"])

        #expect(try suggestionQueries(searches, for: "  swift   ui ") == ["swift ui"])
    }

    @Test func suggestionsAreEmptyWithoutMatch() throws {
        let searches = searches(["swift", "kotlin"])

        #expect(try suggestionQueries(searches, for: "rust").isEmpty)
    }

    @Test func matchRangePointsToOriginalText() throws {
        let search = RecentSearch(query: "AwesomeSwiftUI", searchedAt: date(0))

        let query = try #require(SearchQuery("swift"))
        let range = try #require(search.matchRange(of: query))

        #expect(search.query[range] == "Swift")
    }

    @Test(arguments: [
        // 2026-12-09 14:59:59 UTC = 서울 23:59:59
        (1_796_828_399.0, "26. 12. 9."),
        // 2026-12-09 15:00:00 UTC = 서울 다음 날 00:00
        (1_796_828_400.0, "26. 12. 10.")
    ])
    func searchedAtTextUsesShortDate(seconds: TimeInterval, expected: String) throws {
        let search = RecentSearch(query: "swift", searchedAt: date(seconds))
        let seoul = try #require(TimeZone(identifier: "Asia/Seoul"))

        #expect(search.searchedAtText(timeZone: seoul) == expected)
    }
}
