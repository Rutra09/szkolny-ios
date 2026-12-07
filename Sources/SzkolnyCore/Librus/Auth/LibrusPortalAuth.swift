// szkolny-ios/Sources/SzkolnyCore/Librus/Auth/LibrusPortalAuth.swift

import Foundation
import SwiftSoup

public enum LibrusPortalAuth {
    private static let tag = "LoginLibrusPortal"

    public static func authenticate(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        challengeHandler: (@Sendable (UserActionChallenge) async throws -> String?)? = nil
    ) async throws {
        guard session.loginStore.mode == .librusEmail else {
            throw ApiError(tag: tag, code: .invalidLoginMode)
        }
        guard let email = session.portalEmail, !email.isEmpty,
              let password = session.portalPassword, !password.isEmpty else {
            throw ApiError(tag: tag, code: .loginDataMissing)
        }

        if session.isPortalLoginValid {
            session.satisfiedMethods.insert(.librusPortal)
            return
        }

        await http.cookies.clear(host: "portal.librus.pl")

        if let refreshToken = session.portalRefreshToken, !refreshToken.isEmpty {
            try await exchangeToken(
                session: session,
                http: http,
                code: nil,
                refreshToken: refreshToken
            )
            session.satisfiedMethods.insert(.librusPortal)
            return
        }

        try await authorizeLoop(
            session: session,
            http: http,
            email: email,
            password: password,
            challengeHandler: challengeHandler
        )
        session.satisfiedMethods.insert(.librusPortal)
    }

    private static func authorizeLoop(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        email: String,
        password: String,
        challengeHandler: (@Sendable (UserActionChallenge) async throws -> String?)?
    ) async throws {
        var currentURL = LibrusConstants.portalAuthorizeURL
        var referer: String?
        var loginPerformed = false

        for _ in 0..<12 {
            guard let url = URL(string: currentURL) else {
                throw ApiError(tag: tag, code: .requestFailure)
            }
            var headers: [String: String] = [
                "User-Agent": LibrusConstants.librusUserAgent,
                "X-Requested-With": LibrusConstants.portalRequestedWithHeader
            ]
            if let referer {
                headers["Referer"] = referer
            }

            let response = try await http.send(HTTPRequest(
                url: url,
                method: .get,
                headers: headers,
                followRedirects: false
            ))

            if let location = response.location, !location.isEmpty {
                if let code = extractRedirectAuthCode(from: location) {
                    try await exchangeToken(session: session, http: http, code: code, refreshToken: nil)
                    return
                }
                if location.contains("rejected_client") {
                    throw ApiError(
                        tag: tag,
                        code: .loginLibrusPortalInvalidClientId,
                        statusCode: response.statusCode,
                        responseSnippet: "Location: \(location)\n\(response.text)"
                    )
                }
                referer = currentURL
                currentURL = URL(string: location, relativeTo: url)?.absoluteString ?? location
                continue
            }

            let html = response.text
            if html.isEmpty {
                throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode)
            }

            try checkPortalHTMLForErrors(
                html: html,
                response: response,
                requestURL: currentURL
            )

            // Check if reCAPTCHA is presented on the login page
            if containsCaptcha(in: html) {
                let hasFreshCode: Bool
                if let existing = session.recaptchaCode, !existing.isEmpty {
                    let ageMs = Int64(Date().timeIntervalSince1970 * 1000) - session.recaptchaTimeMillis
                    hasFreshCode = ageMs < 2 * 60 * 1000
                } else {
                    hasFreshCode = false
                }

                if !hasFreshCode {
                    guard let siteKey = extractRecaptchaSiteKey(from: html) else {
                        throw ApiError(tag: tag, code: .loginLibrusPortalActionError, statusCode: response.statusCode, responseSnippet: html)
                    }
                    guard let handler = challengeHandler,
                          let token = try await handler(.recaptcha(
                              siteKey: siteKey,
                              referer: currentURL,
                              userAgent: LibrusConstants.librusUserAgent
                          )),
                          !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw ApiError(tag: tag, code: .loginLibrusPortalCaptchaRequired, statusCode: response.statusCode, responseSnippet: html)
                    }
                    session.recaptchaCode = token
                    session.recaptchaTimeMillis = Int64(Date().timeIntervalSince1970 * 1000)
                }
            }

            if loginPerformed {
                throw ApiError(tag: tag, code: .loginLibrusPortalActionError, statusCode: response.statusCode, responseSnippet: html)
            }

