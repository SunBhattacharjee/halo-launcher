import CoreGraphics
import Foundation

enum SiteIconOutcome: Equatable {
    case found(Data)
    case provisional(Data)
    case missing
    case unreachable
}

struct SiteIconResponse {
    let data: Data
    let url: URL
}

private final class SiteIconRedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(request.url.map(SiteIconSite.isFetchable) == true ? request : nil)
    }
}

struct SiteIconLoader {
    enum Kind {
        case page
        case image
    }

    var fetch: (URL, Kind) async throws -> SiteIconResponse?

    static let live: SiteIconLoader = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 15
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        let session = URLSession(configuration: config)
        return SiteIconLoader { url, kind in try await download(url, kind: kind, session: session) }
    }()

    func load(_ site: SiteIconSite) async -> SiteIconOutcome {
        var hadFailure = false
        var best: CGImage?

        func attempt(_ url: URL, _ kind: Kind) async -> SiteIconResponse? {
            do {
                return try await fetch(url, kind)
            } catch {
                hadFailure = true
                return nil
            }
        }

        func consider(_ url: URL) async {
            guard let response = await attempt(url, .image), let image = SiteIconRenderer.decode(response.data) else { return }
            if image.width > (best?.width ?? 0) { best = image }
        }

        let page = await attempt(site.homeURL, .page)
        let linked = page.flatMap { page -> [URL]? in
            guard site.isSameSite(as: page.url) else { return nil }
            return SiteIconSource.links(inHTML: String(decoding: page.data, as: UTF8.self), baseURL: page.url)
        } ?? []
        for url in linked.prefix(4) + SiteIconSource.wellKnown(for: site) where !isSharp(best) {
            await consider(url)
        }
        if !isSharp(best), !hadFailure, let fallback = SiteIconSource.fallback(for: site) {
            await consider(fallback)
        }
        if let best, let tile = SiteIconRenderer.tile(best) {
            return hadFailure && !isSharp(best) ? .provisional(tile) : .found(tile)
        }
        return hadFailure ? .unreachable : .missing
    }

    private func isSharp(_ image: CGImage?) -> Bool {
        (image?.width ?? 0) >= SiteIconRenderer.sharpEnough
    }

    private static func download(_ url: URL, kind: Kind, session: URLSession) async throws -> SiteIconResponse? {
        var request = URLRequest(url: url)
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
            forHTTPHeaderField: "User-Agent"
        )
        let (bytes, response) = try await session.bytes(for: request, delegate: SiteIconRedirectGuard())
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            bytes.task.cancel()
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 429 || status >= 500 { throw URLError(.badServerResponse) }
            return nil
        }
        let limit = kind == .page ? 512 * 1024 : 1024 * 1024
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count >= limit { break }
        }
        if data.count >= limit {
            bytes.task.cancel()
            if kind == .image { return nil }
        }
        return SiteIconResponse(data: data, url: http.url ?? url)
    }
}
