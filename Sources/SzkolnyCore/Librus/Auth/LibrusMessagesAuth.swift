// szkolny-ios/Sources/SzkolnyCore/Librus/Auth/LibrusMessagesAuth.swift

import Foundation

public enum LibrusMessagesAuth {
    private static let tag = "LoginLibrusMessages"

    public static func authenticate(
        session: LibrusSessionData,
        http: any HTTPClientProtocol
    ) async throws {
        guard session.profile != nil else {
            throw ApiError(tag: tag, code: .profileMissing)
        }

        if session.isMessagesLoginValid, let sid = session.messagesSessionId {
            await http.cookies.setCookie(host: "wiadomosci.librus.pl", name: "DZIENNIKSID", value: sid)
            session.satisfiedMethods.insert(.librusMessages)
            return
        }

        await http.cookies.clear(host: "wiadomosci.librus.pl")

        guard session.satisfiedMethods.contains(.librusSynergia) else {
            throw ApiError(tag: tag, code: .loginMethodNotSatisfied)
        }

        var currentURL = LibrusConstants.messagesLoginURL

        for _ in 0..<6 {
            guard let url = URL(string: currentURL) else {
                throw ApiError(tag: tag, code: .requestFailure)
            }

            let response = try await http.send(HTTPRequest(
                url: url,
                method: .get,
                headers: ["User-Agent": LibrusConstants.synergiaUserAgent],
                followRedirects: false
            ))

            if let location = response.location, !location.isEmpty {
                if location.contains("MultiDomainLogon") {
                    currentURL = URL(string: location, relativeTo: url)?.absoluteString ?? location
                    continue
                }
                if location.contains("AutoLogon") {
                    try await captureSessionId(session: session, http: http, response: response)
                    session.satisfiedMethods.insert(.librusMessages)
                    return
                }
            }

            let text = response.text

            // Fall back gracefully to Synergia HTML messages if invisible reCAPTCHA or eAccessDeny appears
            if text.contains("grecaptcha.ready") || text.contains("eAccessDeny") {
                session.messagesLoginSuccessful = false
                session.satisfiedMethods.insert(.librusMessages)
                return
            }

            if text.contains("<status>ok</status>") {
                try await captureSessionId(session: session, http: http, response: response)
                session.satisfiedMethods.insert(.librusMessages)
                return
            }

            if let errorCode = LibrusMessagesClient.mapMessagesXMLError(in: text) {
                throw ApiError(tag: tag, code: errorCode, statusCode: response.statusCode, responseSnippet: text)
            }

            throw ApiError(tag: tag, code: .librusMessagesOther, statusCode: response.statusCode, responseSnippet: text)
        }

        session.messagesLoginSuccessful = false
        session.satisfiedMethods.insert(.librusMessages)
    }

    private static func captureSessionId(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        response: HTTPResponse
    ) async throws {
        var sessionId = await http.cookies.cookie(host: "wiadomosci.librus.pl", name: "DZIENNIKSID")
        sessionId = sessionId?
            .replacingOccurrences(of: "-MAINT", with: "")
            .replacingOccurrences(of: "MAINT", with: "")

        guard let sid = sessionId, !sid.isEmpty else {
            throw ApiError(
                tag: tag,
                code: .loginLibrusMessagesNoSessionId,
                statusCode: response.statusCode,
                responseSnippet: response.text
            )
        }

        session.messagesSessionId = sid
        session.messagesSessionIdExpiryTime = response.dateHeaderUnix + 45 * 60
    }
}
