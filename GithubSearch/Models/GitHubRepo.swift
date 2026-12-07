//
//  GitHubRepo.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated struct GitHubRepo: Equatable, Hashable, Sendable, Identifiable {
    let id: Int
    let name: String
    let ownerLogin: String
    let avatarURL: URL
    let htmlURL: URL
}
