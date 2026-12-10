//
//  RepoCell.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit

final class RepoCell: UICollectionViewListCell {
    private static let avatarSize = CGSize(width: 40, height: 40)

    private var imageTask: Task<Void, Never>?

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
    }

    func configure(with repo: GitHubRepo, imageLoader: ImageLoader) {
        imageTask?.cancel()
        imageTask = nil
        // 캐시에 있는 아바타를 Task로 꺼내면 한 번 기본 아이콘으로 그려진 뒤 바뀌어 깜빡인다.
        if let cached = imageLoader.cachedImage(for: repo.avatarURL) {
            contentConfiguration = Self.content(for: repo, image: cached)
            return
        }
        contentConfiguration = Self.content(for: repo, image: nil)

        imageTask = Task { [weak self] in
            guard let image = await imageLoader.image(for: repo.avatarURL), !Task.isCancelled else { return }
            self?.contentConfiguration = Self.content(for: repo, image: image)
        }
    }

    private static func content(for repo: GitHubRepo, image: UIImage?) -> UIListContentConfiguration {
        var content = UIListContentConfiguration.subtitleCell()
        content.text = repo.name
        content.secondaryText = repo.ownerLogin
        content.secondaryTextProperties.color = .secondaryLabel
        content.image = image ?? UIImage(systemName: "person.crop.circle.fill")
        content.imageProperties.tintColor = .tertiaryLabel
        content.imageProperties.maximumSize = avatarSize
        content.imageProperties.reservedLayoutSize = avatarSize
        content.imageProperties.cornerRadius = avatarSize.width / 2
        return content
    }
}
