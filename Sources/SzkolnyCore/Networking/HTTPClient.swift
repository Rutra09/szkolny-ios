// szkolny-ios/Sources/SzkolnyCore/Networking/HTTPClient.swift

import Foundation

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
}

public struct HTTPResponse: Sendable {
    public let statusCode: Int
    public let headers: [String: String]
    public let data: Data
    public let url: URL?
    public let dateHeaderUnix: Int64

    public init(
        statusCode: Int,
        headers: [String: String],
        data: Data,
        url: URL?,
        dateHeaderUnix: Int64 = Int64(Date().timeIntervalSince1970)
    ) {
        self.statusCode = statusCode
        self.headers = headers
        self.data = data
        self.url = url
        self.dateHeaderUnix = dateHeaderUnix
    }

    public var text: String {
        String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? ""
    }

    public func header(_ name: String) -> String? {
        let target = name.lowercased()
        for (k, v) in headers where k.lowercased() == target {
            return v
        }
        return nil
    }

    public var location: String? {
        header("Location")
    }
}

public enum HTTPBody: Sendable {
    case form([(String, String)])
    case json(Data)
    case xml(String)
}

public struct HTTPRequest: Sendable {
    public var url: URL
    public var method: HTTPMethod
    public var headers: [String: String]
    public var body: HTTPBody?
    public var followRedirects: Bool
    public var timeout: TimeInterval

    public init(
        url: URL,
        method: HTTPMethod = .get,
        headers: [String: String] = [:],
        body: HTTPBody? = nil,
        followRedirects: Bool = true,
        timeout: TimeInterval = 30
    ) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.followRedirects = followRedirects
        self.timeout = timeout
    }
}

public protocol HTTPClientProtocol: Sendable {
    var cookies: CookieStore { get }
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
    func download(url: URL, method: HTTPMethod, headers: [String: String], destinationURL: URL) async throws -> URL
}

