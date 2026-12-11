//
//  TestDoubles.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import UIKit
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

func makePage(_ ids: [Int], total: Int, received: Int? = nil, incomplete: Bool = false) -> SearchPage {
    SearchPage(
        totalCount: total,
        incompleteResults: incomplete,
        items: ids.map(makeRepo),
        receivedCount: received ?? ids.count
    )
}

func makeImageData() -> Data {
    UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).pngData { context in
        UIColor.red.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
    }
}
