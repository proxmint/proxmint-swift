import XCTest
@testable import Proxmint

// Offline: decodes fixtures in the shape the live API returns. Nothing here touches the network.
final class ProxmintTests: XCTestCase {
    func testDecodeFixtures() throws {
        let proxies = Data("""
        [{"ip":"20.98.234.24","port":8080,"protocol":"https","countryCode":"us","countryName":"United States",
          "anonymity":"elite","latencyMs":360,"uptimePct":99,"score":96,"lastCheckedAt":"2026-12-18T21:56:09.592Z"},
         {"ip":"1.2.3.4","port":1080,"protocol":"socks5","countryCode":"de","countryName":"Germany",
          "anonymity":null,"latencyMs":120,"uptimePct":80.5,"score":70,"lastCheckedAt":"2026-12-18T21:50:00Z"}]
        """.utf8)
        let rows = try Proxmint.decoder.decode([FreeProxy].self, from: proxies)
        XCTAssertEqual(rows.map(\.url), ["http://20.98.234.24:8080", "socks5://1.2.3.4:1080"])
        XCTAssertNil(rows[1].anonymity)
        XCTAssertEqual(rows[1].uptimePct, 80.5)
        XCTAssertEqual(rows[0].lastCheckedAt?.timeIntervalSince1970 ?? 0, 1_797_630_969.592, accuracy: 0.001)
        XCTAssertEqual(rows[1].lastCheckedAt?.timeIntervalSince1970, 1_797_630_600)

        let pricing = try Proxmint.decoder.decode(Pricing.self, from: Data("""
        {"currency":"USD","products":[{"product":"residential","name":"Residential",
          "packs":[{"gb":3,"priceUsd":5.4,"perGbUsd":1.8},{"gb":5,"priceUsd":8.75,"perGbUsd":1.75}]}],
         "notes":["Pricing page: https://proxmint.com/pricing"]}
        """.utf8))
        XCTAssertEqual(pricing.currency, "USD")
        XCTAssertEqual(pricing.products.first?.packs.last, .init(gb: 5, priceUsd: 8.75, perGbUsd: 1.75))
    }
}
