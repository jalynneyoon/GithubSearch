//
//  AutocompleteViewTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/9/26.
//

import Foundation
import Testing
import UIKit
@testable import GithubSearch

private final class InMemoryRecentSearchStorage: RecentSearchStorage {
    var items: [RecentSearch]

    init(_ items: [RecentSearch]) {
        self.items = items
    }

    func load() -> [RecentSearch] {
        items
    }

    func save(_ items: [RecentSearch]) {
        self.items = items
    }
}

private struct PagedClient: SearchRepositoriesClient {
    func search(query: String, page: Int) async throws -> SearchPage {
        makePage(Array((page - 1) * 30 + 1 ... page * 30), total: 300)
    }
}

@MainActor
struct AutocompleteViewTests {

    private func makeWindow() -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.makeKeyAndVisible()
        return window
    }

    private func collectionView(in view: UIView) -> UICollectionView? {
        view.subviews.lazy.compactMap { $0 as? UICollectionView ?? self.collectionView(in: $0) }.first
    }

    private func boldLength(of cell: UICollectionViewCell?) -> Int? {
        guard let content = (cell as? UICollectionViewListCell)?.contentConfiguration as? UIListContentConfiguration,
              let text = content.attributedText else { return nil }
        var length = 0
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            if let font = value as? UIFont, font.fontDescriptor.symbolicTraits.contains(.traitBold) {
                length += range.length
            }
        }
        return length
    }

    @Test func highlightFollowsInputForSameSuggestion() throws {
        let window = makeWindow()
        let suggestionView = SuggestionListView(frame: window.bounds)
        window.addSubview(suggestionView)
        let search = RecentSearch(query: "swiftlint", searchedAt: Date(timeIntervalSince1970: 0))
        let list = try #require(collectionView(in: suggestionView))

        suggestionView.apply([search], query: SearchQuery("sw"))
        list.layoutIfNeeded()
        #expect(boldLength(of: list.cellForItem(at: IndexPath(item: 0, section: 0))) == 2)

        suggestionView.apply([search], query: SearchQuery("swi"))
        list.layoutIfNeeded()
        #expect(boldLength(of: list.cellForItem(at: IndexPath(item: 0, section: 0))) == 3)
        #expect(suggestionView.isHidden == false)

        suggestionView.apply([], query: SearchQuery("rust"))
        #expect(suggestionView.isHidden)
    }

    @Test func resultsKeepScrollPositionWhileSuggestionsComeAndGo() async throws {
        let storage = InMemoryRecentSearchStorage([
            RecentSearch(query: "swiftlint", searchedAt: Date(timeIntervalSince1970: 0))
        ])
        let viewModel = SearchViewModel(storage: storage, client: PagedClient())
        let viewController = SearchViewController(
            viewModel: viewModel,
            imageLoader: ImageLoader(http: URLSessionHTTPClient())
        )
        let window = makeWindow()
        window.rootViewController = UINavigationController(rootViewController: viewController)
        viewController.view.layoutIfNeeded()

        viewModel.submit("kotlin")
        for _ in 0..<100 where viewModel.state.results?.items.isEmpty != false {
            try await Task.sleep(for: .milliseconds(20))
        }
        let results = try #require(viewController.view.subviews.first { $0 is UICollectionView } as? UICollectionView)
        let suggestionView = try #require(viewController.view.subviews.first { $0 is SuggestionListView })
        results.layoutIfNeeded()
        results.setContentOffset(CGPoint(x: 0, y: 600), animated: false)
        results.layoutIfNeeded()
        let offset = results.contentOffset.y

        viewModel.queryChanged("swi")
        results.layoutIfNeeded()
        #expect(suggestionView.isHidden == false)

        viewModel.queryChanged("kotlin")
        results.layoutIfNeeded()
        #expect(suggestionView.isHidden)
        #expect(offset > 0)
        #expect(results.contentOffset.y == offset)
    }
}
