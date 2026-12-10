//
//  PagingViewTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/10/26.
//

import Foundation
import Testing
import UIKit
@testable import GithubSearch

private final class EmptyRecentSearchStorage: RecentSearchStorage {
    func load() -> [RecentSearch] { [] }
    func save(_ items: [RecentSearch]) {}
}

/// 첫 페이지는 바로 돌려주고, 다음 페이지는 테스트가 응답하거나 실패시킬 때까지 붙잡아 둔다.
private actor ControlledClient: SearchRepositoriesClient {
    private(set) var requestedPages: [Int] = []
    private var pending: [CheckedContinuation<SearchPage, Error>] = []

    func search(query: String, page: Int) async throws -> SearchPage {
        requestedPages.append(page)
        if page == 1 {
            return makePage(Array(1...30), total: 60)
        }
        return try await withCheckedThrowingContinuation { pending.append($0) }
    }

    func respond(_ page: SearchPage) {
        guard !pending.isEmpty else { return }
        pending.removeFirst().resume(returning: page)
    }

    func fail(_ error: Error) {
        pending.removeFirst().resume(throwing: error)
    }
}

@MainActor
struct PagingViewTests {

    private let client = ControlledClient()
    private let viewModel: SearchViewModel
    private let viewController: SearchViewController
    private let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))

    init() {
        viewModel = SearchViewModel(storage: EmptyRecentSearchStorage(), client: client)
        viewController = SearchViewController(
            viewModel: viewModel,
            imageLoader: ImageLoader(http: URLSessionHTTPClient())
        )
        window.rootViewController = UINavigationController(rootViewController: viewController)
        window.makeKeyAndVisible()
        viewController.view.layoutIfNeeded()
    }

    private var results: UICollectionView {
        get throws {
            try #require(viewController.view.subviews.first { $0 is UICollectionView } as? UICollectionView)
        }
    }

    private func waitUntil(_ condition: () async -> Bool) async throws {
        for _ in 0..<100 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("조건을 기다리다 시간이 지났습니다")
    }

    private func searchFirstPage() async throws {
        viewModel.submit("swift")
        try await waitUntil { viewModel.state.results?.items.count == 30 }
        try results.layoutIfNeeded()
    }

    private func lastCell() throws -> UICollectionViewCell? {
        let results = try results
        let last = IndexPath(item: results.numberOfItems(inSection: 0) - 1, section: 0)
        results.scrollToItem(at: last, at: .bottom, animated: false)
        results.layoutIfNeeded()
        return results.cellForItem(at: last)
    }

    private func text(of cell: UICollectionViewCell?) -> String? {
        ((cell as? UICollectionViewListCell)?.contentConfiguration as? UIListContentConfiguration)?.text
    }

    @Test func loadingRowShowsWhileNextPageLoadsAndLeavesWithResponse() async throws {
        try await searchFirstPage()

        viewModel.loadNextPage()
        try await waitUntil { await client.requestedPages == [1, 2] }

        #expect(try results.numberOfItems(inSection: 0) == 31)
        #expect(try lastCell() is PageLoadingCell)

        await client.respond(makePage(Array(31...60), total: 60))
        try await waitUntil { viewModel.state.results?.items.count == 60 }

        #expect(try results.numberOfItems(inSection: 0) == 60)
        #expect(try lastCell() is RepoCell)
    }

    @Test func retryTurnsFailureRowIntoLoadingRow() async throws {
        try await searchFirstPage()
        viewModel.loadNextPage()
        try await waitUntil { await client.requestedPages == [1, 2] }

        await client.fail(URLError(.notConnectedToInternet))
        try await waitUntil { viewModel.state.results?.failure != nil }

        let failureCell = try lastCell()
        #expect(text(of: failureCell) == SearchFailure.offline.message())

        let results = try results
        let last = IndexPath(item: results.numberOfItems(inSection: 0) - 1, section: 0)
        results.delegate?.collectionView?(results, didSelectItemAt: last)
        try await waitUntil { await client.requestedPages == [1, 2, 2] }

        #expect(results.numberOfItems(inSection: 0) == 31)
        #expect(try lastCell() is PageLoadingCell)
        await client.respond(makePage(Array(31...60), total: 60))
    }

    // 셀 높이는 그려 본 뒤에야 정해져, 한 번 계산한 위치는 추정값이다. 몇 번 다시 맞춰 실제 위치에 놓는다.
    private func scroll(_ results: UICollectionView, untilBottomEdgeOf item: Int, offset: CGFloat) throws {
        for _ in 0..<5 {
            let frame = try #require(results.layoutAttributesForItem(at: IndexPath(item: item, section: 0))).frame
            results.contentOffset.y = frame.maxY - results.bounds.height + offset
            results.layoutIfNeeded()
        }
    }

    @Test func scrollingFifteenItemsBeforeEndRequestsNextPage() async throws {
        try await searchFirstPage()
        let results = try results

        try scroll(results, untilBottomEdgeOf: 14, offset: 0)
        try await Task.sleep(for: .milliseconds(100))
        #expect(results.indexPathsForVisibleItems.map(\.item).max() == 14)
        #expect(await client.requestedPages == [1])

        try scroll(results, untilBottomEdgeOf: 15, offset: 0)
        try await waitUntil { await client.requestedPages == [1, 2] }
        #expect(await client.requestedPages == [1, 2])
        await client.respond(makePage(Array(31...60), total: 60))
    }
}
