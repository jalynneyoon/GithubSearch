//
//  WebLoadFailure.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import Foundation

nonisolated enum WebLoadFailure {
    static let offlineMessage = "인터넷에 연결되어 있지 않습니다"
    static let genericMessage = "페이지를 열지 못했습니다"

    /// 사용자에게 보여줄 실패가 아니면 nil
    static func message(for error: Error) -> String? {
        let nsError = error as NSError
        // 102(Frame load interrupted)는 탐색이 다른 처리로 넘어갈 때 오며, 페이지를 못 연 것이 아니다.
        if nsError.domain == "WebKitErrorDomain", nsError.code == 102 {
            return nil
        }
        guard let urlError = error as? URLError else { return genericMessage }
        switch urlError.code {
        // 페이지 안에서 다른 링크를 빠르게 누르면 이전 탐색이 이 코드로 끝난다.
        case .cancelled:
            return nil
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            return offlineMessage
        default:
            return genericMessage
        }
    }
}
