//
//  ImageLoader.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit

// NSCache는 여러 스레드에서 동시에 읽고 써도 안전하지만 SDK에 Sendable 표시가 없다.
// 셀이 actor를 거치지 않고 메인 스레드에서 바로 꺼내 쓰도록 감싼다.
nonisolated final class ImageCache: @unchecked Sendable {
    private let cache = NSCache<NSURL, UIImage>()

    init(countLimit: Int) {
        cache.countLimit = countLimit
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func set(_ image: UIImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL)
    }
}

actor ImageLoader {
    private let http: any HTTPClient
    private nonisolated let cache = ImageCache(countLimit: 300)
    private let thumbnailSize: CGSize
    // 같은 owner의 저장소가 한 화면에 여럿 뜨면 같은 아바타를 동시에 찾는다. 받는 중인 요청을 같이 기다리게 한다.
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    init(http: any HTTPClient, thumbnailSize: CGSize = CGSize(width: 120, height: 120)) {
        self.http = http
        self.thumbnailSize = thumbnailSize
    }

    nonisolated func cachedImage(for url: URL) -> UIImage? {
        cache.image(for: url)
    }

    /// 호출한 Task가 취소되면 nil을 돌려준다. 내려받기는 다른 호출과 함께 쓰므로 끊지 않고 끝까지 받아 캐시한다.
    func image(for url: URL) async -> UIImage? {
        if let cached = cache.image(for: url) {
            return cached
        }
        let download = inFlight[url] ?? startDownload(url)
        let image = await download.value
        return Task.isCancelled ? nil : image
    }

    private func startDownload(_ url: URL) -> Task<UIImage?, Never> {
        let download = Task {
            defer { inFlight[url] = nil }
            guard let (data, _) = try? await http.data(for: URLRequest(url: url)),
                  let image = UIImage(data: data) else {
                return nil as UIImage?
            }
            // 원본 아바타는 셀보다 훨씬 커서 그대로 두면 캐시 메모리가 빠르게 는다.
            let thumbnail = await image.byPreparingThumbnail(ofSize: thumbnailSize) ?? image
            cache.set(thumbnail, for: url)
            return thumbnail
        }
        inFlight[url] = download
        return download
    }
}
