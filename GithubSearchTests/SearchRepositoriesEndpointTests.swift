//
//  SearchRepositoriesEndpointTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct SearchRepositoriesEndpointTests {

    @Test(arguments: [
        ("swift", "q=swift&page=1"),
        ("swift ui", "q=swift%20ui&page=1"),
        ("c++", "q=c%2B%2B&page=1"),
        ("#tag", "q=%23tag&page=1"),
        ("a&page=9", "q=a%26page%3D9&page=1"),
        ("user:apple", "q=user:apple&page=1"),
        ("한글", "q=%ED%95%9C%EA%B8%80&page=1")
    ])
    func encodesQuery(query: String, expected: String) {
        let request = SearchRepositoriesEndpoint.request(query: query, page: 1)

        #expect(request.url?.absoluteString == "https://api.github.com/search/repositories?\(expected)")
    }

    @Test func roundTripsQueryValue() throws {
        let raw = "c++ a&b=c #1 user:apple 한글"
        let url = try #require(SearchRepositoriesEndpoint.request(query: raw, page: 3).url)

        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems

        #expect(items == [URLQueryItem(name: "q", value: raw), URLQueryItem(name: "page", value: "3")])
    }

    @Test func setsGitHubHeaders() {
        let request = SearchRepositoriesEndpoint.request(query: "swift", page: 1)

        #expect(request.value(forHTTPHeaderField: "Accept") == "application/vnd.github+json")
        #expect(request.value(forHTTPHeaderField: "X-GitHub-Api-Version") == "2022-11-28")
    }
}
