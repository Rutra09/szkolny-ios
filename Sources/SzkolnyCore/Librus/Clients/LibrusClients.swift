// szkolny-ios/Sources/SzkolnyCore/Librus/Clients/LibrusClients.swift

import Foundation
import SwiftSoup

public struct LibrusPortalClient: Sendable {
    public let http: any HTTPClientProtocol

    public init(http: any HTTPClientProtocol) {
        self.http = http
    }

    public func portalGet(
        tag: String = "LibrusPortal",
        path: String,
        method: HTTPMethod = .get,
        jsonPayload: [String: Any]? = nil,
        accessToken: String?
    ) async throws -> (data: Data, json: [String: Any], response: HTTPResponse) {
        guard let url = URL(string: LibrusConstants.portalAPIURL + path) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        var headers: [String: String] = [
            "User-Agent": LibrusConstants.librusUserAgent,
            "Accept": "application/json"
        ]
        if let accessToken {
            headers["Authorization"] = "Bearer \(accessToken)"
        }
        var body: HTTPBody?
        if let jsonPayload {
            let payloadData = try JSONSerialization.data(withJSONObject: jsonPayload)
            body = .json(payloadData)
        }

        let response = try await http.send(HTTPRequest(
            url: url,
            method: method,
            headers: headers,
            body: body
        ))

        guard !response.data.isEmpty else {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(path) -> HTTP \(response.statusCode) empty response")
            if response.statusCode == 401 || response.statusCode == 403 {
                throw ApiError(tag: tag, code: .librusPortalAccessDenied, statusCode: response.statusCode)
            }
            throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode)
        }

        let parsed = (try? JSONSerialization.jsonObject(with: response.data)) as? [String: Any]
        guard let json = parsed else {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(path) -> HTTP \(response.statusCode) non-JSON: \(String(response.text.prefix(300)))")
            if response.statusCode == 401 || response.statusCode == 403 {
                throw ApiError(tag: tag, code: .librusPortalAccessDenied, statusCode: response.statusCode, responseSnippet: response.text)
            }
            throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode, responseSnippet: response.text)
        }

        if response.statusCode != 200 {
            let errKey = (json["reason"] as? String)
                ?? (json["message"] as? String)
                ?? (json["hint"] as? String)
                ?? (json["Code"] as? String)
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(path) -> HTTP \(response.statusCode) key=\(errKey ?? "-") body=\(String(response.text.prefix(300)))")
            if let errKey {
                let code = Self.mapPortalError(errKey, hint: json["hint"] as? String)
                throw ApiError(tag: tag, code: code, statusCode: response.statusCode, responseSnippet: response.text)
            }
            throw ApiError(
                tag: tag,
                code: (response.statusCode == 401 || response.statusCode == 403) ? .librusPortalAccessDenied : .requestFailure,
                statusCode: response.statusCode,
                responseSnippet: response.text
            )
        }

        return (response.data, json, response)
    }

    public static func mapPortalError(_ reason: String, hint: String? = nil) -> ApiErrorCode {
        switch reason {
        case "requires_an_action":
            return .librusPortalSynergiaDisconnected
        case "Access token is invalid":
            return .librusPortalAccessDenied
        case "ApiDisabled":
            return .librusPortalApiDisabled
        case "Account not found":
            return .librusPortalSynergiaNotFound
        case "Unable to refresh the account":
            return .librusPortalMaintenance
        default:
            if hint == "Error while decoding to JSON" {
                return .librusPortalAccessDenied
            }
            return .librusPortalOther
        }
    }
}

public struct LibrusApiClient: Sendable {
    public let http: any HTTPClientProtocol

    public init(http: any HTTPClientProtocol) {
        self.http = http
    }

