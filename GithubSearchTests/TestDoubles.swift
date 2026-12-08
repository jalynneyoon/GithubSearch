//
//  TestDoubles.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
@testable import GithubSearch

func makeRepo(_ id: Int) -> GitHubRepo {
    GitHubRepo(
        id: id,
        name: "repo\(id)",
        ownerLogin: "owner\(id)",
        avatarURL: URL(fileURLWithPath: "/avatar/\(id)"),
        htmlURL: URL(fileURLWithPath: "/repo/\(id)")
    )
}

func makePage(_ ids: [Int], total: Int, received: Int? = nil) -> SearchPage {
    SearchPage(
        totalCount: total,
        incompleteResults: false,
        items: ids.map(makeRepo),
        receivedCount: received ?? ids.count
    )
}
