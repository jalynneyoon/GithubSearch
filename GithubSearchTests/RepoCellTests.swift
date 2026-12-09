//
//  RepoCellTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/10/26.
//

import Foundation
import Testing
import UIKit
@testable import GithubSearch

@MainActor
struct RepoCellTests {

    private let http = GatedHTTPClient()
    private let loader: ImageLoader
    private let repo = makeRepo(1)

    init() {
        loader = ImageLoader(http: http)
    }

    private func image(of cell: RepoCell) -> UIImage? {
        (cell.contentConfiguration as? UIListContentConfiguration)?.image
    }

    private func waitUntil(_ condition: () async -> Bool) async throws {
        for _ in 0..<100 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("조건을 기다리다 시간이 지났습니다")
    }

    @Test func cachedAvatarIsSetWhileConfiguring() async throws {
        let load = Task { [loader, repo] in await loader.image(for: repo.avatarURL) }
        try await waitUntil { await http.waitingCount(for: repo.avatarURL) == 1 }
        await http.respond(to: repo.avatarURL)
        let avatar = try #require(await load.value)

        let cell = RepoCell()
        cell.configure(with: repo, imageLoader: loader)

        #expect(image(of: cell) === avatar)
    }

    @Test func missingAvatarShowsPlaceholderThenAvatar() async throws {
        let cell = RepoCell()
        cell.configure(with: repo, imageLoader: loader)
        let placeholder = image(of: cell)
        #expect(placeholder != nil)

        try await waitUntil { await http.waitingCount(for: repo.avatarURL) == 1 }
        await http.respond(to: repo.avatarURL)
        try await waitUntil { loader.cachedImage(for: repo.avatarURL) != nil }
        try await waitUntil { image(of: cell) === loader.cachedImage(for: repo.avatarURL) }

        #expect(image(of: cell) !== placeholder)
    }

    @Test func reusedCellKeepsNewAvatarWhenOldDownloadFinishes() async throws {
        let other = makeRepo(2)
        let load = Task { [loader] in await loader.image(for: other.avatarURL) }
        try await waitUntil { await http.waitingCount(for: other.avatarURL) == 1 }
        await http.respond(to: other.avatarURL)
        let otherAvatar = try #require(await load.value)

        let cell = RepoCell()
        cell.configure(with: repo, imageLoader: loader)
        try await waitUntil { await http.waitingCount(for: repo.avatarURL) == 1 }
        cell.configure(with: other, imageLoader: loader)
        await http.respond(to: repo.avatarURL)
        try await waitUntil { loader.cachedImage(for: repo.avatarURL) != nil }
        try await Task.sleep(for: .milliseconds(50))

        #expect(image(of: cell) === otherAvatar)
    }
}