            let formDetails = parseLoginForm(html: html)
            let postURLString = formDetails.actionURL ?? LibrusConstants.portalLoginURL
            guard let postURL = URL(string: postURLString, relativeTo: url)?.absoluteURL else {
                throw ApiError(tag: tag, code: .requestFailure)
            }

            var postHeaders: [String: String] = [
                "User-Agent": LibrusConstants.librusUserAgent,
                "X-Requested-With": LibrusConstants.portalRequestedWithHeader,
                "Referer": currentURL
            ]
            if let csrf = formDetails.csrfToken, !csrf.isEmpty {
                postHeaders["X-CSRF-TOKEN"] = csrf
            }

            var formPairs: [(String, String)] = [
                ("email", email),
                ("password", password)
            ]
            if let recaptchaCode = session.recaptchaCode, !recaptchaCode.isEmpty {
                let ageMs = Int64(Date().timeIntervalSince1970 * 1000) - session.recaptchaTimeMillis
                if ageMs < 2 * 60 * 1000 {
                    formPairs.append(("g-recaptcha-response", recaptchaCode))
                }
                session.recaptchaCode = nil
                session.recaptchaTimeMillis = 0
            }
            for (k, v) in formDetails.hiddenInputs {
                formPairs.append((k, v))
            }

            let loginResponse = try await http.send(HTTPRequest(
                url: postURL,
                method: .post,
                headers: postHeaders,
                body: .form(formPairs),
                followRedirects: false
            ))
            loginPerformed = true

