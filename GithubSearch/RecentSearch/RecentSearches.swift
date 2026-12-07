//
//  RecentSearches.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct RecentSearches: Equatable, Sendable {
    static let limit = 10

    private(set) var items: [RecentSearch] = []

    // 기록 순서가 최신순의 기준이다. 날짜로 다시 정렬하면 같은 시각이나 시계 변경 때 재시작 전후 순서가 달라진다.
    init(_ stored: [RecentSearch] = []) {
        items = Array(stored.prefix(Self.limit))
    }

    mutating func record(_ raw: String, at date: Date) {
        guard let query = SearchQuery(raw) else { return }
        items.removeAll { query.isSame(as: $0.query) }
        items.insert(RecentSearch(query: query.text, searchedAt: date), at: 0)
        if items.count > Self.limit {
            items.removeLast(items.count - Self.limit)
        }
    }

    mutating func remove(_ raw: String) {
        guard let query = SearchQuery(raw) else { return }
        items.removeAll { query.isSame(as: $0.query) }
    }

    mutating func clear() {
        items.removeAll()
    }
}
