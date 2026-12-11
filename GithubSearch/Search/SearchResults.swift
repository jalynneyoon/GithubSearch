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
    // 한 페이지(30개)의 절반. 한 화면에 12개 안팎이 보여 응답을 기다리는 동안 한 화면 남짓 더 내릴 수 있다.
    static let prefetchDistance = 15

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

    func shouldLoadNextPage(afterDisplaying index: Int) -> Bool {
        canLoadNextPage && index >= items.count - Self.prefetchDistance
    }

    /// 첫 페이지 로딩은 목록 대신 전체 화면으로 보여 주므로 제외한다
    var isLoadingNextPage: Bool {
        paging == .loading && nextPage > 1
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

    /// 받는 중이던 페이지 요청을 취소했을 때, 다시 요청할 수 있는 상태로 돌린다
    mutating func cancelLoading() {
        if paging == .loading { paging = .ready }
    }

    // 페이지를 받는 사이 순위가 바뀌면 같은 저장소가 다시 올 수 있고, 목록 식별자가 겹치면 화면 갱신이 실패한다.
    mutating func append(_ page: SearchPage) {
        // 시간 초과로 덜 찾은 0개를 "결과 없음"으로 보이면 있는 저장소도 없다고 믿게 된다. 1페이지를 다시 요청하게 둔다.
        if nextPage == 1, page.incompleteResults, page.receivedCount == 0 {
            paging = .failed(.incompleteResults)
            return
        }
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
