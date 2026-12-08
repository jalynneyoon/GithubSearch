//
//  SearchFailure.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/9/26.
//

import Foundation

nonisolated enum SearchFailure: Hashable, Sendable {
    case rateLimited(resetAt: Date?)
    case invalidQuery
    case offline
    case other

    init(error: Error) {
        switch error {
        case SearchRepositoriesClientError.rateLimited(let resetAt):
            self = .rateLimited(resetAt: resetAt)
        case SearchRepositoriesClientError.invalidQuery:
            self = .invalidQuery
        case let urlError as URLError where urlError.isOffline:
            self = .offline
        default:
            self = .other
        }
    }

    var isRetryable: Bool {
        self != .invalidQuery
    }

    func message(timeZone: TimeZone = .current) -> String {
        switch self {
        case .rateLimited(let resetAt?):
            let style = Date.FormatStyle(
                date: .omitted,
                time: .shortened,
                locale: Locale(identifier: "ko_KR"),
                timeZone: timeZone
            )
            return "요청이 많아 잠시 검색할 수 없습니다. \(resetAt.formatted(style)) 이후 다시 시도해 주세요"
        case .rateLimited(nil):
            return "요청이 많아 잠시 검색할 수 없습니다. 잠시 후 다시 시도해 주세요"
        case .invalidQuery:
            return "검색할 수 없는 검색어입니다. 검색어를 바꿔 다시 검색해 주세요"
        case .offline:
            return "인터넷에 연결되어 있지 않습니다"
        case .other:
            return "검색하지 못했습니다"
        }
    }
}
