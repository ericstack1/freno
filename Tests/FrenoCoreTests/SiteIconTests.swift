import Foundation
import Testing
@testable import FrenoCore

struct SiteIconTests {
    let page = URL(string: "https://www.reddit.com/")!

    @Test func theBiggestIconOfTheSiteComesFirst() {
        let html = """
        <LINK rel="shortcut icon" href="/small.ico"><link rel='icon' sizes='192x192' href='https://www.reddit.com/big.png?a=1&amp;b=2'>
        <link href=/touch.png rel=apple-touch-icon><link rel="icon" type="image/svg+xml" href="/a.svg"><link rel="stylesheet" href="/icon.css">
        """
        #expect(SiteIcon.candidates(html: html, page: page, domain: "reddit.com").map(\.absoluteString) == [
            "https://www.reddit.com/big.png?a=1&b=2", "https://www.reddit.com/touch.png", "https://www.reddit.com/small.ico",
            "https://www.reddit.com/apple-touch-icon.png", "https://www.reddit.com/favicon.ico",
        ])
    }

    @Test func neverAsksAnyoneElse() {
        let html = #"<link rel="icon" href="https://cdn.other.com/a.png"><link rel="icon" href="//evilreddit.com/a.png"><link rel="icon" href="http://reddit.com/a.png"><link rel="icon" href="data:image/png;base64,AAAA"><link rel="icon" href="file:///etc/passwd">"#
        #expect(SiteIcon.candidates(html: html, page: page, domain: "reddit.com").allSatisfy { $0.host() == "www.reddit.com" && ["apple-touch-icon.png", "favicon.ico"].contains($0.lastPathComponent) })
    }

    @Test(arguments: [("https://reddit.com/a", true), ("https://i.reddit.com/a", true), ("http://reddit.com/a", false), ("https://reddit.com.evil.com/a", false),
                      ("https://127.0.0.1/a", false), ("https://reddit.com:8443/a", false), ("https://me@reddit.com/a", false)])
    func staysInTheSite(url: String, allowed: Bool) {
        #expect(SiteIcon.allows(URL(string: url)!, "reddit.com") == allowed)
    }

    @Test(.timeLimit(.minutes(1))) func aHostilePageDoesNotHang() {
        let start = Date()
        for html in [String(repeating: "<link ", count: 80_000), "<link rel=icon href=" + String(repeating: " ", count: 500_000), String(repeating: "<link rel=icon href=/a.png>", count: 18_000), String(repeating: "<link rel='icon' href='/" + String(repeating: "a ", count: 900) + "'>", count: 250)] {
            #expect(SiteIcon.candidates(html: html, page: page, domain: "reddit.com").count <= 7)
        }
        #expect(Date().timeIntervalSince(start) < 3)
    }

    @Test func onlyTheHelpersPictureIsKept() {
        let head: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 128, 0, 0, 0, 128]
        #expect(SiteIcon.isTile(Data(head + [8])))
        #expect(!SiteIcon.isTile(Data(head.dropLast() + [129])))
        #expect(!SiteIcon.isTile(Data("<svg>".utf8)) && !SiteIcon.isTile(Data()))
    }

    @Test func aBrokenPageStillHasTheUsualPlaces() {
        #expect(SiteIcon.candidates(html: "<link rel=icon <<< href", page: page, domain: "reddit.com").count == 2)
        #expect(SiteIcon.candidates(html: "", page: page, domain: "reddit.com").count == 2)
    }
}
