# Proxmint for Swift

A small Swift client for [Proxmint](https://proxmint.com)'s public API: the
[free proxy list](https://proxmint.com/free-proxies) (every entry checked with a real request in the last
30 minutes) and the per-GB pack prices for residential, premium residential, datacenter and mobile proxies.
No API key. URLSession and async/await, no dependencies. macOS 12+, iOS 15+ and Linux.

## Install

```swift
.package(url: "https://github.com/proxmint/proxmint-swift.git", from: "0.1.0")
```

Then add `.product(name: "Proxmint", package: "proxmint-swift")` to your target's dependencies.

## Example

```swift
import Proxmint

let proxies = try await Proxmint.freeProxies(protocol: .socks5, country: "de", limit: 10)
for proxy in proxies { print(proxy.url, proxy.latencyMs ?? 0) }

let pricing = try await Proxmint.pricing(product: .residential)
print(pricing.products[0].packs.map { "\($0.gb) GB: $\($0.priceUsd)" })
```

`freeProxies` filters by protocol (`.http`, `.https`, `.socks4`, `.socks5`), two-letter country code and
anonymity (`.elite`, `.anonymous`, `.transparent`), sorts by `.score`, `.latency`, `.uptime` or `.checked`,
and pages past the 200-row server cap on its own.

API docs: https://proxmint.com/docs/api

## License

MIT
