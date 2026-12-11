//
//  SearchResultsReducerTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct SearchResultsReducerTests {

    private let date = Date(timeIntervalSince1970: 0)

    private func searched(_ query: String = "swift") -> SearchState {
        var state = SearchState()
        _ = SearchReducer.reduce(&state, .submit(query, searchedAt: date))
        return state
    }

    private func loadedFirstPage(total: Int, ids: [Int] = Array(1...30)) -> SearchState {
        var state = searched()
        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, makePage(ids, total: total)))
        return state
    }

    @Test func submitStartsLoadingFirstPage() {
        var state = SearchState()

        let commands = SearchReducer.reduce(&state, .submit("swift", searchedAt: date))

        #expect(state.results?.query == "swift")
        #expect(state.results?.paging == .loading)
        #expect(commands.last == .fetch(query: "swift", page: 1, requestID: 1))
    }

    @Test func responseShowsItemsAndTotalCount() {
        let state = loadedFirstPage(total: 452_000, ids: [1, 2])

        #expect(state.visibleResults?.items.map(\.id) == [1, 2])
        #expect(state.results?.totalCountText == "452,000")
        #expect(state.results?.paging == .ready)
    }

    @Test func loadNextPageRequestsFollowingPageAndAppends() {
        var state = loadedFirstPage(total: 100)

        let commands = SearchReducer.reduce(&state, .loadNextPage)
        let secondPage = makePage(Array(31...60), total: 100)
        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, secondPage))

        #expect(commands == [.fetch(query: "swift", page: 2, requestID: 2)])
        #expect(state.results?.items.map(\.id) == Array(1...60))
    }

    @Test func doesNotRequestAgainWhileLoading() {
        var state = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&state, .loadNextPage)

        let commands = SearchReducer.reduce(&state, .loadNextPage)

        #expect(commands.isEmpty)
    }

    @Test func removesDuplicateReposAcrossPages() {
        var state = loadedFirstPage(total: 100, ids: [1, 2, 3])
        _ = SearchReducer.reduce(&state, .loadNextPage)

        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, makePage([3, 4], total: 100)))

        #expect(state.results?.items.map(\.id) == [1, 2, 3, 4])
        #expect(state.results?.receivedCount == 5)
    }

    @Test func pageWithoutNewItemsRequestsFollowingPage() {
        var state = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&state, .loadNextPage)

        let page = makePage(Array(1...30), total: 100)

        let commands = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, page))

        #expect(commands == [.fetch(query: "swift", page: 3, requestID: 3)])
    }

    @Test func pageOfOnlyDroppedItemsRequestsFollowingPage() {
        var state = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&state, .loadNextPage)

        let page = makePage([], total: 100, received: 30)

        let commands = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, page))

        #expect(commands == [.fetch(query: "swift", page: 3, requestID: 3)])
    }

    @Test func lastPageWithoutNewItemsStops() {
        var state = loadedFirstPage(total: 60)
        _ = SearchReducer.reduce(&state, .loadNextPage)

        let page = makePage(Array(1...30), total: 60)

        let commands = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, page))

        #expect(commands.isEmpty)
        #expect(state.results?.canLoadNextPage == false)
    }

    @Test(arguments: [
        (total: 30, received: 30, hasMore: false),
        (total: 31, received: 30, hasMore: true),
        (total: 452_000, received: 990, hasMore: true),
        (total: 452_000, received: 1_000, hasMore: false)
    ])
    func lastPageIsLimitedToThousand(total: Int, received: Int, hasMore: Bool) {
        var state = searched()
        let page = makePage([1], total: total, received: received)

        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, page))

        #expect(state.results?.canLoadNextPage == hasMore)
    }

    @Test func emptyPageStopsPaging() {
        var state = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&state, .loadNextPage)

        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, makePage([], total: 100)))

        #expect(state.results?.canLoadNextPage == false)
    }

    @Test func ignoresResponseOfPreviousSearch() {
        var state = searched("swift")
        let staleID = state.requestID
        _ = SearchReducer.reduce(&state, .submit("kotlin", searchedAt: date))

        _ = SearchReducer.reduce(&state, .searchResponse(requestID: staleID, makePage([1], total: 1)))
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: staleID, .other))

        #expect(state.results?.query == "kotlin")
        #expect(state.results?.items.isEmpty == true)
        #expect(state.results?.paging == .loading)
    }

    @Test func failureKeepsKindAndStopsPaging() {
        var state = searched()

        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .offline))

        #expect(state.results?.paging == .failed(.offline))
        #expect(SearchReducer.reduce(&state, .loadNextPage).isEmpty)
    }

    @Test func retryAfterFirstPageFailureRequestsFirstPage() {
        var state = searched()
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .other))

        let commands = SearchReducer.reduce(&state, .retry)

        #expect(commands == [.fetch(query: "swift", page: 1, requestID: 2)])
        #expect(state.results?.paging == .loading)
    }

    @Test func retryAfterNextPageFailureKeepsItemsAndRequestsThatPage() {
        var state = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&state, .loadNextPage)
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .rateLimited(resetAt: nil)))

        let commands = SearchReducer.reduce(&state, .retry)

        #expect(commands == [.fetch(query: "swift", page: 2, requestID: 3)])
        #expect(state.results?.items.map(\.id) == Array(1...30))
    }

    @Test func retryIgnoredForInvalidQuery() {
        var state = searched()
        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .invalidQuery))

        let commands = SearchReducer.reduce(&state, .retry)

        #expect(commands.isEmpty)
        #expect(state.results?.paging == .failed(.invalidQuery))
    }

    @Test func invalidQueryOnNextPageEndsListWithoutFailure() {
        var state = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&state, .loadNextPage)

        _ = SearchReducer.reduce(&state, .searchFailed(requestID: state.requestID, .invalidQuery))

        #expect(state.results?.paging == .finished)
        #expect(state.results?.items.map(\.id) == Array(1...30))
        #expect(SearchReducer.reduce(&state, .loadNextPage).isEmpty)
    }

    @Test func retryIgnoredWithoutFailure() {
        var state = loadedFirstPage(total: 100)

        #expect(SearchReducer.reduce(&state, .retry).isEmpty)
    }

    @Test func firstPageWithoutResultsHasNoResults() {
        var state = searched()

        _ = SearchReducer.reduce(&state, .searchResponse(requestID: state.requestID, makePage([], total: 0)))

        #expect(state.results?.hasNoResults == true)
    }

    @Test func incompleteFirstPageWithoutResultsAsksToRetry() {
        var state = searched()

        _ = SearchReducer.reduce(&state, .searchResponse(
            requestID: state.requestID,
            makePage([], total: 0, incomplete: true)
        ))

        #expect(state.results?.paging == .failed(.incompleteResults))
        #expect(state.results?.hasNoResults == false)
    }

    @Test func retryAfterIncompleteEmptyRequestsFirstPageAgain() {
        var state = searched()
        _ = SearchReducer.reduce(&state, .searchResponse(
            requestID: state.requestID,
            makePage([], total: 0, incomplete: true)
        ))

        let commands = SearchReducer.reduce(&state, .retry)

        #expect(commands == [.fetch(query: "swift", page: 1, requestID: 2)])
    }

    @Test func incompleteFirstPageWithResultsShowsList() {
        var state = searched()

        _ = SearchReducer.reduce(&state, .searchResponse(
            requestID: state.requestID,
            makePage([1, 2], total: 100, incomplete: true)
        ))

        #expect(state.results?.paging == .ready)
        #expect(state.results?.items.map(\.id) == [1, 2])
    }

    @Test func loadingLoadedOrFailedResultsAreNotNoResults() {
        var failed = searched()
        _ = SearchReducer.reduce(&failed, .searchFailed(requestID: failed.requestID, .other))

        #expect(loadedFirstPage(total: 100).results?.hasNoResults == false)
        #expect(searched().results?.hasNoResults == false)
        #expect(failed.results?.hasNoResults == false)
    }

    @Test func clearingQueryCancelsAndShowsRecents() {
        var state = searched()

        let commands = SearchReducer.reduce(&state, .queryChanged(""))

        #expect(commands == [.cancelAutoSearch, .cancelFetch])
        #expect(state.results == nil)
        #expect(state.isShowingRecentSearches)
    }

    @Test func typingKeepsPreviousResults() {
        var state = loadedFirstPage(total: 100, ids: [1])

        let commands = SearchReducer.reduce(&state, .queryChanged("kot"))

        #expect(commands == [.scheduleAutoSearch("kot")])
        #expect(state.visibleResults?.items.map(\.id) == [1])
    }

    @Test func prefetchStartsFifteenItemsBeforeEnd() throws {
        let results = try #require(loadedFirstPage(total: 100).results)

        #expect(results.shouldLoadNextPage(afterDisplaying: 14) == false)
        #expect(results.shouldLoadNextPage(afterDisplaying: 15))
        #expect(results.shouldLoadNextPage(afterDisplaying: 29))
    }

    @Test func prefetchIgnoredWhileLoadingFailedOrFinished() throws {
        var loading = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&loading, .loadNextPage)
        var failed = loading
        _ = SearchReducer.reduce(&failed, .searchFailed(requestID: failed.requestID, .rateLimited(resetAt: nil)))
        let finished = loadedFirstPage(total: 30)

        for state in [loading, failed, finished] {
            let results = try #require(state.results)
            #expect(results.shouldLoadNextPage(afterDisplaying: 29) == false)
        }
    }

    @Test func shortPageRequestsFromFirstItem() throws {
        let results = try #require(loadedFirstPage(total: 100, ids: Array(1...10)).results)

        #expect(results.shouldLoadNextPage(afterDisplaying: 0))
    }

    @Test func isLoadingNextPageOnlyForFollowingPages() {
        var nextPage = loadedFirstPage(total: 100)
        _ = SearchReducer.reduce(&nextPage, .loadNextPage)
        var failed = nextPage
        _ = SearchReducer.reduce(&failed, .searchFailed(requestID: failed.requestID, .other))
        var received = nextPage
        let secondPage = makePage(Array(31...60), total: 100)
        _ = SearchReducer.reduce(&received, .searchResponse(requestID: received.requestID, secondPage))

        #expect(searched().results?.isLoadingNextPage == false)
        #expect(nextPage.results?.isLoadingNextPage == true)
        #expect(failed.results?.isLoadingNextPage == false)
        #expect(received.results?.isLoadingNextPage == false)
    }
}
