//
//  SearchResults.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct SearchResults: Equatable, Sendable {
    // 검색 API는 검색어마다 앞쪽 1,000개까지만 돌려준다. 그 뒤 페이지는 422로 실패한다.
    static let reachableLimit = 1_000

    let query: String
    private(set) var items: [GitHubRepo] = []
    private(set) var totalCount = 0
    private(set) var receivedCount = 0
    private(set) var nextPage = 1
    private(set) var isLoading = false
    private(set) var hasFailed = false
    private var reachedEmptyPage = false

    init(query: String) {
        self.query = query
    }

    var hasMorePages: Bool {
        !reachedEmptyPage && receivedCount < min(totalCount, Self.reachableLimit)
    }

    var canLoadNextPage: Bool {
        !isLoading && !hasFailed && nextPage > 1 && hasMorePages
    }

    var totalCountText: String {
        totalCount.formatted(.number.locale(Locale(identifier: "ko_KR")))
    }

    mutating func startLoading() {
        isLoading = true
        hasFailed = false
    }

    // 페이지를 받는 사이 순위가 바뀌면 같은 저장소가 다시 올 수 있고, 목록 식별자가 겹치면 화면 갱신이 실패한다.
    mutating func append(_ page: SearchPage) {
        var seen = Set(items.map(\.id))
        items += page.items.filter { seen.insert($0.id).inserted }
        totalCount = page.totalCount
        receivedCount += page.receivedCount
        reachedEmptyPage = page.receivedCount == 0
        nextPage += 1
        isLoading = false
    }

    mutating func fail() {
        isLoading = false
        hasFailed = true
    }
}
