//
//  SearchViewModelTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

private final class InMemoryRecentSearchStorage: RecentSearchStorage {
    var items: [RecentSearch]
    private(set) var saveCount = 0

    init(_ items: [RecentSearch] = []) {
        self.items = items
    }

    func load() -> [RecentSearch] {
        items
    }

    func save(_ items: [RecentSearch]) {
        self.items = items
        saveCount += 1
    }
}

@MainActor
struct SearchViewModelTests {

    private let fixedDate = Date(timeIntervalSince1970: 100)

    @Test func startsWithStoredRecentSearches() {
        let stored = [
            RecentSearch(query: "swift", searchedAt: Date(timeIntervalSince1970: 2)),
            RecentSearch(query: "kotlin", searchedAt: Date(timeIntervalSince1970: 1))
        ]

        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(stored))

        #expect(viewModel.state.recentSearches.items == stored)
        #expect(viewModel.state.isShowingRecentSearches)
    }

    @Test func submitPersistsAndEmitsSearch() {
        let storage = InMemoryRecentSearchStorage()
        let viewModel = SearchViewModel(storage: storage, now: { fixedDate })
        var searched: [String] = []
        viewModel.onSearch = { searched.append($0) }

        viewModel.submit(" swift ")

        #expect(storage.items == [RecentSearch(query: "swift", searchedAt: fixedDate)])
        #expect(searched == ["swift"])
    }

    @Test func deletingAllPersistsEmptyList() {
        let storage = InMemoryRecentSearchStorage([RecentSearch(query: "swift", searchedAt: fixedDate)])
        let viewModel = SearchViewModel(storage: storage)

        viewModel.clearRecents()

        #expect(storage.items.isEmpty)
        #expect(viewModel.state.recentSearches.items.isEmpty)
    }

    @Test func notifiesOnlyWhenStateChanges() {
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage())
        var notified = 0
        viewModel.onStateChange = { _ in notified += 1 }

        viewModel.queryChanged("sw")
        viewModel.queryChanged("sw")
        viewModel.submit("   ")

        #expect(notified == 1)
    }

    @Test func blankSubmitDoesNotSaveOrSearch() {
        let storage = InMemoryRecentSearchStorage()
        let viewModel = SearchViewModel(storage: storage)
        var searched = false
        viewModel.onSearch = { _ in searched = true }

        viewModel.submit("  ")

        #expect(storage.saveCount == 0)
        #expect(searched == false)
    }

    @Test func selectRecentPersistsAndEmitsSearch() {
        let storage = InMemoryRecentSearchStorage([
            RecentSearch(query: "swift", searchedAt: Date(timeIntervalSince1970: 2)),
            RecentSearch(query: "kotlin", searchedAt: Date(timeIntervalSince1970: 1))
        ])
        let viewModel = SearchViewModel(storage: storage, now: { fixedDate })
        var searched: [String] = []
        viewModel.onSearch = { searched.append($0) }

        viewModel.selectRecent("kotlin")

        #expect(storage.items.map(\.query) == ["kotlin", "swift"])
        #expect(storage.items.first?.searchedAt == fixedDate)
        #expect(viewModel.state.query == "kotlin")
        #expect(searched == ["kotlin"])
    }

    @Test func deleteRecentPersistsWithoutSearching() {
        let storage = InMemoryRecentSearchStorage([
            RecentSearch(query: "swift", searchedAt: Date(timeIntervalSince1970: 2)),
            RecentSearch(query: "kotlin", searchedAt: Date(timeIntervalSince1970: 1))
        ])
        let viewModel = SearchViewModel(storage: storage)
        var searched = false
        viewModel.onSearch = { _ in searched = true }

        viewModel.deleteRecent("swift")

        #expect(storage.items.map(\.query) == ["kotlin"])
        #expect(searched == false)
    }

    @Test func recentSearchesSurviveRelaunch() {
        let storage = InMemoryRecentSearchStorage()
        let first = SearchViewModel(storage: storage, now: { fixedDate })
        first.submit("swift")
        first.submit("kotlin")

        let relaunched = SearchViewModel(storage: storage)

        #expect(relaunched.state.recentSearches.items.map(\.query) == ["kotlin", "swift"])
    }
}
