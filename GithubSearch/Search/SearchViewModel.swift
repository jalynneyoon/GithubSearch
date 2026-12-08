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

    private let storage: any RecentSearchStorage
    private let client: any SearchRepositoriesClient
    private let now: () -> Date
    private(set) var fetchTask: Task<Void, Never>?

    init(
        storage: any RecentSearchStorage,
        client: any SearchRepositoriesClient,
        now: @escaping () -> Date = Date.init
    ) {
        self.storage = storage
        self.client = client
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

    func loadNextPage() {
        dispatch(.loadNextPage)
    }

    private func dispatch(_ action: SearchAction) {
        let commands = SearchReducer.reduce(&state, action)
        commands.forEach(execute)
    }

    private func execute(_ command: SearchCommand) {
        switch command {
        case .saveRecents(let items):
            storage.save(items)
        case .fetch(let query, let page, let requestID):
            fetch(query: query, page: page, requestID: requestID)
        case .cancelFetch:
            fetchTask?.cancel()
            fetchTask = nil
        }
    }

    private func fetch(query: String, page: Int, requestID: Int) {
        fetchTask?.cancel()
        fetchTask = Task { [weak self, client] in
            do {
                let result = try await client.search(query: query, page: page)
                guard !Task.isCancelled else { return }
                self?.dispatch(.searchResponse(requestID: requestID, result))
            } catch {
                guard !Task.isCancelled else { return }
                self?.dispatch(.searchFailed(requestID: requestID))
            }
        }
    }
}