public final class URLSessionHTTPClient: NSObject, HTTPClientProtocol, URLSessionTaskDelegate, @unchecked Sendable {
    public let cookies: CookieStore
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    public init(cookies: CookieStore = CookieStore()) {
        self.cookies = cookies
        super.init()
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // Store cookies from redirect response before refusing auto-redirect
        if let url = response.url {
            Task {
                await self.cookies.storeFromResponse(response, url: url)
                completionHandler(nil)
            }
        } else {
            completionHandler(nil)
        }
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var currentURL = request.url
        var currentMethod = request.method
        var currentBody = request.body
        var redirectCount = 0

        while true {
            let startedAt = Date()
            var urlRequest = URLRequest(url: currentURL, timeoutInterval: request.timeout)
            urlRequest.httpMethod = currentMethod.rawValue

            for (k, v) in request.headers {
                urlRequest.setValue(v, forHTTPHeaderField: k)
            }
            if let cookieHeader = await cookies.cookieHeader(for: currentURL) {
                urlRequest.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
            }

            if let body = currentBody {
                switch body {
                case .form(let pairs):
                    urlRequest.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
                    urlRequest.httpBody = Self.encodeForm(pairs)
                case .json(let jsonData):
                    urlRequest.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                    urlRequest.httpBody = jsonData
                case .xml(let xmlString):
                    urlRequest.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
                    urlRequest.httpBody = Data(xmlString.utf8)
                }
            } else if currentMethod == .post {
                urlRequest.httpBody = Data()
                if urlRequest.value(forHTTPHeaderField: "Content-Length") == nil {
                    urlRequest.setValue("0", forHTTPHeaderField: "Content-Length")
                }
            }

            let data: Data
            let rawResponse: URLResponse
            do {
                (data, rawResponse) = try await session.data(for: urlRequest)
            } catch let error as URLError {
                let elapsedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
                DiagnosticLogStore.shared.error(
                    "HTTP",
                    "\(currentMethod.rawValue) \(Self.safeURLDescription(currentURL)) -> URLError(\(error.code.rawValue)) after \(elapsedMs)ms: \(error.localizedDescription)"
                )
                switch error.code {
                case .timedOut:
                    throw ApiError(tag: "HTTP", code: .timeout, underlyingDescription: error.localizedDescription)
                case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                    throw ApiError(tag: "HTTP", code: .noInternet, underlyingDescription: error.localizedDescription)
                default:
                    throw ApiError(tag: "HTTP", code: .requestFailure, underlyingDescription: error.localizedDescription)
                }
            }

            guard let httpResp = rawResponse as? HTTPURLResponse else {
                DiagnosticLogStore.shared.error("HTTP", "\(currentMethod.rawValue) \(Self.safeURLDescription(currentURL)) -> non-HTTPURLResponse")
                throw ApiError(tag: "HTTP", code: .requestFailure)
            }

            await cookies.storeFromResponse(httpResp, url: currentURL)

            var headers: [String: String] = [:]
            for (k, v) in httpResp.allHeaderFields {
                if let ks = k as? String, let vs = v as? String {
                    headers[ks] = vs
                }
            }

            let dateUnix = Self.parseHTTPDate(headers["Date"] ?? headers["date"]) ?? Int64(Date().timeIntervalSince1970)
            let result = HTTPResponse(
                statusCode: httpResp.statusCode,
                headers: headers,
                data: data,
                url: httpResp.url ?? currentURL,
                dateHeaderUnix: dateUnix
            )

            let elapsedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            let locSuffix = result.location.map { " loc=\($0)" } ?? ""
            DiagnosticLogStore.shared.network(
                "HTTP",
                "\(currentMethod.rawValue) \(Self.safeURLDescription(currentURL)) -> \(httpResp.statusCode) (\(data.count)B, \(elapsedMs)ms)\(locSuffix)"
            )
            if !(200...399).contains(httpResp.statusCode) {
                let snippet = String(result.text.prefix(400))
                if !snippet.isEmpty {
                    DiagnosticLogStore.shared.warning(
                        "HTTP",
                        "\(currentMethod.rawValue) \(Self.safeURLDescription(currentURL)) HTTP \(httpResp.statusCode) body: \(snippet)"
                    )
                }
            }

            if request.followRedirects,
               (300...399).contains(httpResp.statusCode),
               let loc = result.location,
               let nextURL = URL(string: loc, relativeTo: currentURL)?.absoluteURL,
               redirectCount < 10 {
                redirectCount += 1
                currentURL = nextURL
                if httpResp.statusCode == 302 || httpResp.statusCode == 303 || httpResp.statusCode == 301 {
                    currentMethod = .get
                    currentBody = nil
                }
                continue
            }

            return result
        }
    }

    public func download(url: URL, method: HTTPMethod, headers: [String: String], destinationURL: URL) async throws -> URL {
        var req = HTTPRequest(url: url, method: method, headers: headers, followRedirects: true, timeout: 60)
        req.body = nil
        let response = try await send(req)
        guard (200...299).contains(response.statusCode) else {
            throw ApiError(tag: "HTTPDownload", code: .fileDownload, statusCode: response.statusCode)
        }
        let dir = destinationURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try response.data.write(to: destinationURL, options: .atomic)
        return destinationURL
    }

    private static func encodeForm(_ pairs: [(String, String)]) -> Data {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=?")
        let bodyParts: [String] = pairs.map { key, val in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = val.addingPercentEncoding(withAllowedCharacters: allowed) ?? val
            return "\(k)=\(v)"
        }
        let bodyString: String = bodyParts.joined(separator: "&")
        return Data(bodyString.utf8)
    }

    private static func safeURLDescription(_ url: URL) -> String {
        DiagnosticLogStore.redactSecrets(url.absoluteString)
    }

    private static func parseHTTPDate(_ str: String?) -> Int64? {
        guard let str else { return nil }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(abbreviation: "GMT")
        df.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = df.date(from: str) else { return nil }
        return Int64(date.timeIntervalSince1970)
    }
}
