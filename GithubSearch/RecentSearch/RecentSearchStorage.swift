//
//  RecentSearchStorage.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated protocol RecentSearchStorage {
    func load() -> [RecentSearch]
    func save(_ items: [RecentSearch])
}

nonisolated struct UserDefaultsRecentSearchStorage: RecentSearchStorage {
    static let key = "recentSearches"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> [RecentSearch] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        return (try? JSONDecoder().decode([RecentSearch].self, from: data)) ?? []
    }

    func save(_ items: [RecentSearch]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