    public func apiGet(
        tag: String = "LibrusApi",
        endpoint: String,
        method: HTTPMethod = .get,
        jsonPayload: [String: Any]? = nil,
        accessToken: String?,
        ignoreErrors: Set<ApiErrorCode> = []
    ) async throws -> (data: Data, json: [String: Any], response: HTTPResponse) {
        let normalized = endpoint.hasPrefix("/") ? String(endpoint.dropFirst()) : endpoint
        guard let url = URL(string: "\(LibrusConstants.apiBaseURL)/\(normalized)") else {
            throw ApiError(tag: tag, code: .requestFailure)
        }

        var headers: [String: String] = [
            "User-Agent": LibrusConstants.librusUserAgent,
            "Accept": "application/json"
        ]
        if let accessToken {
            headers["Authorization"] = "Bearer \(accessToken)"
        }
        var body: HTTPBody?
        if let jsonPayload {
            let payloadData = try JSONSerialization.data(withJSONObject: jsonPayload)
            body = .json(payloadData)
        }

        let response = try await http.send(HTTPRequest(
            url: url,
            method: method,
            headers: headers,
            body: body
        ))

        if response.statusCode == 503 {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP 503 Maintenance")
            throw ApiError(tag: tag, code: .librusApiMaintenance, statusCode: response.statusCode, responseSnippet: response.text)
        }

        guard !response.data.isEmpty else {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) empty response")
            if response.statusCode == 403 {
                throw ApiError(tag: tag, code: .librusApiResourceAccessDenied, statusCode: response.statusCode)
            }
            if response.statusCode == 401 {
                throw ApiError(tag: tag, code: .librusApiAccessDenied, statusCode: response.statusCode)
            }
            throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode)
        }

        let parsed = (try? JSONSerialization.jsonObject(with: response.data)) as? [String: Any]
        if response.statusCode != 200 {
            let errKey = (parsed?["Code"] as? String)
                ?? (parsed?["Message"] as? String)
                ?? (parsed?["Status"] as? String)
                ?? (response.text.isEmpty ? nil : response.text)
            DiagnosticLogStore.shared.warning(
                tag,
                "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) key=\(errKey ?? "-") body=\(String(response.text.prefix(300)))"
            )
            if let errKey {
                var code = Self.mapApiError(errKey, message: parsed?["Message"] as? String)
                if code == .librusApiOther {
                    if response.statusCode == 403 {
                        code = .librusApiResourceAccessDenied
                    } else if response.statusCode == 401 {
                        code = .librusApiAccessDenied
                    } else if response.statusCode == 404 {
                        code = .librusApiResourceNotFound
                    }
                }
                if !ignoreErrors.contains(code) {
                    throw ApiError(tag: tag, code: code, statusCode: response.statusCode, responseSnippet: response.text)
                }
            } else {
                let fallbackCode: ApiErrorCode = switch response.statusCode {
                case 401: .librusApiAccessDenied
                case 403: .librusApiResourceAccessDenied
                case 404: .librusApiResourceNotFound
                default: .requestFailure
                }
                if !ignoreErrors.contains(fallbackCode) {
                    throw ApiError(tag: tag, code: fallbackCode, statusCode: response.statusCode, responseSnippet: response.text)
                }
            }
        }

        guard let json = parsed else {
            if response.statusCode == 200 {
                throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode, responseSnippet: response.text)
            }
            throw ApiError(tag: tag, code: .requestFailure, statusCode: response.statusCode, responseSnippet: response.text)
        }

        return (response.data, json, response)
    }

    public static func mapApiError(_ code: String, message: String? = nil) -> ApiErrorCode {
        switch code {
        case "TokenIsExpired": return .librusApiTokenExpired
        case "Insufficient scopes": return .librusApiInsufficientScopes
        case "Request is denied": return .librusApiAccessDenied
        case "Resource not found": return .librusApiResourceNotFound
        case "NotFound": return .librusApiDataNotFound
        case "AccessDeny":
            if message == "Student timetable is not public" {
                return .librusApiTimetableNotPublic
            }
            return .librusApiResourceAccessDenied
        case "LuckyNumberIsNotActive": return .librusApiLuckyNumberNotActive
        case "NotesIsNotActive": return .librusApiNotesNotActive
        case "PointGradesIsNotActive", "DescriptiveGradesIsNotActive", "BehaviourGradesIsNotActive", "TextGradesIsNotActive":
            return .librusApiResourceAccessDenied
        case "InvalidRequest": return .librusApiInvalidRequestParams
        case "Nieprawidłowy węzeł.": return .librusApiIncorrectEndpoint
        case "NoticeboardProblem": return .librusApiNoticeboardProblem
        case "DeviceRegistered": return .librusApiDeviceRegistered
        case "Maintenance": return .librusApiMaintenance
        default: return .librusApiOther
        }
    }
}

