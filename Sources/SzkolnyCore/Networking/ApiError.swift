// szkolny-ios/Sources/SzkolnyCore/Networking/ApiError.swift

import Foundation

public enum ApiErrorCode: Int, Error, Sendable {
    case requestFailure = 1
    case noInternet = 2
    case timeout = 3
    case responseEmpty = 4
    case invalidLoginMode = 10
    case loginDataMissing = 11
    case profileMissing = 12
    case loginMethodNotSatisfied = 13
    case fileDownload = 14
    case notImplemented = 15

    // Librus Portal
    case librusPortalAccessDenied = 2101
    case librusPortalApiDisabled = 2102
    case librusPortalSynergiaDisconnected = 2103
    case librusPortalSynergiaNotFound = 2104
    case librusPortalMaintenance = 2105
    case librusPortalOther = 2106
    case loginLibrusPortalInvalidLogin = 2110
    case loginLibrusPortalNotActivated = 2111
    case loginLibrusPortalCsrfMissing = 2112
    case loginLibrusPortalCsrfExpired = 2113
    case loginLibrusPortalCodeExpired = 2114
    case loginLibrusPortalCodeRevoked = 2115
    case loginLibrusPortalNoCode = 2116
    case loginLibrusPortalNoRefresh = 2117
    case loginLibrusPortalRefreshInvalid = 2118
    case loginLibrusPortalRefreshRevoked = 2119
    case loginLibrusPortalInvalidClientId = 2120
    case loginLibrusPortalSynergiaTokenMissing = 2121
    case loginLibrusPortalActionError = 2122
    case loginLibrusPortalCaptchaRequired = 2123
    case loginLibrusPortalOther = 2124

    // Librus API 2.0
    case librusApiTokenExpired = 2201
    case librusApiAccessDenied = 2202
    case librusApiInsufficientScopes = 2203
    case librusApiResourceNotFound = 2204
    case librusApiDataNotFound = 2205
    case librusApiTimetableNotPublic = 2206
    case librusApiResourceAccessDenied = 2207
    case librusApiLuckyNumberNotActive = 2208
    case librusApiNotesNotActive = 2209
    case librusApiInvalidRequestParams = 2210
    case librusApiIncorrectEndpoint = 2211
    case librusApiNoticeboardProblem = 2212
    case librusApiDeviceRegistered = 2213
    case librusApiMaintenance = 2214
    case librusApiOther = 2215
    case loginLibrusApiInvalidLogin = 2220
    case loginLibrusApiCaptchaNeeded = 2221
    case loginLibrusApiRegAcceptNeeded = 2222
    case loginLibrusApiPasswordChangeRequired = 2223
    case loginLibrusApiOther = 2224

    // Librus Synergia HTML
    case librusSynergiaAccessDenied = 2301
    case librusSynergiaMaintenance = 2302
    case librusSynergiaOther = 2303
    case loginLibrusSynergiaNoToken = 2310
    case loginLibrusSynergiaNoSessionId = 2311
    case loginLibrusSynergiaTokenInvalid = 2312

    // Librus Messages XML
    case librusMessagesAccessDenied = 2401
    case librusMessagesNotFound = 2402
    case librusMessagesMaintenance = 2403
    case librusMessagesError = 2404
    case librusMessagesAttachmentNotFound = 2405
    case librusMessagesOther = 2406
    case loginLibrusMessagesInvalidLogin = 2410
    case loginLibrusMessagesNoSessionId = 2411

