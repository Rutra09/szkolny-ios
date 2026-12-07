// szkolny-ios/Sources/SzkolnyCore/Security/CookieStore.swift

import Foundation

public actor CookieStore {
    private var cookiesByHost: [String: [String: String]] = [:]

    public init() {}

    public func setCookie(host: String, name: String, value: String?) {
        let normalizedHost = host.lowercased()
        var map = cookiesByHost[normalizedHost] ?? [:]
        if let value {
            map[name] = value
        } else {
            map.removeValue(forKey: name)
        }
        cookiesByHost[normalizedHost] = map
    }

    public func cookie(host: String, name: String) -> String? {
        let normalizedHost = host.lowercased()
        if let direct = cookiesByHost[normalizedHost]?[name] {
            return direct
        }
        for (storedHost, map) in cookiesByHost where normalizedHost.hasSuffix(storedHost) {
            if let val = map[name] {
                return val
            }
        }
        return nil
    }

    public func clear(host: String) {
        cookiesByHost.removeValue(forKey: host.lowercased())
    }

    public func clearAll() {
        cookiesByHost.removeAll()
    }

    public func cookieHeader(for url: URL) -> String? {
        guard let host = url.host?.lowercased() else { return nil }
        var combined: [String: String] = [:]
        for (storedHost, map) in cookiesByHost {
            if host == storedHost || host.hasSuffix(".\(storedHost)") {
                for (k, v) in map {
                    combined[k] = v
                }
            }
        }
        guard !combined.isEmpty else { return nil }
        return combined
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "; ")
    }

    public func storeFromResponse(_ response: HTTPURLResponse, url: URL) {
        var headerPairs: [String: String] = [:]
        for (key, val) in response.allHeaderFields {
            if let k = key as? String, let v = val as? String {
                headerPairs[k] = v
            }
        }
        let parsed = HTTPCookie.cookies(withResponseHeaderFields: headerPairs, for: url)
        for cookie in parsed {
            let domain = cookie.domain.hasPrefix(".")
                ? String(cookie.domain.dropFirst())
                : cookie.domain
            let targetHost = domain.isEmpty ? (url.host ?? "") : domain
            setCookie(host: targetHost, name: cookie.name, value: cookie.value)
        }
    }
}
