//
//  SearchViewController.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit
import WebKit

final class SearchViewController: UIViewController {
    private nonisolated enum Section: Hashable {
        case recent
        case results
    }

    private nonisolated enum Item: Hashable {
        case recent(String)
        case repo(GitHubRepo)
        case pageFailure(SearchFailure)
        case pageLoading
    }

    private let viewModel: SearchViewModel
    private let imageLoader: ImageLoader
    private let searchController = UISearchController(searchResultsController: nil)
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private var dataSource: UICollectionViewDiffableDataSource<Section, Item>?
    private let statusView = StatusView()
    private let suggestionListView = SuggestionListView()
    // 결과 섹션이 빠지면 목록 위치도 사라진다. 보관한 결과가 다시 보일 때 돌려놓을 위치다.
    // 검색창이 켜지고 꺼지면 위쪽 여백이 바뀌므로, 여백을 뺀 콘텐츠 기준 위치로 둔다.
    private var stashedOffset: (query: String, fromTop: CGFloat)?
    private var didWarmUpWebView = false

    init(viewModel: SearchViewModel, imageLoader: ImageLoader) {
        self.viewModel = viewModel
        self.imageLoader = imageLoader
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "GitHub 검색"
        view.backgroundColor = .systemBackground
        configureSearchController()
        configureCollectionView()
        configureSuggestionListView()

        viewModel.onStateChange = { [weak self] state in
            self?.render(state)
        }
        render(viewModel.state)
    }

    private func configureSearchController() {
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "저장소 검색"
        searchController.searchBar.autocapitalizationType = .none
        searchController.searchBar.autocorrectionType = .no
        searchController.searchBar.delegate = self
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
    }

    private func makeLayout() -> UICollectionViewLayout {
        var configuration = UICollectionLayoutListConfiguration(appearance: .plain)
        configuration.headerMode = .supplementary
        return UICollectionViewCompositionalLayout.list(using: configuration)
    }

    private func configureCollectionView() {
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.keyboardDismissMode = .onDrag
        collectionView.delegate = self
        collectionView.backgroundView = statusView
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        let dataSource = makeDataSource()
        configureHeaders(of: dataSource)
        self.dataSource = dataSource
    }