public struct LibrusSynergiaClient: Sendable {
    public let http: any HTTPClientProtocol

    public init(http: any HTTPClientProtocol) {
        self.http = http
    }

    public func synergiaGet(
        tag: String = "LibrusSynergia",
        endpoint: String,
        method: HTTPMethod = .get,
        parameters: [(String, String)] = []
    ) async throws -> (text: String, response: HTTPResponse) {
        let normalized = endpoint.hasPrefix("/") ? String(endpoint.dropFirst()) : endpoint
        guard let url = URL(string: "\(LibrusConstants.synergiaBaseURL)/\(normalized)") else {
            throw ApiError(tag: tag, code: .requestFailure)
        }

        let body: HTTPBody? = (method == .post && !parameters.isEmpty) ? .form(parameters) : nil
        let response = try await http.send(HTTPRequest(
            url: url,
            method: method,
            headers: ["User-Agent": LibrusConstants.librusUserAgent],
            body: body
        ))

        let text = response.text
        guard !text.isEmpty else {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) empty Synergia response")
            throw ApiError(tag: tag, code: response.statusCode == 403 ? .librusSynergiaAccessDenied : .responseEmpty, statusCode: response.statusCode)
        }

        if !text.contains("jesteś zalogowany") && !text.contains("Podgląd zadania") {
            let code: ApiErrorCode
            if text.contains("stop.png") || response.statusCode == 403 || response.statusCode == 401 {
                code = .librusSynergiaAccessDenied
            } else if text.contains("Przerwa techniczna") || response.statusCode == 503 {
                code = .librusSynergiaMaintenance
            } else {
                code = .librusSynergiaOther
            }
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) code=\(code) body=\(String(text.prefix(300)))")
            throw ApiError(tag: tag, code: code, statusCode: response.statusCode, responseSnippet: text)
        }

        return (text, response)
    }

    public func redirectUrlGet(
        tag: String = "LibrusSynergia",
        urlString: String
    ) async throws -> String {
        guard let url = URL(string: urlString) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        let response = try await http.send(HTTPRequest(
            url: url,
            method: .get,
            headers: ["User-Agent": LibrusConstants.librusUserAgent],
            followRedirects: false
        ))
        guard let location = response.location, !location.isEmpty else {
            DiagnosticLogStore.shared.warning(tag, "redirectUrlGet \(urlString) -> HTTP \(response.statusCode) without Location")
            throw ApiError(
                tag: tag,
                code: (response.statusCode == 403 || response.statusCode == 401) ? .librusSynergiaAccessDenied : .librusSynergiaOther,
                statusCode: response.statusCode,
                responseSnippet: response.text
            )
        }
        return location
    }
}

public struct LibrusMessagesClient: Sendable {
    public let http: any HTTPClientProtocol

    public init(http: any HTTPClientProtocol) {
        self.http = http
    }

    public static func buildRequestXML(parameters: [(String, String)] = []) -> String {
        let fields = parameters.map { key, value in
            "<\(key)>\(TextUtilities.escapeXML(value))</\(key)>"
        }.joined()
        return "<service><header/><data>\(fields)</data></service>"
    }

