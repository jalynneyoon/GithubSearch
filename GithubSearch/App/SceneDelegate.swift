//
//  SceneDelegate.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/7/26.
//

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let http = URLSessionHTTPClient()
        let viewModel = SearchViewModel(
            storage: UserDefaultsRecentSearchStorage(),
            client: GitHubSearchRepositoriesClient(http: http)
        )
        let root = SearchViewController(viewModel: viewModel, imageLoader: ImageLoader(http: http))

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UINavigationController(rootViewController: root)
        window.makeKeyAndVisible()
        self.window = window
    }
}
