//
//  SuggestionListView.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/9/26.
//

import UIKit

// 결과 목록 위에 겹쳐 띄운다. 결과 목록의 스냅샷을 건드리지 않아야 제안이 떴다 사라져도 스크롤 위치가 남는다.
final class SuggestionListView: UIView {
    var onSelect: ((String) -> Void)?
    var onDelete: ((String) -> Void)?

    private nonisolated enum Section: Hashable {
        case main
    }

    private let collectionView = UICollectionView(
        frame: .zero,
        collectionViewLayout: UICollectionViewCompositionalLayout.list(
            using: UICollectionLayoutListConfiguration(appearance: .plain)
        )
    )
    private var dataSource: UICollectionViewDiffableDataSource<Section, String>?
    private var suggestions: [String: RecentSearch] = [:]
    private var query: SearchQuery?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .systemBackground
        isHidden = true
        accessibilityViewIsModal = true

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.keyboardDismissMode = .onDrag
        collectionView.delegate = self
        addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        dataSource = makeDataSource()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(_ suggestions: [RecentSearch], query: SearchQuery?) {
        guard let dataSource else { return }
        self.suggestions = Dictionary(suggestions.map { ($0.query, $0) }, uniquingKeysWith: { first, _ in first })
        self.query = query

        let queries = suggestions.map(\.query)
        var snapshot = NSDiffableDataSourceSnapshot<Section, String>()
        snapshot.appendSections([.main])
        snapshot.appendItems(queries)
        // 식별자가 검색어 문자열이라 입력이 바뀌어도 남은 항목은 "변경 없음"이 된다. 강조와 날짜를 새로 그리도록 직접 표시한다.
        let existing = Set(dataSource.snapshot().itemIdentifiers)
        snapshot.reconfigureItems(queries.filter(existing.contains))
        dataSource.apply(snapshot, animatingDifferences: !isHidden)
        isHidden = suggestions.isEmpty
    }

    private func makeDataSource() -> UICollectionViewDiffableDataSource<Section, String> {
        typealias Registration = UICollectionView.CellRegistration<UICollectionViewListCell, String>
        let registration = Registration { [weak self] cell, _, query in
            guard let self, let search = suggestions[query] else { return }
            RecentSearchCellContent.configure(cell, with: search, highlighting: self.query) { [weak self] in
                self?.onDelete?(query)
            }
        }
        return UICollectionViewDiffableDataSource(collectionView: collectionView) { collectionView, indexPath, query in
            collectionView.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: query)
        }
    }
}

extension SuggestionListView: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let query = dataSource?.itemIdentifier(for: indexPath) else { return }
        onSelect?(query)
    }
}
