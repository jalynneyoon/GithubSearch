//
//  SearchViewModel.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

final class SearchViewModel {
    private(set) var state: SearchState {
        didSet {
            guard state != oldValue else { return }
            onStateChange?(state)
        }
    }

    var onStateChange: ((SearchState) -> Void)?
    var onSearch: ((String) -> Void)?

    private let storage: any RecentSearchStorage
    private let now: () -> Date

    init(storage: any RecentSearchStorage, now: @escaping () -> Date = Date.init) {
        self.storage = storage
        self.now = now
        state = SearchState(recentSearches: RecentSearches(storage.load()))
    }

    func queryChanged(_ query: String) {
        dispatch(.queryChanged(query))
    }

    func submit(_ query: String) {
        dispatch(.submit(query, searchedAt: now()))
    }

    func selectRecent(_ query: String) {
        dispatch(.selectRecent(query, searchedAt: now()))
    }

    func deleteRecent(_ query: String) {
        dispatch(.deleteRecent(query))
    }

    func clearRecents() {
        dispatch(.clearRecents)
    }

    private func dispatch(_ action: SearchAction) {
        let commands = SearchReducer.reduce(&state, action)
        commands.forEach(execute)
    }

    private func execute(_ command: SearchCommand) {
        switch command {
        case .saveRecents(let items):
            storage.save(items)
        case .search(let query):
            onSearch?(query)
        }
    }
}