    public static func mapMessagesXMLError(in text: String) -> ApiErrorCode? {
        if text.contains("<message>Niepoprawny login i/lub hasło.</message>") {
            return .loginLibrusMessagesInvalidLogin
        }
        if text.contains("<message>Nie odnaleziono wiadomości.</message>") {
            return .librusMessagesNotFound
        }
        if text.contains("stop.png") {
            return .librusSynergiaAccessDenied
        }
        if text.contains("eAccessDeny") {
            return .librusMessagesAccessDenied
        }
        if text.contains("OffLine") {
            return .librusMessagesMaintenance
        }
        if text.contains("<status>error</status>") {
            return .librusMessagesError
        }
        if text.contains("<type>eVarWhitThisNameNotExists</type>") {
            return .librusMessagesAccessDenied
        }
        if text.contains("<error>") {
            return .librusMessagesOther
        }
        return nil
    }

    public func messagesRequest(
        tag: String = "LibrusMessages",
        module: String,
        method: HTTPMethod = .post,
        parameters: [(String, String)] = [],
        sessionId: String?
    ) async throws -> (xml: String, document: Document, response: HTTPResponse) {
        if let sessionId {
            await http.cookies.setCookie(host: "wiadomosci.librus.pl", name: "DZIENNIKSID", value: sessionId)
        }

        let normalized = module.hasPrefix("/") ? String(module.dropFirst()) : module
        guard let url = URL(string: "\(LibrusConstants.messagesBaseURL)/\(normalized)") else {
            throw ApiError(tag: tag, code: .requestFailure)
        }

        let xmlBody = Self.buildRequestXML(parameters: parameters)
        let response = try await http.send(HTTPRequest(
            url: url,
            method: method,
            headers: ["User-Agent": LibrusConstants.synergiaUserAgent],
            body: .xml(xmlBody)
        ))

        let text = response.text
        guard !text.isEmpty else {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) empty XML response")
            throw ApiError(
                tag: tag,
                code: (response.statusCode == 403 || response.statusCode == 401) ? .librusMessagesAccessDenied : .responseEmpty,
                statusCode: response.statusCode
            )
        }

        if let errorCode = Self.mapMessagesXMLError(in: text) {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) XML error=\(errorCode) body=\(String(text.prefix(300)))")
            throw ApiError(tag: tag, code: errorCode, statusCode: response.statusCode, responseSnippet: text)
        }

        if response.statusCode == 403 || response.statusCode == 401 {
            DiagnosticLogStore.shared.warning(tag, "\(method.rawValue) \(normalized) -> HTTP \(response.statusCode) body=\(String(text.prefix(300)))")
            throw ApiError(tag: tag, code: .librusMessagesAccessDenied, statusCode: response.statusCode, responseSnippet: text)
        }

        let doc = try SwiftSoup.parse(text, "", Parser.xmlParser())
        return (text, doc, response)
    }

    public func sandboxPost(
        tag: String = "LibrusSandbox",
        action: String,
        parameters: [(String, String)] = []
    ) async throws -> [String: Any] {
        guard let url = URL(string: LibrusConstants.sandboxBaseURL + action) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        let response = try await http.send(HTTPRequest(
            url: url,
            method: .post,
            headers: ["User-Agent": LibrusConstants.synergiaUserAgent],
            body: parameters.isEmpty ? nil : .form(parameters)
        ))
        guard !response.data.isEmpty,
              let json = (try? JSONSerialization.jsonObject(with: response.data)) as? [String: Any] else {
            throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode, responseSnippet: response.text)
        }
        return json
    }

    public func sandboxDownload(
        url: URL,
        method: HTTPMethod = .get,
        destinationURL: URL
    ) async throws -> URL {
        try await http.download(
            url: url,
            method: method,
            headers: ["User-Agent": LibrusConstants.synergiaUserAgent],
            destinationURL: destinationURL
        )
    }
}