    public var localizedDescriptionPL: String {
        switch self {
        case .noInternet: return "Brak połączenia z internetem."
        case .timeout: return "Upłynął limit czasu połączenia z serwerem Librus."
        case .requestFailure: return "Nie udało się połączyć z serwerem."
        case .responseEmpty: return "Serwer zwrócił pustą odpowiedź."
        case .invalidLoginMode: return "Nieobsługiwany tryb logowania."
        case .loginDataMissing: return "Brak zapisanych danych logowania. Zaloguj się ponownie."
        case .profileMissing: return "Nie wybrano profilu ucznia."
        case .loginMethodNotSatisfied: return "Wymagana wcześniejsza metoda logowania nie powiodła się."
        case .fileDownload: return "Nie udało się pobrać załącznika."
        case .notImplemented: return "Funkcja nie jest dostępna dla tego typu."

        case .librusPortalAccessDenied: return "Odmowa dostępu do Portalu Librus."
        case .librusPortalApiDisabled: return "API Portalu Librus jest tymczasowo wyłączone."
        case .librusPortalSynergiaDisconnected: return "Konto Synergia w Portalu Librus wymaga ponownego połączenia na stronie portal.librus.pl."
        case .librusPortalSynergiaNotFound: return "Nie znaleziono powiązanego konta Synergia w Portalu Librus."
        case .librusPortalMaintenance, .librusApiMaintenance, .librusSynergiaMaintenance, .librusMessagesMaintenance:
            return "Trwa przerwa techniczna po stronie serwera Librus."
        case .librusPortalOther: return "Nieznany błąd Portalu Librus."
        case .loginLibrusPortalInvalidLogin, .loginLibrusApiInvalidLogin, .loginLibrusMessagesInvalidLogin:
            return "Nieprawidłowy login lub hasło."
        case .loginLibrusPortalNotActivated: return "Konto Librus nie zostało aktywowane."
        case .loginLibrusPortalCsrfMissing, .loginLibrusPortalCsrfExpired, .loginLibrusPortalCodeExpired, .loginLibrusPortalCodeRevoked, .loginLibrusPortalNoCode, .loginLibrusPortalNoRefresh, .loginLibrusPortalRefreshInvalid, .loginLibrusPortalRefreshRevoked:
            return "Sesja logowania do Portalu Librus wygasła. Spróbuj ponownie."
        case .loginLibrusPortalInvalidClientId: return "Nieprawidłowy identyfikator klienta Portalu Librus."
        case .loginLibrusPortalSynergiaTokenMissing: return "Portal Librus nie zwrócił tokenu dostępu dla konta Synergia."
        case .loginLibrusPortalActionError, .loginLibrusPortalOther: return "Błąd podczas autoryzacji w Portalu Librus."
        case .loginLibrusPortalCaptchaRequired, .loginLibrusApiCaptchaNeeded:
            return "Librus wymaga weryfikacji reCAPTCHA."

        case .librusApiTokenExpired, .librusApiAccessDenied: return "Sesja Librus API wygasła lub odmówiono dostępu."
        case .librusApiInsufficientScopes: return "Niewystarczające uprawnienia tokenu Librus API."
        case .librusApiResourceNotFound, .librusApiDataNotFound: return "Nie znaleziono żądanych danych w Librus."
        case .librusApiTimetableNotPublic: return "Plan lekcji nie jest udostępniony dla tego konta."
        case .librusApiResourceAccessDenied: return "Brak dostępu do wybranego zasobu Librus."
        case .librusApiLuckyNumberNotActive: return "Szczęśliwy numerek jest nieaktywny w Twojej szkole."
        case .librusApiNotesNotActive: return "Moduł uwag jest nieaktywny w Twojej szkole."
        case .librusApiInvalidRequestParams, .librusApiIncorrectEndpoint, .librusApiNoticeboardProblem, .librusApiOther:
            return "Błąd odpowiedzi z Librus API."
        case .librusApiDeviceRegistered: return "Urządzenie zostało już zarejestrowane."
        case .loginLibrusApiRegAcceptNeeded: return "Wymagana akceptacja regulaminu na stronie Synergia."
        case .loginLibrusApiPasswordChangeRequired: return "Librus wymaga zmiany hasła na stronie internetowej."
        case .loginLibrusApiOther: return "Błąd logowania do Librus API."

        case .librusSynergiaAccessDenied: return "Sesja Synergia wygasła lub odmówiono dostępu."
        case .librusSynergiaOther: return "Błąd przetwarzania strony Synergia."
        case .loginLibrusSynergiaNoToken, .loginLibrusSynergiaNoSessionId, .loginLibrusSynergiaTokenInvalid:
            return "Nie udało się utworzyć sesji Synergia."

        case .librusMessagesAccessDenied: return "Brak dostępu do modułu Wiadomości."
        case .librusMessagesNotFound: return "Nie znaleziono wiadomości."
        case .librusMessagesError, .librusMessagesOther: return "Błąd modułu Wiadomości Librus."
        case .librusMessagesAttachmentNotFound: return "Załącznik nie istnieje lub wygasł."
        case .loginLibrusMessagesNoSessionId: return "Nie udało się utworzyć sesji Wiadomości."
        }
    }
}

public struct ApiError: Error, LocalizedError, Sendable {
    public let tag: String
    public let code: ApiErrorCode
    public let statusCode: Int?
    public let responseSnippet: String?
    public let underlyingDescription: String?

    public init(
        tag: String,
        code: ApiErrorCode,
        statusCode: Int? = nil,
        responseSnippet: String? = nil,
        underlyingDescription: String? = nil
    ) {
        self.tag = tag
        self.code = code
        self.statusCode = statusCode
        self.responseSnippet = responseSnippet.map { String($0.prefix(600)) }
        self.underlyingDescription = underlyingDescription
    }

    public var errorDescription: String? {
        if let statusCode {
            return "[\(tag)] \(code.localizedDescriptionPL) (HTTP \(statusCode))"
        }
        return "[\(tag)] \(code.localizedDescriptionPL)"
    }
}
