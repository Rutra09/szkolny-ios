// szkolny-ios/Sources/SzkolnyCore/Librus/Auth/LibrusSynergiaAuth.swift

import Foundation

public enum LibrusSynergiaAuth {
    private static let tag = "LoginLibrusSynergia"

    public static func authenticate(
        session: LibrusSessionData,
        http: any HTTPClientProtocol
    ) async throws {
        guard session.profile != nil else {
            throw ApiError(tag: tag, code: .profileMissing)
        }

        if session.isSynergiaLoginValid, let sid = session.synergiaSessionId {
            await http.cookies.setCookie(host: "synergia.librus.pl", name: "DZIENNIKSID", value: sid)
            session.satisfiedMethods.insert(.librusSynergia)
            return
        }

        await http.cookies.clear(host: "synergia.librus.pl")

        guard session.satisfiedMethods.contains(.librusApi),
              let apiToken = session.apiAccessToken, !apiToken.isEmpty else {
            throw ApiError(tag: tag, code: .loginMethodNotSatisfied)
        }

        let apiClient = LibrusApiClient(http: http)
        let (_, json, _) = try await apiClient.apiGet(
            tag: tag,
            endpoint: "AutoLoginToken",
            method: .post,
            accessToken: apiToken
        )

        guard let autoToken = json["Token"] as? String, !autoToken.isEmpty else {
            throw ApiError(tag: tag, code: .loginLibrusSynergiaNoToken)
        }

        let tokenURLString = LibrusConstants.synergiaTokenLoginURLTemplate
            .replacingOccurrences(of: "TOKEN", with: autoToken) + "/uczen/widok/centrum_powiadomien"
        guard let tokenURL = URL(string: tokenURLString) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }

        let response = try await http.send(HTTPRequest(
            url: tokenURL,
            method: .get,
            headers: ["User-Agent": LibrusConstants.librusUserAgent],
            followRedirects: false
        ))

        let location = response.location ?? ""
        if location.hasSuffix("przerwa_techniczna") {
            throw ApiError(tag: tag, code: .librusSynergiaMaintenance, statusCode: response.statusCode, responseSnippet: response.text)
        }

        guard location.hasSuffix("centrum_powiadomien") else {
            throw ApiError(tag: tag, code: .loginLibrusSynergiaTokenInvalid, statusCode: response.statusCode, responseSnippet: response.text)
        }

        guard let sessionId = await http.cookies.cookie(host: "synergia.librus.pl", name: "DZIENNIKSID"),
              !sessionId.isEmpty else {
            throw ApiError(tag: tag, code: .loginLibrusSynergiaNoSessionId, statusCode: response.statusCode, responseSnippet: response.text)
        }

        session.synergiaSessionId = sessionId
        session.synergiaSessionIdExpiryTime = response.dateHeaderUnix + 45 * 60
        session.satisfiedMethods.insert(.librusSynergia)
    }
}
