//
//  GithubSearchTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/7/26.
//

import Foundation
import Testing

struct GithubSearchTests {

    // 최소 지원 버전(iOS 16)이 빌드 설정에서 바뀌지 않았는지 지킨다.
    @Test func minimumOSVersionIsIOS16() {
        let version = Bundle.main.object(forInfoDictionaryKey: "MinimumOSVersion") as? String
        #expect(version == "16.0")
    }
}