            if let location = loginResponse.location {
                if location == "\(LibrusConstants.portalRedirectURL)?command=close" {
                    throw ApiError(tag: tag, code: .librusPortalMaintenance, statusCode: loginResponse.statusCode, responseSnippet: loginResponse.text)
                }
                referer = currentURL
                currentURL = URL(string: location, relativeTo: postURL)?.absoluteString ?? location
            } else {
                referer = currentURL
                currentURL = LibrusConstants.portalAuthorizeURL
            }
        }

        throw ApiError(tag: tag, code: .loginLibrusPortalActionError)
    }

    public static func extractRedirectAuthCode(from location: String) -> String? {
        guard location.hasPrefix(LibrusConstants.portalRedirectURL),
              let comps = URLComponents(string: location),
              let code = comps.queryItems?.first(where: { $0.name == "code" })?.value,
              !code.isEmpty else {
            return nil
        }
        return code
    }

    public static func containsCaptcha(in html: String) -> Bool {
        html.contains("robotem") || html.contains("g-recaptcha") || html.contains("captchaValidate")
    }

    public static func extractRecaptchaSiteKey(from html: String) -> String? {
        if let doc = try? SwiftSoup.parse(html),
           let el = try? doc.select("[data-sitekey]").first(),
           let key = try? el.attr("data-sitekey"), !key.isEmpty {
            return key
        }
        let pattern = #"data-sitekey="([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let range = Range(match.range(at: 1), in: html) else {
            return nil
        }
        return String(html[range])
    }

    public static func parseLoginForm(html: String) -> (actionURL: String?, csrfToken: String?, hiddenInputs: [(String, String)]) {
        var actionURL: String?
        var csrfToken: String?
        var hiddenInputs: [(String, String)] = []

        if let doc = try? SwiftSoup.parse(html) {
            if let csrfMeta = try? doc.select("meta[name=csrf-token]").first(),
               let content = try? csrfMeta.attr("content"), !content.isEmpty {
                csrfToken = content
            }
            if let forms = try? doc.select("form") {
                for form in forms {
                    let action = (try? form.attr("action")) ?? ""
                    let method = ((try? form.attr("method")) ?? "").lowercased()
                    if action.lowercased().contains("login") && method == "post" {
                        actionURL = action
                        break
                    }
                }
            }
            if let inputs = try? doc.select("input[type=hidden]") {
                for input in inputs {
                    if let name = try? input.attr("name"), !name.isEmpty,
                       let value = try? input.attr("value") {
                        hiddenInputs.append((name, value))
                    }
                }
            }
        }
        return (actionURL, csrfToken, hiddenInputs)
    }

    private static func checkPortalHTMLForErrors(html: String, response: HTTPResponse, requestURL: String) throws {
        if html.contains("librus_account_settings_main") {
            return
        }
        if html.contains("Sesja logowania wygasła") {
            throw ApiError(tag: tag, code: .loginLibrusPortalCsrfExpired, statusCode: response.statusCode, responseSnippet: html)
        }
        if html.contains("Upewnij się, że nie") || html.contains("Podany adres e-mail jest nieprawidłowy.") {
            throw ApiError(tag: tag, code: .loginLibrusPortalInvalidLogin, statusCode: response.statusCode, responseSnippet: html)
        }
    }

    private static func exchangeToken(
        session: LibrusSessionData,
        http: any HTTPClientProtocol,
        code: String?,
        refreshToken: String?
    ) async throws {
        guard let url = URL(string: LibrusConstants.portalTokenURL) else {
            throw ApiError(tag: tag, code: .requestFailure)
        }

        var params: [(String, String)] = [
            ("client_id", LibrusConstants.portalClientID)
        ]
        if let code {
            params.append(("grant_type", "authorization_code"))
            params.append(("code", code))
            params.append(("redirect_uri", LibrusConstants.portalRedirectURL))
        } else if let refreshToken {
            params.append(("grant_type", "refresh_token"))
            params.append(("refresh_token", refreshToken))
        }

        let response = try await http.send(HTTPRequest(
            url: url,
            method: .post,
            headers: ["User-Agent": LibrusConstants.librusUserAgent],
            body: .form(params)
        ))

        guard !response.data.isEmpty,
              let json = (try? JSONSerialization.jsonObject(with: response.data)) as? [String: Any] else {
            throw ApiError(tag: tag, code: .responseEmpty, statusCode: response.statusCode, responseSnippet: response.text)
        }

        if response.statusCode != 200,
           let errMsg = (json["hint"] as? String) ?? (json["error"] as? String) {
            throw ApiError(
                tag: tag,
                code: mapPortalTokenError(errMsg),
                statusCode: response.statusCode,
                responseSnippet: response.text
            )
        }

        guard let access = json["access_token"] as? String,
              let refresh = json["refresh_token"] as? String else {
            throw ApiError(tag: tag, code: .loginLibrusPortalOther, statusCode: response.statusCode, responseSnippet: response.text)
        }
        let expiresIn = (json["expires_in"] as? Int64) ?? Int64((json["expires_in"] as? Int) ?? 86_400)

        session.portalAccessToken = access
        session.portalRefreshToken = refresh
        session.portalTokenExpiryTime = response.dateHeaderUnix + expiresIn
    }

    private static func mapPortalTokenError(_ message: String) -> ApiErrorCode {
        switch message {
        case "Authorization code has expired": return .loginLibrusPortalCodeExpired
        case "Authorization code has been revoked": return .loginLibrusPortalCodeRevoked
        case "Cannot decrypt the refresh token": return .loginLibrusPortalRefreshInvalid
        case "Token has been revoked": return .loginLibrusPortalRefreshRevoked
        case "Check the `code` parameter": return .loginLibrusPortalNoCode
        case "Check the `refresh_token` parameter": return .loginLibrusPortalNoRefresh
        case "Check the `client_id` parameter", "invalid_client": return .loginLibrusPortalInvalidClientId
        default: return .loginLibrusPortalOther
        }
    }
}

public enum SynergiaTokenExtractor {
    private static let tag = "SynergiaTokenExtractor"

    public static func extractToken(
        session: LibrusSessionData,
        http: any HTTPClientProtocol
    ) async throws {
        guard session.loginStore.mode == .librusEmail else {
            throw ApiError(tag: tag, code: .invalidLoginMode)
        }
        guard session.profile != nil else {
            throw ApiError(tag: tag, code: .profileMissing)
        }

        if session.isApiLoginValid {
            return
        }

        guard let accountLogin = session.apiLogin, !accountLogin.isEmpty,
              let portalToken = session.portalAccessToken, !portalToken.isEmpty else {
            throw ApiError(tag: tag, code: .loginDataMissing)
        }

        let client = LibrusPortalClient(http: http)
        let (_, json, response) = try await client.portalGet(
            tag: tag,
            path: LibrusConstants.portalAccountFreshPath + accountLogin,
            accessToken: portalToken
        )

        guard (json["id"] as? Int) != nil || (json["id"] as? Int64) != nil,
              let accessToken = json["accessToken"] as? String, !accessToken.isEmpty else {
            throw ApiError(
                tag: tag,
                code: .loginLibrusPortalSynergiaTokenMissing,
                statusCode: response.statusCode,
                responseSnippet: response.text
            )
        }

        session.apiAccessToken = accessToken
        session.apiTokenExpiryTime = response.dateHeaderUnix + 6 * 3600
    }
}