    private func configureSuggestionListView() {
        suggestionListView.translatesAutoresizingMaskIntoConstraints = false
        suggestionListView.onSelect = { [weak self] query in
            self?.searchController.searchBar.resignFirstResponder()
            self?.viewModel.selectRecent(query)
        }
        suggestionListView.onDelete = { [weak self] query in
            self?.viewModel.deleteRecent(query)
        }
        view.addSubview(suggestionListView)
        NSLayoutConstraint.activate([
            suggestionListView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            suggestionListView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            suggestionListView.topAnchor.constraint(equalTo: view.topAnchor),
            suggestionListView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func makeDataSource() -> UICollectionViewDiffableDataSource<Section, Item> {
        typealias RecentRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, String>
        let recentRegistration = RecentRegistration { [weak self] cell, _, query in
            guard let search = self?.viewModel.state.visibleRecents.first(where: { $0.query == query }) else { return }
            RecentSearchCellContent.configure(cell, with: search, highlighting: nil) {
                self?.viewModel.deleteRecent(query)
            }
        }
        let repoRegistration = UICollectionView.CellRegistration<RepoCell, GitHubRepo> { [imageLoader] cell, _, repo in
            cell.configure(with: repo, imageLoader: imageLoader)
        }
        typealias FailureRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, SearchFailure>
        let failureRegistration = FailureRegistration { cell, _, failure in
            cell.contentConfiguration = Self.pageFailureContent(for: failure)
            cell.accessibilityTraits = failure.isRetryable ? .button : .staticText
        }
        let loadingRegistration = UICollectionView.CellRegistration<PageLoadingCell, Void> { cell, _, _ in
            cell.startAnimating()
        }
        return UICollectionViewDiffableDataSource<Section, Item>(
            collectionView: collectionView
        ) { collectionView, indexPath, item in
            switch item {
            case .recent(let query):
                collectionView.dequeueConfiguredReusableCell(using: recentRegistration, for: indexPath, item: query)
            case .repo(let repo):
                collectionView.dequeueConfiguredReusableCell(using: repoRegistration, for: indexPath, item: repo)
            case .pageFailure(let failure):
                collectionView.dequeueConfiguredReusableCell(using: failureRegistration, for: indexPath, item: failure)
            case .pageLoading:
                collectionView.dequeueConfiguredReusableCell(using: loadingRegistration, for: indexPath, item: ())
            }
        }
    }

    private func configureHeaders(of dataSource: UICollectionViewDiffableDataSource<Section, Item>) {
        let recentHeaderRegistration = UICollectionView.SupplementaryRegistration<RecentSearchHeaderView>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] header, _, _ in
            header.onClearAll = { self?.viewModel.clearRecents() }
        }
        let resultsHeaderRegistration = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] header, _, _ in
            self?.configureResultsHeader(header)
        }
        dataSource.supplementaryViewProvider = { [weak dataSource] collectionView, _, indexPath in
            switch dataSource?.sectionIdentifier(for: indexPath.section) {
            case .results:
                collectionView.dequeueConfiguredReusableSupplementary(using: resultsHeaderRegistration, for: indexPath)
            default:
                collectionView.dequeueConfiguredReusableSupplementary(using: recentHeaderRegistration, for: indexPath)
            }
        }
    }

    private static func pageFailureContent(for failure: SearchFailure) -> UIListContentConfiguration {
        var content = UIListContentConfiguration.cell()
        content.text = failure.message()
        content.textProperties.color = .secondaryLabel
        content.textProperties.alignment = .center
        if failure.isRetryable {
            content.secondaryText = "다시 시도"
            content.secondaryTextProperties.color = .tintColor
            content.secondaryTextProperties.font = .preferredFont(forTextStyle: .body)
            content.secondaryTextProperties.alignment = .center
        }
        return content
    }

    private func configureResultsHeader(_ header: UICollectionViewListCell) {
        var content = UIListContentConfiguration.plainHeader()
        content.text = viewModel.state.visibleResults.map { "검색 결과 \($0.totalCountText)개" }
        header.contentConfiguration = content
    }

    // 섹션을 다시 만들지 않으므로 총 개수가 바뀌어도 헤더가 다시 그려지지 않는다. 보이는 헤더만 직접 고친다.
    private func updateVisibleResultsHeader() {
        guard let section = dataSource?.snapshot().indexOfSection(.results),
              let header = collectionView.supplementaryView(
                forElementKind: UICollectionView.elementKindSectionHeader,
                at: IndexPath(item: 0, section: section)
              ) as? UICollectionViewListCell else { return }
        configureResultsHeader(header)
    }

    private func render(_ state: SearchState) {
        if searchController.searchBar.text != state.query {
            searchController.searchBar.text = state.query
        }

        var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
        let recentItems = state.visibleRecents.map { Item.recent($0.query) }
        if !recentItems.isEmpty {
            snapshot.appendSections([.recent])
            snapshot.appendItems(recentItems, toSection: .recent)
        }
        if let results = state.visibleResults, results.nextPage > 1, !results.hasNoResults {
            snapshot.appendSections([.results])
            snapshot.appendItems(results.items.map(Item.repo), toSection: .results)
            if let failure = results.failure {
                snapshot.appendItems([.pageFailure(failure)], toSection: .results)
            } else if results.isLoadingNextPage {
                snapshot.appendItems([.pageLoading], toSection: .results)
            }
        }
        applyKeepingStashedOffset(snapshot, state)
        warmUpWebViewOnce(after: state)
        updateVisibleResultsHeader()
        renderStatus(state)
        suggestionListView.apply(state.visibleSuggestions, query: SearchQuery(state.query))
    }

    private func applyKeepingStashedOffset(
        _ snapshot: NSDiffableDataSourceSnapshot<Section, Item>,
        _ state: SearchState
    ) {
        let wasShowingResults = dataSource?.snapshot().sectionIdentifiers.contains(.results) == true
        let isShowingResults = snapshot.sectionIdentifiers.contains(.results)
        if wasShowingResults, !isShowingResults, let stashed = state.stashedResults {
            stashedOffset = (stashed.query, collectionView.contentOffset.y + collectionView.adjustedContentInset.top)
        }
        guard !wasShowingResults, isShowingResults,
              let saved = stashedOffset, saved.query == state.visibleResults?.query else {
            dataSource?.apply(snapshot, animatingDifferences: true)
            if state.stashedResults == nil, !isShowingResults { stashedOffset = nil }
            return
        }
        // 애니메이션 중에는 콘텐츠 크기가 다 정해지지 않아 위치가 잘린다. 되살리는 한 번은 바로 적용한다.
        dataSource?.apply(snapshot, animatingDifferences: false)
        collectionView.layoutIfNeeded()
        let inset = collectionView.adjustedContentInset
        let maxY = max(-inset.top, collectionView.contentSize.height - collectionView.bounds.height + inset.bottom)
        collectionView.contentOffset.y = min(max(saved.fromTop - inset.top, -inset.top), maxY)
        stashedOffset = nil
    }

    // 앱에서 처음 만드는 WKWebView는 WebKit을 띄우느라 첫 상세 진입을 멈추게 한다.
    // 첫 결과가 그려진 다음 차례에 하나 만들어 바로 버린다. 첫 진입까지 붙잡아 두는 방식은 첫 진입 멈춤이 오히려 더 컸다(#21 측정).
    private func warmUpWebViewOnce(after state: SearchState) {
        guard !didWarmUpWebView, let results = state.visibleResults, results.nextPage > 1, !results.hasNoResults else {
            return
        }
        didWarmUpWebView = true
        DispatchQueue.main.async {
            _ = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        }
    }

    private func renderStatus(_ state: SearchState) {
        if state.isShowingEmptyRecents {
            statusView.show(message: "최근 검색어가 없습니다")
            return
        }
        guard let results = state.visibleResults else {
            statusView.hide()
            return
        }
        if results.hasNoResults {
            statusView.show(message: "'\(results.query)'에 대한 검색 결과가 없습니다")
        } else if results.nextPage > 1 {
            statusView.hide()
        } else if let failure = results.failure {
            let retry: (() -> Void)? = failure.isRetryable ? { [weak self] in self?.viewModel.retry() } : nil
            statusView.show(message: failure.message(), actionTitle: "다시 시도", action: retry)
        } else {
            statusView.showLoading()
        }
    }
}

