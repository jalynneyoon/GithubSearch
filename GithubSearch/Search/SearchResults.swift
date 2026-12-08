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

    nonisolated enum Paging: Equatable, Sendable {
        case ready
        case loading
        case failed(SearchFailure)
        case finished
    }

    let query: String
    private(set) var items: [GitHubRepo] = []
    private(set) var totalCount = 0
    private(set) var receivedCount = 0
    private(set) var nextPage = 1
    private(set) var paging = Paging.ready

    init(query: String) {
        self.query = query
    }

    var canLoadNextPage: Bool {
        paging == .ready && nextPage > 1
    }

    /// 첫 페이지를 받았고 결과가 하나도 없다
    var hasNoResults: Bool {
        paging == .finished && items.isEmpty
    }

    var failure: SearchFailure? {
        guard case .failed(let failure) = paging else { return nil }
        return failure
    }

    var totalCountText: String {
        totalCount.formatted(.number.locale(Locale(identifier: "ko_KR")))
    }

    mutating func startLoading() {
        paging = .loading
    }

    // 페이지를 받는 사이 순위가 바뀌면 같은 저장소가 다시 올 수 있고, 목록 식별자가 겹치면 화면 갱신이 실패한다.
    mutating func append(_ page: SearchPage) {
        var seen = Set(items.map(\.id))
        items += page.items.filter { seen.insert($0.id).inserted }
        totalCount = page.totalCount
        receivedCount += page.receivedCount
        nextPage += 1
        let reachedEnd = page.receivedCount == 0 || receivedCount >= min(totalCount, Self.reachableLimit)
        paging = reachedEnd ? .finished : .ready
    }

    // 다음 페이지의 422는 검색어 문제가 아니라 더 받을 수 없는 페이지라는 뜻이라, 받은 데까지로 끝낸다.
    mutating func fail(_ failure: SearchFailure) {
        paging = failure == .invalidQuery && nextPage > 1 ? .finished : .failed(failure)
    }
}
