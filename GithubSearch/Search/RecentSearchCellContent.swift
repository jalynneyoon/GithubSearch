//
//  RecentSearchCellContent.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/9/26.
//

import UIKit

enum RecentSearchCellContent {
    static func configure(
        _ cell: UICollectionViewListCell,
        with search: RecentSearch,
        highlighting query: SearchQuery?,
        onDelete: @escaping () -> Void
    ) {
        // 강조 글꼴은 직접 정한 글꼴이라 글자 크기 설정이 바뀌면 다시 만들어야 한다.
        cell.configurationUpdateHandler = { cell, state in
            cell.contentConfiguration = make(for: search, highlighting: query, traits: state.traitCollection)
        }
        cell.accessories = [.customView(configuration: deleteAccessory(for: search.query, onDelete: onDelete))]
    }

    private static func make(
        for search: RecentSearch,
        highlighting query: SearchQuery?,
        traits: UITraitCollection
    ) -> UIListContentConfiguration {
        var content = UIListContentConfiguration.valueCell()
        content.attributedText = highlightedText(search, query: query, traits: traits)
        content.secondaryText = search.searchedAtText()
        content.secondaryTextProperties.color = .secondaryLabel
        content.image = UIImage(systemName: "clock.arrow.circlepath")
        content.imageProperties.tintColor = .secondaryLabel
        return content
    }

    private static func highlightedText(
        _ search: RecentSearch,
        query: SearchQuery?,
        traits: UITraitCollection
    ) -> NSAttributedString {
        let body = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        let text = NSMutableAttributedString(
            string: search.query,
            attributes: [.font: body, .foregroundColor: UIColor.label]
        )
        guard let query, let range = search.matchRange(of: query) else { return text }
        let bold = body.fontDescriptor.withSymbolicTraits(.traitBold).map { UIFont(descriptor: $0, size: 0) } ?? body
        text.addAttribute(.font, value: bold, range: NSRange(range, in: search.query))
        return text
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
}
