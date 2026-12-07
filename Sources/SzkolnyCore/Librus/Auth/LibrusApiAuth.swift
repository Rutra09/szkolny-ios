// szkolny-ios/Sources/SzkolnyCore/Librus/Auth/LibrusApiAuth.swift

import Foundation

public enum LibrusApiAuth {
    private static let tag = "LoginLibrusApi"

    public static func authenticate(
        session: LibrusSessionData,
        http: any HTTPClientProtocol
    ) async throws {
        if session.loginStore.mode == .librusEmail && session.profile == nil {
            throw ApiError(tag: tag, code: .profileMissing)
        }

        if session.isApiLoginValid {
            session.satisfiedMethods.insert(.librusApi)
            return
        }

        switch session.loginStore.mode {
        case .librusEmail:
            guard session.satisfiedMethods.contains(.librusPortal) else {
                throw ApiError(tag: tag, code: .loginMethodNotSatisfied)
            }
            try await SynergiaTokenExtractor.extractToken(session: session, http: http)

        case .librusSynergia:
            if let refreshToken = session.apiRefreshToken, !refreshToken.isEmpty {
                try await synergiaRefreshToken(session: session, http: http, refreshToken: refreshToken)
            } else if let login = session.apiLogin, !login.isEmpty,
                      let password = session.apiPassword, !password.isEmpty {
                try await synergiaGetToken(session: session, http: http, login: login, password: password)
            } else {
                throw ApiError(tag: tag, code: .loginDataMissing)
            }

        case .librusJst:
            if let refreshToken = session.apiRefreshToken, !refreshToken.isEmpty {
                try await jstRefreshToken(session: session, http: http, refreshToken: refreshToken)
            } else if let code = session.apiCode, !code.isEmpty,
                      let pin = session.apiPin, !pin.isEmpty {
                try await jstGetToken(session: session, http: http, code: code, pin: pin)
            } else {
                throw ApiError(tag: tag, code: .loginDataMissing)
            }
        }

        session.satisfiedMethods.insert(.librusApi)
    }

    private static func synergiaGetToken(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        login: String,
        password: String
    ) async throws {
        guard let url = URL(string: LibrusConstants.apiTokenURL) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        let params: [(String, String)] = [
            ("grant_type", "password"),
            ("username", login),
            ("password", password),
            ("librus_long_term_token", "1"),
            ("librus_rules_accepted", "1")
        ]
        try await performTokenRequest(
            session: session,
            http: http,
            url: url,
            headers: [
                "User-Agent": LibrusConstants.librusUserAgent,
                "Authorization": "Basic \(LibrusConstants.apiBasicAuthorization)"
            ],
            params: params
        )
    }

    private static func synergiaRefreshToken(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        refreshToken: String
    ) async throws {
        guard let url = URL(string: LibrusConstants.apiTokenURL) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        let params: [(String, String)] = [
            ("grant_type", "refresh_token"),
            ("refresh_token", refreshToken),
            ("librus_long_term_token", "1"),
            ("librus_rules_accepted", "1")
        ]
        try await performTokenRequest(
            session: session,
            http: http,
            url: url,
            headers: [
                "User-Agent": LibrusConstants.librusUserAgent,
                "Authorization": "Basic \(LibrusConstants.apiBasicAuthorization)"
            ],
            params: params
        )
    }

    private static func jstGetToken(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        code: String,
        pin: String
    ) async throws {
        guard let url = URL(string: LibrusConstants.apiTokenJstURL) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        let params: [(String, String)] = [
            ("grant_type", "implicit_grant"),
            ("client_id", LibrusConstants.apiJstClientID),
            ("secret", LibrusConstants.apiJstSecret),
            ("code", code),
            ("pin", pin),
            ("librus_rules_accepted", "1"),
            ("librus_mobile_rules_accepted", "1"),
            ("librus_long_term_token", "1")
        ]
        try await performTokenRequest(
            session: session,
            http: http,
            url: url,
            headers: ["User-Agent": LibrusConstants.librusUserAgent],
            params: params
        )
    }

    private static func jstRefreshToken(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        refreshToken: String
    ) async throws {
        guard let url = URL(string: LibrusConstants.apiTokenJstURL) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }
        let params: [(String, String)] = [
            ("grant_type", "refresh_token"),
            ("client_id", LibrusConstants.apiJstClientID),
            ("refresh_token", refreshToken),
            ("librus_long_term_token", "1"),
            ("mobile_app_accept_rules", "1"),
            ("synergy_accept_rules", "1")
        ]
        try await performTokenRequest(
            session: session,
            http: http,
            url: url,
            headers: ["User-Agent": LibrusConstants.librusUserAgent],
            params: params
        )
    }

    private static func performTokenRequest(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        url: URL,
        headers: [String: String],
        params: [(String, String)]
    ) async throws {
        let response = try await http.send(HTTPRequest(
            url: url,
            method: .post,
            headers: headers,
            body: .form(params)
        ))

        if response.statusCode == 503 {
            throw ApiError(tag: tag, code: .librusApiMaintenance, statusCode: response.statusCode, responseSnippet: response.text)
        }

        guard !response.data.isEmpty,
              let json = (try? JSONSerialization.jsonObject(with: response.data)) as? [String: Any] else {
            throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode, responseSnippet: response.text)
        }

        if response.statusCode != 200, let errorKey = json["error"] as? String {
            throw ApiError(
                tag: tag,
                code: mapApiTokenError(errorKey),
                statusCode: response.statusCode,
                responseSnippet: response.text
            )
        }

        guard let access = json["access_token"] as? String, !access.isEmpty else {
            throw ApiError(tag: tag, code: .loginLibrusApiOther, statusCode: response.statusCode, responseSnippet: response.text)
        }
        let refresh = json["refresh_token"] as? String
        let expiresIn = (json["expires_in"] as? Int64) ?? Int64((json["expires_in"] as? Int) ?? 86_400)

        session.apiAccessToken = access
        if let refresh, !refresh.isEmpty {
            session.apiRefreshToken = refresh
        }
        session.apiTokenExpiryTime = response.dateHeaderUnix + expiresIn
    }

    private static func mapApiTokenError(_ error: String) -> ApiErrorCode {
        switch error {
        case "librus_captcha_needed": return .loginLibrusApiCaptchaNeeded
        case "librus_reg_accept_needed": return .loginLibrusApiRegAcceptNeeded
        case "librus_password_change_required": return .loginLibrusApiPasswordChangeRequired
        case "invalid_grant": return .loginLibrusApiInvalidLogin
        default: return .loginLibrusApiOther
        }
    }
}
