//
//  RepoWebViewController.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit
import WebKit

final class RepoWebViewController: UIViewController {
    private let initialURL: URL
    private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    private let progressView = UIProgressView(progressViewStyle: .bar)
    private let failureView = UIView()
    private let failureLabel = UILabel()
    private lazy var backItem = makeToolbarItem("chevron.backward", label: "뒤로") {
        $0.moveInHistory { $0.goBack() }
    }
    private lazy var forwardItem = makeToolbarItem("chevron.forward", label: "앞으로") {
        $0.moveInHistory { $0.goForward() }
    }
    private lazy var reloadItem = makeToolbarItem("arrow.clockwise", label: "새로고침") { $0.reload() }
    private var observations: [NSKeyValueObservation] = []
    private var failedURL: URL?

    init(url: URL, title: String) {
        self.initialURL = url
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.largeTitleDisplayMode = .never
        configureWebView()
        configureProgressView()
        configureFailureView()
        toolbarItems = [backItem, .flexibleSpace(), forwardItem, .flexibleSpace(), reloadItem]
        observeWebView()
        webView.load(URLRequest(url: initialURL))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(false, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setToolbarHidden(true, animated: animated)
    }

    private func configureWebView() {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        // 가장자리 스와이프는 검색 화면으로 돌아가는 데만 쓰고, 웹 안 이동은 툴바로 한다.
        webView.allowsBackForwardNavigationGestures = false
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func configureProgressView() {
        progressView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor)
        ])
    }

    private func configureFailureView() {
        failureLabel.textColor = .secondaryLabel
        failureLabel.textAlignment = .center
        failureLabel.numberOfLines = 0
        failureLabel.font = .preferredFont(forTextStyle: .body)
        failureLabel.adjustsFontForContentSizeCategory = true

        var retryConfiguration = UIButton.Configuration.bordered()
        retryConfiguration.title = "다시 시도"
        let retryButton = UIButton(configuration: retryConfiguration, primaryAction: UIAction { [weak self] _ in
            self?.retry()
        })

        let stack = UIStackView(arrangedSubviews: [failureLabel, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        // 웹 전체를 덮어, 실패 전 페이지가 비쳐 보이거나 그 아래 링크가 눌리지 않게 한다.
        failureView.backgroundColor = .systemBackground
        failureView.isHidden = true
        failureView.accessibilityViewIsModal = true
        failureView.translatesAutoresizingMaskIntoConstraints = false
        failureView.addSubview(stack)
        view.addSubview(failureView)
        NSLayoutConstraint.activate([
            failureView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            failureView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            failureView.topAnchor.constraint(equalTo: view.topAnchor),
            failureView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.centerYAnchor.constraint(equalTo: failureView.safeAreaLayoutGuide.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: failureView.readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: failureView.readableContentGuide.trailingAnchor)
        ])
    }

    private func makeToolbarItem(
        _ systemName: String,
        label: String,
        action: @escaping (RepoWebViewController) -> Void
    ) -> UIBarButtonItem {
        let item = UIBarButtonItem(
            image: UIImage(systemName: systemName),
            primaryAction: UIAction { [weak self] _ in
                guard let self else { return }
                action(self)
            }
        )
        item.accessibilityLabel = label
        return item
    }

    private func observeWebView() {
        // WKWebView는 이 값들을 메인 스레드에서 바꾸고 알린다.
        observations = [
            webView.observe(\.estimatedProgress) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateProgress() }
            },
            webView.observe(\.isLoading) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateProgress() }
            },
            webView.observe(\.canGoBack) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateToolbar() }
            },
            webView.observe(\.canGoForward) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateToolbar() }
            }
        ]
        updateProgress()
        updateToolbar()
    }

    private func updateProgress() {
        progressView.isHidden = !webView.isLoading
        let progress = Float(webView.estimatedProgress)
        // 새로 불러올 때 막대가 끝에서 처음으로 거꾸로 줄어드는 애니메이션을 막는다.
        progressView.setProgress(progress, animated: webView.isLoading && progress > progressView.progress)
    }

    private func updateToolbar() {
        backItem.isEnabled = webView.canGoBack
        forwardItem.isEnabled = webView.canGoForward
    }

    private func showFailure(_ error: Error) {
        guard let message = WebLoadFailure.message(for: error) else { return }
        failedURL = (error as NSError).userInfo[NSURLErrorFailingURLErrorKey] as? URL
        failureLabel.text = message
        failureView.isHidden = false
    }

    // 같은 문서 안 이동(pushState로 쌓인 기록)은 탐색 시작 콜백이 오지 않아 실패 화면이 남는다.
    private func moveInHistory(_ move: (WKWebView) -> Void) {
        failureView.isHidden = true
        move(webView)
    }

    // 첫 페이지가 실패하면 웹에 다시 불러올 주소가 없어 reload()가 아무 일도 하지 않는다.
    private func reload() {
        if failureView.isHidden {
            webView.reload()
        } else {
            retry()
        }
    }

    private func retry() {
        failureView.isHidden = true
        webView.load(URLRequest(url: failedURL ?? webView.url ?? initialURL))
    }
}

extension RepoWebViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation?) {
        failureView.isHidden = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?, withError error: Error) {
        showFailure(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation?, withError error: Error) {
        showFailure(error)
    }
}

extension RepoWebViewController: WKUIDelegate {
    // target="_blank" 링크는 새 창을 요구하는데, 새 창을 만들지 않으면 눌러도 아무 일이 없다.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}