extension SearchViewController: UISearchBarDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        viewModel.queryChanged(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        viewModel.submit(searchBar.text ?? "")
        searchBar.resignFirstResponder()
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        viewModel.queryChanged("")
    }
}

extension SearchViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        switch dataSource?.itemIdentifier(for: indexPath) {
        case .recent(let query):
            searchController.searchBar.resignFirstResponder()
            viewModel.selectRecent(query)
        case .repo(let repo):
            let webViewController = RepoWebViewController(url: repo.htmlURL, title: repo.name)
            navigationController?.pushViewController(webViewController, animated: true)
        case .pageFailure:
            viewModel.retry()
        case .pageLoading, nil:
            break
        }
    }

    func collectionView(_ collectionView: UICollectionView, shouldHighlightItemAt indexPath: IndexPath) -> Bool {
        switch dataSource?.itemIdentifier(for: indexPath) {
        case .pageFailure(let failure):
            failure.isRetryable
        case .pageLoading:
            false
        default:
            true
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        guard case .repo = dataSource?.itemIdentifier(for: indexPath),
              let results = viewModel.state.visibleResults,
              results.shouldLoadNextPage(afterDisplaying: indexPath.item) else { return }
        // willDisplay는 컬렉션 뷰가 보이는 셀을 갱신하는 도중에 불린다.
        // 여기서 바로 요청하면 로딩 행을 붙이는 스냅샷 적용이 그 갱신과 겹쳐 UIKit이 경고한다.
        Task { [weak self] in
            self?.viewModel.loadNextPage()
        }
    }
}
