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

private actor FakeSearchClient: SearchRepositoriesClient {
    private(set) var requests: [String] = []
    private(set) var cancelled: [String] = []
    private let slowQuery: String?

    init(slowQuery: String? = nil) {
        self.slowQuery = slowQuery
    }

    func search(query: String, page: Int) async throws -> SearchPage {
        requests.append("\(query)#\(page)")
        if query == slowQuery {
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                cancelled.append(query)
                throw error
            }
        }
        if query == "fail" {
            throw URLError(.notConnectedToInternet)
        }
        return makePage([page], total: 100)
    }
}

@MainActor
struct SearchViewModelTests {

    private let fixedDate = Date(timeIntervalSince1970: 100)
    private let twoRecents = [
        RecentSearch(query: "swift", searchedAt: Date(timeIntervalSince1970: 2)),
        RecentSearch(query: "kotlin", searchedAt: Date(timeIntervalSince1970: 1))
    ]

    @Test func startsWithStoredRecentSearches() {
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(twoRecents), client: FakeSearchClient())

        #expect(viewModel.state.recentSearches.items == twoRecents)
        #expect(viewModel.state.isShowingRecentSearches)
    }

    @Test func submitPersistsAndShowsFirstPage() async {
        let storage = InMemoryRecentSearchStorage()
        let client = FakeSearchClient()
        let viewModel = SearchViewModel(storage: storage, client: client, now: { fixedDate })

        viewModel.submit(" swift ")
        await viewModel.fetchTask?.value

        #expect(storage.items == [RecentSearch(query: "swift", searchedAt: fixedDate)])
        #expect(await client.requests == ["swift#1"])
        #expect(viewModel.state.visibleResults?.items.map(\.id) == [1])
    }

    @Test func loadNextPageAppendsFollowingPage() async {
        let client = FakeSearchClient()
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(), client: client)
        viewModel.submit("swift")
        await viewModel.fetchTask?.value

        viewModel.loadNextPage()
        await viewModel.fetchTask?.value

        #expect(await client.requests == ["swift#1", "swift#2"])
        #expect(viewModel.state.results?.items.map(\.id) == [1, 2])
    }

    @Test func newSearchCancelsPreviousRequest() async {
        let client = FakeSearchClient(slowQuery: "slow")
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(), client: client)
        viewModel.submit("slow")
        let slowTask = viewModel.fetchTask

        viewModel.submit("fast")
        await slowTask?.value
        await viewModel.fetchTask?.value

        #expect(await client.cancelled == ["slow"])
        #expect(viewModel.state.results?.query == "fast")
        #expect(viewModel.state.results?.failure == nil)
    }

    @Test func clearingQueryCancelsRequestWithoutFailure() async {
        let client = FakeSearchClient(slowQuery: "slow")
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(), client: client)
        viewModel.submit("slow")
        let slowTask = viewModel.fetchTask

        viewModel.queryChanged("")
        await slowTask?.value

        #expect(await client.cancelled == ["slow"])
        #expect(viewModel.state.results == nil)
    }

    @Test func failureMarksResultsFailedWithKind() async {
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(), client: FakeSearchClient())

        viewModel.submit("fail")
        await viewModel.fetchTask?.value

        #expect(viewModel.state.results?.paging == .failed(.offline))
    }

    @Test func retryRequestsFailedPageAgain() async {
        let client = FakeSearchClient()
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(), client: client)
        viewModel.submit("fail")
        await viewModel.fetchTask?.value

        viewModel.retry()
        await viewModel.fetchTask?.value

        #expect(await client.requests == ["fail#1", "fail#1"])
    }

    @Test func deletingAllPersistsEmptyList() {
        let storage = InMemoryRecentSearchStorage([RecentSearch(query: "swift", searchedAt: fixedDate)])
        let viewModel = SearchViewModel(storage: storage, client: FakeSearchClient())

        viewModel.clearRecents()

        #expect(storage.items.isEmpty)
        #expect(viewModel.state.recentSearches.items.isEmpty)
    }

    @Test func notifiesOnlyWhenStateChanges() {
        let viewModel = SearchViewModel(storage: InMemoryRecentSearchStorage(), client: FakeSearchClient())
        var notified = 0
        viewModel.onStateChange = { _ in notified += 1 }

        viewModel.queryChanged("sw")
        viewModel.queryChanged("sw")
        viewModel.submit("   ")

        #expect(notified == 1)
    }

    @Test func blankSubmitDoesNotSaveOrSearch() async {
        let storage = InMemoryRecentSearchStorage()
        let client = FakeSearchClient()
        let viewModel = SearchViewModel(storage: storage, client: client)

        viewModel.submit("  ")

        #expect(storage.saveCount == 0)
        #expect(viewModel.fetchTask == nil)
        #expect(await client.requests.isEmpty)
    }

    @Test func selectRecentPersistsAndSearches() async {
        let storage = InMemoryRecentSearchStorage(twoRecents)
        let client = FakeSearchClient()
        let viewModel = SearchViewModel(storage: storage, client: client, now: { fixedDate })

        viewModel.selectRecent("kotlin")
        await viewModel.fetchTask?.value

        #expect(storage.items.map(\.query) == ["kotlin", "swift"])
        #expect(storage.items.first?.searchedAt == fixedDate)
        #expect(viewModel.state.query == "kotlin")
        #expect(await client.requests == ["kotlin#1"])
    }

    @Test func deleteRecentPersistsWithoutSearching() async {
        let storage = InMemoryRecentSearchStorage(twoRecents)
        let client = FakeSearchClient()
        let viewModel = SearchViewModel(storage: storage, client: client)

        viewModel.deleteRecent("swift")

        #expect(storage.items.map(\.query) == ["kotlin"])
        #expect(viewModel.fetchTask == nil)
    }

    @Test func recentSearchesSurviveRelaunch() async {
        let storage = InMemoryRecentSearchStorage()
        let first = SearchViewModel(storage: storage, client: FakeSearchClient(), now: { fixedDate })
        first.submit("swift")
        first.submit("kotlin")
        await first.fetchTask?.value

        let relaunched = SearchViewModel(storage: storage, client: FakeSearchClient())

        #expect(relaunched.state.recentSearches.items.map(\.query) == ["kotlin", "swift"])
    }

    // MARK: - 디바운스 자동 검색

    private func debouncing(_ storage: InMemoryRecentSearchStorage, _ client: FakeSearchClient) -> SearchViewModel {
        SearchViewModel(storage: storage, client: client, now: { fixedDate }, debounce: .milliseconds(30))
    }

    @Test func typingQuicklySearchesOnlyLastQuery() async {
        let storage = InMemoryRecentSearchStorage()
        let client = FakeSearchClient()
        let viewModel = debouncing(storage, client)

        viewModel.queryChanged("s")
        viewModel.queryChanged("sw")
        viewModel.queryChanged("swi")
        await viewModel.autoSearchTask?.value
        await viewModel.fetchTask?.value

        #expect(await client.requests == ["swi#1"])
        #expect(viewModel.state.results?.query == "swi")
        #expect(storage.items.isEmpty)
    }

    @Test func clearingWhileWaitingSendsNothing() async {
        let client = FakeSearchClient()
        let viewModel = debouncing(InMemoryRecentSearchStorage(), client)
        viewModel.queryChanged("swi")
        let waiting = viewModel.autoSearchTask

        viewModel.queryChanged("")
        await waiting?.value

        #expect(await client.requests.isEmpty)
        #expect(viewModel.state.isShowingRecentSearches)
    }

    @Test func submitWhileWaitingSearchesOnce() async {
        let storage = InMemoryRecentSearchStorage()
        let client = FakeSearchClient()
        let viewModel = debouncing(storage, client)
        viewModel.queryChanged("swift")
        let waiting = viewModel.autoSearchTask

        viewModel.submit("swift")
        await waiting?.value
        await viewModel.fetchTask?.value

        #expect(await client.requests == ["swift#1"])
        #expect(storage.items == [RecentSearch(query: "swift", searchedAt: fixedDate)])
    }
}
