import AppKit
import Foundation
import XCTest
@testable import Halo

final class SiteIconTests: XCTestCase {
    private func engine(_ template: String) -> WebSearchEngine {
        WebSearchEngine(name: "Site", keyword: "s", urlTemplate: template)
    }

    private func site(_ template: String) throws -> SiteIconSite {
        try XCTUnwrap(SiteIconSite(engine: engine(template)))
    }

    private func image(size: Int, inset: CGFloat = 0, blue: CGFloat = 0, green: CGFloat = 0) throws -> CGImage {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(srgbRed: 1, green: green, blue: blue, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: size, height: size).insetBy(dx: inset, dy: inset))
        return try XCTUnwrap(context.makeImage())
    }

    private func png(size: Int) throws -> Data {
        try XCTUnwrap(SiteIconRenderer.tile(image(size: size)))
    }

    func testPublicSitesUseHTTPS() throws {
        XCTAssertEqual(try site("https://WWW.Example.com/s?q={query}").host, "www.example.com")
        XCTAssertEqual(try site("http://example.com/s?q={query}").homeURL.absoluteString, "https://example.com/")
        XCTAssertNil(SiteIconSite(engine: engine("spotify:search:{query}")))
    }

    func testPrivateSitesAreNeverContacted() throws {
        for template in ["https://wiki.localdomain/?q={query}", "https://jira.corp.private/?q={query}", "http://localhost:3000/?q={query}", "http://192.168.1.4/?q={query}", "http://nas.local/?q={query}", "https://wiki/?q={query}", "https://example.com:8443/?q={query}"] {
            XCTAssertNil(SiteIconSite(engine: engine(template)), template)
        }
        XCTAssertEqual(
            SiteIconSource.fallback(for: try site("https://example.com/?q={query}"))?.absoluteString,
            "https://icons.duckduckgo.com/ip3/example.com.ico"
        )
    }

    func testLinksPreferTouchIconsThenSize() throws {
        let html = """
        <link rel="stylesheet" href="/a.css"><link rel="mask-icon" href="/mask.svg">
        <link rel="icon" type="image/svg+xml" href="/icon.svg">
        <link rel='shortcut icon' href='/small.png' sizes='16x16'>
        <LINK href=/big.png rel=icon sizes=96x96>
        <link rel="apple-touch-icon" href="//cdn.example.com/touch.png?a=1&amp;b=2">
        <link rel="icon" href="data:image/png;base64,AAAA">
        """
        let base = try XCTUnwrap(URL(string: "https://example.com/home/"))
        XCTAssertEqual(SiteIconSource.links(inHTML: html, baseURL: base).map(\.absoluteString), [
            "https://cdn.example.com/touch.png?a=1&b=2",
            "https://example.com/big.png",
            "https://example.com/small.png"
        ])
    }

    func testTileKeepsOpaqueIconsAndPadsTransparentOnes() throws {
        XCTAssertTrue(SiteIconRenderer.hasOpaqueCorners(try image(size: 64)))
        let padded = try image(size: 64, inset: 12)
        XCTAssertFalse(SiteIconRenderer.hasOpaqueCorners(padded))
        let tile = try XCTUnwrap(SiteIconRenderer.decode(XCTUnwrap(SiteIconRenderer.tile(padded))))
        XCTAssertEqual(tile.width, SiteIconRenderer.pixelSize)
        XCTAssertTrue(SiteIconRenderer.hasOpaqueCorners(tile))
    }

    func testLightIconsGetADarkTile() throws {
        XCTAssertTrue(SiteIconRenderer.isLight(try image(size: 64, inset: 12, blue: 1, green: 1)))
        XCTAssertFalse(SiteIconRenderer.isLight(try image(size: 64, inset: 12)))
    }

    func testLoaderIgnoresLinksFromAnotherSite() async throws {
        let target = try site("https://wiki.company.com/?q={query}")
        let login = try XCTUnwrap(URL(string: "https://company.okta.com/login"))
        let icon = try png(size: 64)
        let outcome = await SiteIconLoader { url, kind in
            if kind == .page { return SiteIconResponse(data: Data(#"<link rel="icon" href="/okta.png">"#.utf8), url: login) }
            return url.host == login.host ? SiteIconResponse(data: icon, url: url) : nil
        }.load(target)
        XCTAssertEqual(outcome, .missing)
        XCTAssertTrue(target.isSameSite(as: try XCTUnwrap(URL(string: "https://www.company.com/"))))
    }

    func testDecodeRejectsNonImages() {
        XCTAssertNil(SiteIconRenderer.decode(Data("<html></html>".utf8)))
    }

    func testLoaderFallsBackToWellKnownIcon() async throws {
        let icon = try png(size: 64)
        let loader = SiteIconLoader { url, _ in
            url.path == "/favicon.ico" ? SiteIconResponse(data: icon, url: url) : nil
        }
        guard case .found = await loader.load(try site("https://example.com/?q={query}")) else {
            return XCTFail("expected an icon")
        }
    }

    func testFallbackServiceSeesOnlyThePublicDomain() throws {
        let fallback = SiteIconSource.fallback(for: try site("https://jira.corp.example.com/?q={query}"))
        XCTAssertEqual(fallback?.absoluteString, "https://icons.duckduckgo.com/ip3/example.com.ico")
    }

    func testPrivateIconLinksAreIgnored() throws {
        let base = try XCTUnwrap(URL(string: "https://example.com/"))
        let html = #"<link rel="icon" href="https://192.168.1.1/x.png"><link rel="icon" href="http://example.com/y.png">"#
        XCTAssertEqual(SiteIconSource.links(inHTML: html, baseURL: base), [])
    }

    func testBlurryIconAfterAFailureIsProvisional() async throws {
        let small = try XCTUnwrap(smallPNG(size: 16))
        let target = try site("https://example.com/?q={query}")
        let outcome = await SiteIconLoader { url, _ in
            if url.host != "example.com" { XCTFail("the fallback must wait until the site answers") }
            if url.path == "/favicon.ico" { return SiteIconResponse(data: small, url: url) }
            throw URLError(.timedOut)
        }.load(target)
        guard case .provisional = outcome else { return XCTFail("expected a provisional icon") }
    }

    private func smallPNG(size: Int) throws -> Data? {
        NSBitmapImageRep(cgImage: try image(size: size)).representation(using: .png, properties: [:])
    }

    func testLoaderTellsMissingFromUnreachable() async throws {
        let target = try site("https://example.com/?q={query}")
        let missing = await SiteIconLoader { _, _ in nil }.load(target)
        XCTAssertEqual(missing, .missing)
        let offline = await SiteIconLoader { _, _ in throw URLError(.notConnectedToInternet) }.load(target)
        XCTAssertEqual(offline, .unreachable)
        let siteDown = await SiteIconLoader { url, _ in
            if url.host == "example.com" { throw URLError(.timedOut) }
            return nil
        }.load(target)
        XCTAssertEqual(siteDown, .unreachable)
    }

    func testStoreFetchesOnceAndKeepsTheIcon() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let icon = try png(size: 64)
        let engine = engine("https://example.com/?q={query}")

        let store = SiteIconStore(directory: directory, loader: SiteIconLoader { url, _ in SiteIconResponse(data: icon, url: url) })
        store.fetchMissing(for: [engine])
        wait(for: [expectation(for: NSPredicate { _, _ in store.iconURL(for: engine) != nil }, evaluatedWith: nil)], timeout: 5)

        let reopened = SiteIconStore(directory: directory, loader: SiteIconLoader { _, _ in
            XCTFail("a saved icon must not be fetched again")
            return nil
        })
        reopened.fetchMissing(for: [engine])
        wait(for: [expectation(for: NSPredicate { _, _ in reopened.iconURL(for: engine) != nil }, evaluatedWith: nil)], timeout: 5)
    }
}
