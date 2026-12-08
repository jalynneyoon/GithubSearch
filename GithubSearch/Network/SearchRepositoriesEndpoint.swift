//
//  SearchRepositoriesEndpoint.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated enum SearchRepositoriesEndpoint {

    static func request(query: String, page: Int) -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.github.com"
        components.path = "/search/repositories"
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "page", value: String(page))
        ]
        // queryItems는 +를 그대로 두는데, 서버는 쿼리의 +를 공백으로 읽어 c++가 "c  "가 된다.
        components.percentEncodedQuery = components.percentEncodedQuery?
            .replacingOccurrences(of: "+", with: "%2B")
        guard let url = components.url else {
            preconditionFailure("고정된 scheme·host·path와 인코딩된 값으로는 항상 URL이 만들어진다")
        }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        return request
    }
}
