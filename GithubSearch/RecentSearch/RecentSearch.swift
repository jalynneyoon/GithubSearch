//
//  RecentSearch.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct RecentSearch: Codable, Equatable, Sendable {
    let query: String
    let searchedAt: Date

    // 자동완성의 거르기와 강조가 같은 기준을 쓰도록 한 곳에서 찾는다.
    func matchRange(of query: SearchQuery) -> Range<String.Index>? {
        self.query.range(of: query.text, options: .caseInsensitive)
    }

    func searchedAtText(timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let style = Date.VerbatimFormatStyle(
            format: "\(year: .twoDigits). \(month: .defaultDigits). \(day: .defaultDigits).",
            locale: Locale(identifier: "ko_KR"),
            timeZone: timeZone,
            calendar: calendar
        )
        return searchedAt.formatted(style)
    }
}
