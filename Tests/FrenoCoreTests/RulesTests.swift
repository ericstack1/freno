import Testing
@testable import FrenoCore

@Suite struct RulesTests {
    @Test(arguments: ["x.com", "www.x.com", "mobile.x.com", "X.COM", "x.com.", "twitter.com", "www.twitter.com"])
    func matchesX(host: String) { #expect(Domain.matches(host: host, domain: "x.com")) }

    @Test(arguments: ["netflix.com", "x.com.evil.com", "xx.com", "notx.com", "x.co", "nottwitter.com", ""])
    func ignoresLookAlikes(host: String) { #expect(!Domain.matches(host: host, domain: "x.com")) }

    @Test(arguments: [("x.com", "x.com"), (" https://www.X.com/home?a=1 ", "x.com"), ("twitter.com", "x.com"),
                      ("news.ycombinator.com", "news.ycombinator.com"), ("t.co", "t.co"), ("x.com:443/a", "x.com"), ("inbox.com.mx", "inbox.com.mx")])
    func normalizes(input: String, expected: String) { #expect(Domain.normalize(input) == expected) }

    @Test(arguments: ["", " ", "x", "com", "com.mx", "co.uk", "hola mundo", "a..com", "http://", "127.0.0.1", "ftp://x.com", "javascript:alert(1)", "-a.com"])
    func rejects(input: String) { #expect(Domain.normalize(input) == nil) }

    @Test func readsOnlyWebAddresses() {
        #expect(Domain.host(ofURL: "https://x.com/home") == "x.com")
        #expect(Domain.host(ofURL: "https://x.com@evil.com/") == "evil.com")
        #expect(Domain.host(ofURL: "https://google.com/search?q=x.com") == "google.com")
        for other in ["about:blank", "file:///x.com", "chrome://newtab", "", "favorites://"] {
            #expect(Domain.host(ofURL: other) == nil)
        }
    }
}
