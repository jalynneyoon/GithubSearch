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
    // 저장된 값은 직접 수정되었거나 이전 형식일 수 있다. 중복이 남으면 목록 식별자가 겹쳐 화면 갱신이 실패하므로 앞쪽 항목만 남긴다.
    init(_ stored: [RecentSearch] = []) {
        var seen = Set<String>()
        for item in stored {
            guard items.count < Self.limit, let query = SearchQuery(item.query) else { continue }
            guard seen.insert(query.text.lowercased()).inserted else { continue }
            items.append(RecentSearch(query: query.text, searchedAt: item.searchedAt))
        }
    }

    func suggestions(for query: SearchQuery) -> [RecentSearch] {
        items.filter { $0.matchRange(of: query) != nil }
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
