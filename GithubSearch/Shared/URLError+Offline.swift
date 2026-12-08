//
//  URLError+Offline.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/9/26.
//

import Foundation

extension URLError {
    // 호스트를 찾거나 연결하지 못하는 경우도 대부분 기기 쪽 연결 문제라 함께 묶는다.
    // timedOut은 연결된 상태에서 서버가 느려도 오므로 넣지 않는다.
    nonisolated var isOffline: Bool {
        switch code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
             .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            true
        default:
            false
        }
    }
}
