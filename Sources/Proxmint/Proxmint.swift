import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A proxy from the Proxmint free proxy list (https://proxmint.com/free-proxies).
/// Every entry was checked with a real request through it within the last 30 minutes.
public struct FreeProxy: Codable, Equatable, Sendable {
    public let ip: String
    public let port: Int
    /// "http", "https", "socks4" or "socks5".
    public let `protocol`: String
    public let countryCode: String?
    public let countryName: String?
    /// "elite", "anonymous", "transparent", or nil when not measured.
    public let anonymity: String?
    public let latencyMs: Int?
    public let uptimePct: Double?
    public let score: Double?
    public let lastCheckedAt: Date?

    /// The proxy as a URL for an HTTP client, such as `socks5://1.2.3.4:1080`.
    /// An "https" proxy is an HTTP proxy that tunnels TLS with CONNECT, so it is reached over http://.
    public var url: String { "\(`protocol` == "https" ? "http" : `protocol`)://\(ip):\(port)" }
}

/// List prices for the prepaid per-GB packs. Packs never expire.
public struct Pricing: Codable, Equatable, Sendable {
    public struct Pack: Codable, Equatable, Sendable {
        public let gb: Double
        public let priceUsd: Double
        public let perGbUsd: Double
    }
    public struct Product: Codable, Equatable, Sendable {
        /// "residential", "premium-residential", "datacenter" or "mobile".
        public let product: String
        public let name: String
        public let packs: [Pack]
    }
    /// Always "USD".
    public let currency: String
    public let products: [Product]
    public let notes: [String]
}

public enum ProxmintError: Error, Equatable {
    case invalidArgument(String)
    case http(status: Int)
}

/// Client for Proxmint's public endpoints: the free proxy list and pack pricing. No API key needed.
/// Docs: https://proxmint.com/docs/api
public enum Proxmint {
    public enum ProxyProtocol: String, Sendable { case http, https, socks4, socks5 }
    public enum Anonymity: String, Sendable { case elite, anonymous, transparent }
    public enum Sort: String, Sendable { case score, latency, uptime, checked }
    public enum ProductType: String, Sendable {
        case residential, datacenter, mobile
        case premiumResidential = "premium-residential"
    }

    static let userAgent = "proxmint-swift/0.1.0 (+https://proxmint.com/free-proxies)"
    /// The server caps a page at 200 rows, so larger requests are paged.
    static let maxPageSize = 200

    /// Fetches up to `limit` proxies from the free proxy list.
    /// - Parameter country: a two-letter ISO 3166-1 code such as "de".
    public static func freeProxies(
        protocol proto: ProxyProtocol? = nil,
        country: String? = nil,
        anonymity: Anonymity? = nil,
        sort: Sort = .score,
        limit: Int = 20,
        session: URLSession = .shared
    ) async throws -> [FreeProxy] {
        if let country, country.count != 2 || !country.allSatisfy({ $0.isASCII && $0.isLetter }) {
            throw ProxmintError.invalidArgument("country must be a two-letter ISO 3166-1 code such as \"de\"")
        }
        guard limit >= 1 else { throw ProxmintError.invalidArgument("limit must be at least 1") }

        struct Page: Decodable { let rows: [FreeProxy]; let total: Int? }
        // The page size stays fixed: the server skips (page - 1) * pageSize rows.
        let size = min(limit, maxPageSize)
        var out: [FreeProxy] = []
        var page = 1
        while true {
            var query = [
                URLQueryItem(name: "sort", value: sort.rawValue),
                URLQueryItem(name: "page", value: String(page)),
                URLQueryItem(name: "pageSize", value: String(size)),
            ]
            if let proto { query.append(URLQueryItem(name: "protocol", value: proto.rawValue)) }
            if let country { query.append(URLQueryItem(name: "country", value: country.lowercased())) }
            if let anonymity { query.append(URLQueryItem(name: "anonymity", value: anonymity.rawValue)) }
            let body: Page = try await get("/api/free-proxies", query, session)
            out += body.rows
            // The pool can run out before `limit` is reached.
            if body.rows.isEmpty || out.count >= limit || out.count >= body.total ?? .max { break }
            page += 1
        }
        return Array(out.prefix(limit))
    }

    /// Fetches the list prices for every product, or only `product`.
    public static func pricing(product: ProductType? = nil, session: URLSession = .shared) async throws -> Pricing {
        try await get("/api/v1/pricing", product.map { [URLQueryItem(name: "product", value: $0.rawValue)] } ?? [], session)
    }

    static func get<T: Decodable>(_ path: String, _ query: [URLQueryItem], _ session: URLSession) async throws -> T {
        var components = URLComponents(string: "https://proxmint.com" + path)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // dataTask with a continuation, because async URLSession methods are missing from older Linux Foundation.
        let (data, response): (Data, URLResponse) = try await withCheckedThrowingContinuation { cont in
            session.dataTask(with: request) { data, response, error in
                if let data, let response { cont.resume(returning: (data, response)) }
                else { cont.resume(throwing: error ?? URLError(.badServerResponse)) }
            }.resume()
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ProxmintError.http(status: status) }
        return try decoder.decode(T.self, from: data)
    }

    /// Decodes API JSON; dates are ISO 8601 such as "2026-12-18T21:56:09.592Z".
    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { d in
            let s = try d.singleValueContainer().decode(String.self)
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = f.date(from: s) { return date }
            f.formatOptions = [.withInternetDateTime]
            if let date = f.date(from: s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "Bad date: \(s)"))
        }
        return decoder
    }
}
