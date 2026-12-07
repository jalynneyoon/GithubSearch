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

    // 저장된 값이 손상됐거나 규칙이 바뀌었을 수 있어 같은 규칙으로 다시 쌓는다.
    init(_ stored: [RecentSearch] = []) {
        for item in stored.sorted(by: { $0.searchedAt < $1.searchedAt }) {
            record(item.query, at: item.searchedAt)
        }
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
