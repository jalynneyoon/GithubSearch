//
//  SearchViewController.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit

final class SearchViewController: UIViewController {
    private nonisolated enum Section: Hashable {
        case recent
        // 총 개수가 바뀔 때만 섹션이 바뀌어 헤더가 다시 그려진다.
        case results(totalCountText: String)
    }

    private nonisolated enum Item: Hashable {
        case recent(String)
        case repo(GitHubRepo)
    }

    private let viewModel: SearchViewModel
    private let imageLoader: ImageLoader
    private let searchController = UISearchController(searchResultsController: nil)
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private var dataSource: UICollectionViewDiffableDataSource<Section, Item>?
    private let messageLabel = UILabel()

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
        configureMessageLabel()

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

    private func makeDataSource() -> UICollectionViewDiffableDataSource<Section, Item> {
        typealias RecentRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, String>
        let recentRegistration = RecentRegistration { [weak self] cell, _, query in
            var content = cell.defaultContentConfiguration()
            content.text = query
            content.image = UIImage(systemName: "clock.arrow.circlepath")
            content.imageProperties.tintColor = .secondaryLabel
            cell.contentConfiguration = content
            cell.accessories = [.customView(configuration: Self.deleteAccessory(for: query) {
                self?.viewModel.deleteRecent(query)
            })]
        }
        let repoRegistration = UICollectionView.CellRegistration<RepoCell, GitHubRepo> { [imageLoader] cell, _, repo in
            cell.configure(with: repo, imageLoader: imageLoader)
        }
        return UICollectionViewDiffableDataSource<Section, Item>(
            collectionView: collectionView
        ) { collectionView, indexPath, item in
            switch item {
            case .recent(let query):
                collectionView.dequeueConfiguredReusableCell(using: recentRegistration, for: indexPath, item: query)
            case .repo(let repo):
                collectionView.dequeueConfiguredReusableCell(using: repoRegistration, for: indexPath, item: repo)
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
        ) { [weak dataSource] header, _, indexPath in
            var content = UIListContentConfiguration.plainHeader()
            if case .results(let totalCountText) = dataSource?.sectionIdentifier(for: indexPath.section) {
                content.text = "검색 결과 \(totalCountText)개"
            }
            header.contentConfiguration = content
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

    private static func deleteAccessory(
        for query: String,
        onDelete: @escaping () -> Void
    ) -> UICellAccessory.CustomViewConfiguration {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "xmark"), for: .normal)
        button.tintColor = .secondaryLabel
        button.accessibilityLabel = "\(query) 삭제"
        button.addAction(UIAction { _ in onDelete() }, for: .touchUpInside)
        button.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        return .init(customView: button, placement: .trailing(), reservedLayoutWidth: .custom(44))
    }

    private func configureMessageLabel() {
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.adjustsFontForContentSizeCategory = true
    }

    private func render(_ state: SearchState) {
        if searchController.searchBar.text != state.query {
            searchController.searchBar.text = state.query
        }

        var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
        let recentQueries = state.visibleRecentQueries
        if !recentQueries.isEmpty {
            snapshot.appendSections([.recent])
            snapshot.appendItems(recentQueries.map(Item.recent), toSection: .recent)
        }
        if let results = state.visibleResults, results.nextPage > 1 {
            let section = Section.results(totalCountText: results.totalCountText)
            snapshot.appendSections([section])
            snapshot.appendItems(results.items.map(Item.repo), toSection: section)
        }
        dataSource?.apply(snapshot, animatingDifferences: true)

        messageLabel.text = message(for: state)
        collectionView.backgroundView = messageLabel.text == nil ? nil : messageLabel
    }

    private func message(for state: SearchState) -> String? {
        if state.isShowingEmptyRecents {
            return "최근 검색어가 없습니다"
        }
        if let results = state.visibleResults, results.hasFailed, results.items.isEmpty {
            return "검색하지 못했습니다"
        }
        return nil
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
        case nil:
            break
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        guard case .repo = dataSource?.itemIdentifier(for: indexPath),
              indexPath.item == collectionView.numberOfItems(inSection: indexPath.section) - 1 else { return }
        viewModel.loadNextPage()
    }
}
