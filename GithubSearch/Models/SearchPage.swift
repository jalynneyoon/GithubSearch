//
//  SearchPage.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct SearchPage: Equatable, Sendable {
    let totalCount: Int
    let incompleteResults: Bool
    let items: [GitHubRepo]
    // 보여줄 수 없어 뺀 항목까지 센 개수. 마지막 페이지 판정은 서버가 보낸 개수 기준이어야 한다.
    let receivedCount: Int
}
