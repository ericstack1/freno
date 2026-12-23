import CoreGraphics
import Foundation
import FrenoCore
import ImageIO
import UniformTypeIdentifiers

// Brings the icon of a site the person added, from that site and nowhere else. It is a process of its own so
// that Freno stays offline, and so that a picture from the internet is opened here, away from everything.

/// Redirects that leave the site are not followed.
final class SameSite: NSObject, URLSessionTaskDelegate {
    let domain: String
    init(_ domain: String) { self.domain = domain }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? {
        request.url.map { SiteIcon.allows($0, domain) } == true ? request : nil
    }
}

struct Fetcher {
    let domain: String
    let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral // no cookies, no cache, nothing kept
        c.httpShouldSetCookies = false
        c.httpCookieAcceptPolicy = .never
        c.urlCache = nil
        c.urlCredentialStorage = nil
        c.timeoutIntervalForRequest = 6
        c.timeoutIntervalForResource = 10
        c.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0"]
        return URLSession(configuration: c)
    }()

    private func get(_ url: URL, limit: Int, cut: Bool) async throws -> (data: Data?, url: URL) {
        let (bytes, response) = try await session.bytes(from: url, delegate: SameSite(domain))
        let end = response.url ?? url
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, SiteIcon.allows(end, domain) else { bytes.task.cancel(); return (nil, end) }
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count >= limit { bytes.task.cancel(); return (cut ? data : nil, end) }
        }
        return (data, end)
    }

    func icon() async -> Data? {
        defer { session.invalidateAndCancel() }
        let start = Date()
        var reached = false, html = "", page = URL(string: "https://\(domain)/")
        for host in [domain, "www.\(domain)"] {
            guard let url = URL(string: "https://\(host)/"), let got = try? await get(url, limit: 512 << 10, cut: true) else { continue }
            reached = true
            page = got.url
            if let data = got.data { html = String(decoding: data, as: UTF8.self); break }
        }
        guard reached, let page else { return nil }
        var best: CGImage?
        for url in SiteIcon.candidates(html: html, page: page, domain: domain) where Date().timeIntervalSince(start) < 25 {
            guard let data = try? await get(url, limit: 1 << 20, cut: false).data, let image = open(data) else { continue }
            if image.width > best?.width ?? 0 { best = image }
            if image.width >= 96 { break }
        }
        return best.flatMap(tile) ?? Data()
    }

    /// The largest picture inside, never a huge one.
    func open(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let sizes = (0..<min(CGImageSourceGetCount(source), 32)).compactMap { i -> (Int, Int)? in
            guard let p = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any], let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int,
                  (16...2048).contains(w), (16...2048).contains(h) else { return nil }
            return (i, w)
        }
        guard let index = sizes.max(by: { $0.1 < $1.1 })?.0 else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, index, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 256] as CFDictionary)
    }

    /// A square with no see-through parts. Small or cut-out icons sit on white.
    func tile(_ image: CGImage) -> Data? {
        let side = SiteIcon.side
        guard let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .high
        let full = CGRect(x: 0, y: 0, width: side, height: side), k = CGFloat(side) / CGFloat(max(image.width, image.height))
        let fit = CGSize(width: CGFloat(image.width) * k, height: CGFloat(image.height) * k)
        func draw(_ scale: CGFloat) {
            let w = fit.width * scale, h = fit.height * scale
            c.draw(image, in: CGRect(x: (CGFloat(side) - w) / 2, y: (CGFloat(side) - h) / 2, width: w, height: h))
        }
        draw(1)
        let pixels = c.data!.assumingMemoryBound(to: UInt8.self), last = side - 1
        // a third of the way in along the edges too, so that round corners still count as full
        let edge = [(side / 2, 1), (side / 2, last - 1), (1, side / 2), (last - 1, side / 2), (side / 4, 1), (last - side / 4, 1), (side / 4, last - 1), (last - side / 4, last - 1)]
        let solid = edge.allSatisfy { pixels[($0.1 * side + $0.0) * 4 + 3] > 250 }
        c.clear(full)
        c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        c.fill(full)
        draw(solid && image.width >= 48 ? 1 : 0.7)
        guard let out = c.makeImage() else { return nil }
        let data = NSMutableData()
        guard let file = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, out, nil)
        return CGImageDestinationFinalize(file) ? data as Data : nil
    }
}

final class Helper: NSObject, NSXPCListenerDelegate, IconFetching {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: IconFetching.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func fetch(_ domain: String, reply: @escaping @Sendable (Data?) -> Void) {
        guard Domain.normalize(domain) == domain else { return reply(Data()) }
        Task { reply(await Fetcher(domain: domain).icon()) }
    }
}

#if DEBUG
if CommandLine.arguments.count == 2 {
    let image = (try? Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))).flatMap(Fetcher(domain: "x.com").open)
    print(image.flatMap(Fetcher(domain: "x.com").tile).map { "tile \(SiteIcon.isTile($0))" } ?? "refused")
    exit(0)
}
#endif

let helper = Helper()
let listener = NSXPCListener.service()
listener.delegate = helper
listener.resume()
