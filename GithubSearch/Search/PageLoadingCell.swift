//
//  PageLoadingCell.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/10/26.
//

import UIKit

final class PageLoadingCell: UICollectionViewListCell {
    private let indicator = UIActivityIndicatorView(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(indicator)
        NSLayoutConstraint.activate([
            indicator.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            indicator.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            indicator.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor)
        ])
        isAccessibilityElement = true
        accessibilityLabel = "다음 페이지를 불러오는 중"
        accessibilityTraits = .updatesFrequently
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // 재사용된 셀이나 화면 밖에 있다 돌아온 셀에서 멈춘 인디케이터가 남지 않게 구성할 때마다 다시 돌린다.
    func startAnimating() {
        indicator.startAnimating()
    }
}
