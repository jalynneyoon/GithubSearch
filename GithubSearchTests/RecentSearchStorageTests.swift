//
//  RecentSearchStorageTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

final class RecentSearchStorageTests {
    private let suiteName = "RecentSearchStorageTests.\(UUID().uuidString)"
    private let defaults: UserDefaults
    private let storage: UserDefaultsRecentSearchStorage

    init() throws {
        defaults = try #require(UserDefaults(suiteName: suiteName))
        storage = UserDefaultsRecentSearchStorage(defaults: defaults)
    }

    deinit {
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test func loadsEmptyWhenNothingSaved() {
        #expect(storage.load().isEmpty)
    }

    @Test func restoresSavedItems() {
        let items = [
            RecentSearch(query: "swift", searchedAt: Date(timeIntervalSince1970: 2)),
            RecentSearch(query: "kotlin", searchedAt: Date(timeIntervalSince1970: 1))
        ]

        storage.save(items)

        #expect(UserDefaultsRecentSearchStorage(defaults: defaults).load() == items)
    }

    @Test func loadsEmptyWhenDataIsCorrupted() {
        defaults.set(Data("not json".utf8), forKey: UserDefaultsRecentSearchStorage.key)

        #expect(storage.load().isEmpty)
    }
}
