//
//  SearchRepositoriesResponseDTOTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation
import Testing
@testable import GithubSearch

struct SearchRepositoriesResponseDTOTests {

    private final class BundleToken {}

    private func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }

    @Test func decodesRealResponseIntoDomain() throws {
        let data = try fixture("search_repositories")

        let page = try JSONDecoder().decode(SearchRepositoriesResponseDTO.self, from: data).toDomain()

        #expect(page.totalCount == 452_000)
        #expect(page.incompleteResults == false)
        #expect(page.items == [
            GitHubRepo(
                id: 44_838_949,
                name: "swift",
                ownerLogin: "swiftlang",
                avatarURL: try #require(URL(string: "https://avatars.githubusercontent.com/u/42816656?v=4")),
                htmlURL: try #require(URL(string: "https://github.com/swiftlang/swift"))
            ),
            GitHubRepo(
                id: 790_019,
                name: "swift",
                ownerLogin: "openstack",
                avatarURL: try #require(URL(string: "https://avatars.githubusercontent.com/u/324574?v=4")),
                htmlURL: try #require(URL(string: "https://github.com/openstack/swift"))
            )
        ])
        #expect(page.receivedCount == 2)
    }

    @Test func dropsItemWithoutOwnerButCountsIt() throws {
        let data = Data(#"""
        {"total_count": 2, "incomplete_results": false, "items": [
            {"id": 1, "name": "a", "html_url": "https://github.com/x/a", "owner": null},
            {"id": 2, "name": "b", "html_url": "https://github.com/y/b",
             "owner": {"login": "y", "avatar_url": "https://avatars.githubusercontent.com/u/2"}}
        ]}
        """#.utf8)

        let page = try JSONDecoder().decode(SearchRepositoriesResponseDTO.self, from: data).toDomain()

        #expect(page.items.map(\.id) == [2])
        #expect(page.receivedCount == 2)
    }

    @Test func failsWhenRequiredFieldIsMissing() {
        let data = Data(#"{"total_count": 1, "incomplete_results": false, "items": [{"id": 1}]}"#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(SearchRepositoriesResponseDTO.self, from: data)
        }
    }
}
