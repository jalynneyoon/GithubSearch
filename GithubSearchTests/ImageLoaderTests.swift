//
//  ImageLoaderTests.swift
//  GithubSearchTests
//
//  Created by JohyeonYoon on 12/10/26.
//

import Foundation
import Testing
import UIKit
@testable import GithubSearch

struct ImageLoaderTests {

    private let http = GatedHTTPClient()
    private let loader: ImageLoader
    private let url = URL(fileURLWithPath: "/avatar/1")

    init() {
        loader = ImageLoader(http: http)
    }

    private func waitUntil(_ condition: () async -> Bool) async throws {
        for _ in 0..<100 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("조건을 기다리다 시간이 지났습니다")
    }

    /// 두 호출이 모두 같은 내려받기를 기다리기 시작할 때까지 기다린다.
    private func startTwoCalls() async throws -> (Task<UIImage?, Never>, Task<UIImage?, Never>) {
        let first = Task { [loader, url] in await loader.image(for: url) }
        try await waitUntil { await http.waitingCount(for: url) == 1 }
        let second = Task { [loader, url] in await loader.image(for: url) }
        try await Task.sleep(for: .milliseconds(50))
        return (first, second)
    }

    @Test func sameURLAtOnceRequestsOnce() async throws {
        let (first, second) = try await startTwoCalls()
        #expect(await http.requestCounts[url] == 1)

        await http.respond(to: url)

        #expect(await first.value != nil)
        #expect(await second.value != nil)
        #expect(await http.requestCounts[url] == 1)
    }

    @Test func differentURLsRequestSeparately() async throws {
        let other = URL(fileURLWithPath: "/avatar/2")
        let first = Task { [loader, url] in await loader.image(for: url) }
        let second = Task { [loader] in await loader.image(for: other) }
        try await waitUntil { await http.waitingCount(for: url) == 1 }
        try await waitUntil { await http.waitingCount(for: other) == 1 }

        await http.respond(to: url)
        await http.respond(to: other)

        #expect(await first.value != nil)
        #expect(await second.value != nil)
    }

    @Test func cachedImageAppearsOnlyAfterDownload() async throws {
        #expect(loader.cachedImage(for: url) == nil)
        let call = Task { [loader, url] in await loader.image(for: url) }
        try await waitUntil { await http.waitingCount(for: url) == 1 }
        #expect(loader.cachedImage(for: url) == nil)

        await http.respond(to: url)
        let image = await call.value

        #expect(image != nil)
        #expect(loader.cachedImage(for: url) === image)
    }

    @Test func cancellingOneCallKeepsTheOtherWaiting() async throws {
        let (first, second) = try await startTwoCalls()

        first.cancel()
        await http.respond(to: url)

        #expect(await first.value == nil)
        #expect(await second.value != nil)
        #expect(await http.cancelledCount == 0)
    }

    @Test func downloadFinishesAndCachesWhenEveryCallIsCancelled() async throws {
        let (first, second) = try await startTwoCalls()

        first.cancel()
        second.cancel()
        await http.respond(to: url)

        #expect(await first.value == nil)
        #expect(await second.value == nil)
        #expect(await http.cancelledCount == 0)
        try await waitUntil { loader.cachedImage(for: url) != nil }
    }

    @Test func failureIsNotCachedAndNextCallRequestsAgain() async throws {
        let failed = Task { [loader, url] in await loader.image(for: url) }
        try await waitUntil { await http.waitingCount(for: url) == 1 }
        await http.fail(url)
        #expect(await failed.value == nil)
        #expect(loader.cachedImage(for: url) == nil)

        let retried = Task { [loader, url] in await loader.image(for: url) }
        try await waitUntil { await http.waitingCount(for: url) == 1 }
        await http.respond(to: url)

        #expect(await retried.value != nil)
        #expect(await http.requestCounts[url] == 2)
    }
}
