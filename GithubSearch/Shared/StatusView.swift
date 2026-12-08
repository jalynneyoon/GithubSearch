//
//  StatusView.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/9/26.
//

import UIKit

/// 화면 전체를 덮고 가운데에 문구·버튼·로딩 표시를 보여준다
final class StatusView: UIView {
    private let messageLabel = UILabel()
    private let actionButton = UIButton(configuration: .bordered())
    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private var action: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        activityIndicator.stopAnimating()
        messageLabel.text = message
        messageLabel.isHidden = false
        self.action = action
        actionButton.configuration?.title = actionTitle
        actionButton.isHidden = actionTitle == nil || action == nil
        isHidden = false
    }

    func showLoading() {
        messageLabel.isHidden = true
        actionButton.isHidden = true
        action = nil
        activityIndicator.startAnimating()
        isHidden = false
    }

    func hide() {
        activityIndicator.stopAnimating()
        action = nil
        isHidden = true
    }

    private func configure() {
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.adjustsFontForContentSizeCategory = true

        actionButton.addAction(UIAction { [weak self] _ in self?.action?() }, for: .primaryActionTriggered)

        let stack = UIStackView(arrangedSubviews: [activityIndicator, messageLabel, actionButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        // 뒤 화면을 가려, 이전 내용이 비쳐 보이거나 그 아래가 눌리지 않게 한다.
        backgroundColor = .systemBackground
        accessibilityViewIsModal = true
        isHidden = true
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: safeAreaLayoutGuide.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: readableContentGuide.trailingAnchor)
        ])
    }
}
