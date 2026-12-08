//
//  SearchViewController.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit

final class SearchViewController: UIViewController {
    private nonisolated enum Section {
        case recent
    }

    private let viewModel: SearchViewModel
    private let searchController = UISearchController(searchResultsController: nil)
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private var dataSource: UICollectionViewDiffableDataSource<Section, String>?
    private let emptyLabel = UILabel()

    init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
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
        configureEmptyLabel()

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

        typealias CellRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, String>
        let cellRegistration = CellRegistration { [weak self] cell, _, query in
            var content = cell.defaultContentConfiguration()
            content.text = query
            content.image = UIImage(systemName: "clock.arrow.circlepath")
            content.imageProperties.tintColor = .secondaryLabel
            cell.contentConfiguration = content
            cell.accessories = [.customView(configuration: Self.deleteAccessory(for: query) {
                self?.viewModel.deleteRecent(query)
            })]
        }
        let headerRegistration = UICollectionView.SupplementaryRegistration<RecentSearchHeaderView>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] header, _, _ in
            header.onClearAll = { self?.viewModel.clearRecents() }
        }

        let dataSource = UICollectionViewDiffableDataSource<Section, String>(
            collectionView: collectionView
        ) { collectionView, indexPath, query in
            collectionView.dequeueConfiguredReusableCell(using: cellRegistration, for: indexPath, item: query)
        }
        dataSource.supplementaryViewProvider = { collectionView, _, indexPath in
            collectionView.dequeueConfiguredReusableSupplementary(using: headerRegistration, for: indexPath)
        }
        self.dataSource = dataSource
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

    private func configureEmptyLabel() {
        emptyLabel.text = "최근 검색어가 없습니다"
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
    }

    private func render(_ state: SearchState) {
        if searchController.searchBar.text != state.query {
            searchController.searchBar.text = state.query
        }

        var snapshot = NSDiffableDataSourceSnapshot<Section, String>()
        let recentQueries = state.recentSearches.items.map(\.query)
        if state.isShowingRecentSearches, !recentQueries.isEmpty {
            snapshot.appendSections([.recent])
            snapshot.appendItems(recentQueries, toSection: .recent)
        }
        dataSource?.apply(snapshot, animatingDifferences: true)

        collectionView.backgroundView = state.isShowingRecentSearches && recentQueries.isEmpty ? emptyLabel : nil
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
        guard let query = dataSource?.itemIdentifier(for: indexPath) else { return }
        searchController.searchBar.resignFirstResponder()
        viewModel.selectRecent(query)
    }
}
