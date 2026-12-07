//
//  SearchQuery.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct SearchQuery: Equatable, Sendable {
    let text: String

    init?(_ raw: String) {
        let words = raw.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return nil }
        text = words.joined(separator: " ")
    }

    // GitHub 검색이 대소문자를 구분하지 않으므로 최근 검색어 중복 판단도 맞춘다.
    func isSame(as other: String) -> Bool {
        guard let other = SearchQuery(other) else { return false }
        return text.lowercased() == other.text.lowercased()
    }
}
