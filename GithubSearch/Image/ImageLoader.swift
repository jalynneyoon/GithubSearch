//
//  ImageLoader.swift
//  GithubSearch
//
//  Created by JohyeonYoon on 12/8/26.
//

import UIKit

actor ImageLoader {
    private let http: any HTTPClient
    private let cache = NSCache<NSURL, UIImage>()
    private let thumbnailSize: CGSize

    init(http: any HTTPClient, thumbnailSize: CGSize = CGSize(width: 120, height: 120)) {
        self.http = http
        self.thumbnailSize = thumbnailSize
        cache.countLimit = 300
    }

    /// 호출한 Task가 취소되면 요청도 취소되고 nil을 돌려준다.
    func image(for url: URL) async -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached
        }
        guard let (data, _) = try? await http.data(for: URLRequest(url: url)),
              let image = UIImage(data: data) else {
            return nil
        }
        // 원본 아바타는 셀보다 훨씬 커서 그대로 두면 캐시 메모리가 빠르게 는다.
        let thumbnail = await image.byPreparingThumbnail(ofSize: thumbnailSize) ?? image
        cache.setObject(thumbnail, forKey: url as NSURL)
        return thumbnail
    }
}
