// szkolny-ios/Sources/SzkolnyCore/Librus/LibrusConstants.swift

import Foundation

public enum LibrusConstants {
    public static let systemUserAgent = "Dalvik/2.1.0 (Linux; U; Android 13)"
    public static let librusUserAgent = "\(systemUserAgent)LibrusMobileApp"
    public static let synergiaUserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Gecko/20100101 Firefox/62.0"

    // Portal OAuth & API
    public static let portalClientID = "VaItV6oRutdo8fnjJwysnTjVlvaswf52ZqmXsJGP"
    public static let portalRedirectURL = "app://librus"
    public static let portalAuthorizeURL = "https://portal.librus.pl/konto-librus/redirect/dru"
    public static let portalLoginURL = "https://portal.librus.pl/konto-librus/login/action"
    public static let portalTokenURL = "https://portal.librus.pl/oauth2/access_token"
    public static let portalRequestedWithHeader = "pl.librus.synergiaDru2"
    public static let portalAPIURL = "https://portal.librus.pl/api"
    public static let portalAccountsPath = "/v3/SynergiaAccounts"
    public static let portalAccountFreshPath = "/v3/SynergiaAccounts/fresh/"

    // Librus API 2.0
    public static let apiBaseURL = "https://api.librus.pl/2.0"
    public static let apiTokenURL = "https://api.librus.pl/OAuth/Token"
    public static let apiTokenJstURL = "https://api.librus.pl/OAuth/TokenJST"
    public static let apiBasicAuthorization = "Mjg6ODRmZGQzYTg3YjAzZDNlYTZmZmU3NzdiNThiMzMyYjE="
    public static let apiJstSecret = "18b7c1ee08216f636a1b1a2440e68398"
    public static let apiJstClientID = "59"

    // Synergia Web
    public static let synergiaBaseURL = "https://synergia.librus.pl"
    public static let synergiaTokenLoginURLTemplate = "https://synergia.librus.pl/loguj/token/TOKEN/przenies"
    public static let synergiaHomeworkAttachmentURL = "https://synergia.librus.pl/homework/downloadFile"
    public static let synergiaMessagesAttachmentURL = "https://synergia.librus.pl/wiadomosci/pobierz_zalacznik"

    // Messages XML & Sandbox
    public static let messagesBaseURL = "https://wiadomosci.librus.pl/module"
    public static let messagesLoginURL = "https://synergia.librus.pl/wiadomosci2"
    public static let sandboxBaseURL = "https://sandbox.librus.pl/index.php?action="

    // Time constants (in seconds)
    public static let hourSeconds: Int64 = 3600
    public static let daySeconds: Int64 = 86_400
    public static let weekSeconds: Int64 = 7 * 86_400
    public static let monthSeconds: Int64 = 30 * 86_400

    /// 31-color table matching `DataLibrus.getColor(id:)` in `szkolny-android`.
    public static func colorHex(for id: Int?) -> Int {
        switch id {
        case 1: return 0xFFF0E68C
        case 2: return 0xFF87CEFA
        case 3: return 0xFFB0C4DE
        case 4: return 0xFFF0F8FF
        case 5: return 0xFFF0FFFF
        case 6: return 0xFFF5F5DC
        case 7: return 0xFFFFEBCD
        case 8: return 0xFFFFF8DC
        case 9: return 0xFFA9A9A9
        case 10: return 0xFFBDB76B
        case 11: return 0xFF8FBC8F
        case 12: return 0xFFDCDCDC
        case 13: return 0xFFDAA520
        case 14: return 0xFFE6E6FA
        case 15: return 0xFFFFA07A
        case 16: return 0xFF32CD32
        case 17: return 0xFF66CDAA
        case 18: return 0xFF66CDAA
        case 19: return 0xFFC0C0C0
        case 20: return 0xFFD2B48C
        case 21: return 0xFF3333FF
        case 22: return 0xFF7B68EE
        case 23: return 0xFFBA55D3
        case 24: return 0xFFFFB6C1
        case 25: return 0xFFFF1493
        case 26: return 0xFFDC143C
        case 27: return 0xFFFF0000
        case 28: return 0xFFFF8C00
        case 29: return 0xFFFFD700
        case 30: return 0xFFADFF2F
        case 31: return 0xFF7CFC00
        default: return 0xFF2196F3
        }
    }
}

public enum LibrusEndpointID: Int, CaseIterable, Comparable, Hashable, Sendable {
    case apiMe = 1001
    case apiSchools = 1002
    case apiClasses = 1003
    case apiVirtualClasses = 1004
    case apiUnits = 1005
    case apiUsers = 1006
    case apiSubjects = 1007
    case apiClassrooms = 1008
    case apiLessons = 1009
    case apiTimetables = 1015
    case apiSubstitutions = 1016
    case apiNormalGradeCategories = 1021
    case apiPointGradeCategories = 1022
    case apiDescriptiveGradeCategories = 1023
    case apiTextGradeCategories = 1024
    case apiDescriptiveTextGradeCategories = 1025
    case apiBehaviourGradeCategories = 1026
    case apiBehaviourGradeComments = 1027
    case apiNormalGradeComments = 1030
    case apiNormalGrades = 1031
    case apiPointGrades = 1032
    case apiDescriptiveGrades = 1033
    case apiTextGrades = 1034
    case apiDescriptiveTextGrades = 1035
    case apiBehaviourGrades = 1036
    case apiEventTypes = 1040
    case apiEvents = 1041
    case apiHomework = 1050
    case apiLuckyNumber = 1060
    case apiNoticeTypes = 1070
    case apiNotices = 1071
    case apiAttendanceTypes = 1080
    case apiAttendances = 1081
    case apiAnnouncements = 1090
    case apiPtMeetings = 1100
    case apiTeacherFreeDayTypes = 1109
    case apiTeacherFreeDays = 1110
    case apiSchoolFreeDays = 1120
    case apiClassFreeDays = 1130

    case synergiaInfo = 2010
    case synergiaGrades = 2020
    case synergiaHomework = 2030
    case synergiaMessagesReceived = 2040
    case synergiaMessagesSent = 2050

    case messagesReceived = 3010
    case messagesSent = 3020
    case messagesTrash = 3030

    public static func < (lhs: LibrusEndpointID, rhs: LibrusEndpointID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var progressTitlePL: String {
        switch self {
        case .apiMe, .synergiaInfo: return "Pobieranie danych ucznia..."
        case .apiSchools: return "Pobieranie danych szkoły..."
        case .apiClasses: return "Pobieranie danych klasy..."
        case .apiVirtualClasses: return "Pobieranie grup..."
        case .apiUnits: return "Pobieranie konfiguracji jednostki..."
        case .apiUsers: return "Pobieranie listy nauczycieli..."
        case .apiSubjects: return "Pobieranie listy przedmiotów..."
        case .apiClassrooms: return "Pobieranie listy sal..."
        case .apiLessons: return "Pobieranie siatki lekcji..."
        case .apiTimetables, .apiSubstitutions: return "Pobieranie planu lekcji..."
        case .apiNormalGradeCategories, .apiPointGradeCategories, .apiDescriptiveGradeCategories,
             .apiTextGradeCategories, .apiDescriptiveTextGradeCategories, .apiBehaviourGradeCategories:
            return "Pobieranie kategorii ocen..."
        case .apiNormalGradeComments, .apiBehaviourGradeComments:
            return "Pobieranie komentarzy ocen..."
        case .apiNormalGrades, .apiPointGrades, .apiDescriptiveGrades,
             .apiTextGrades, .apiDescriptiveTextGrades, .apiBehaviourGrades, .synergiaGrades:
            return "Pobieranie ocen..."
        case .apiEventTypes: return "Pobieranie typów wydarzeń..."
        case .apiEvents: return "Pobieranie terminarza..."
        case .apiHomework, .synergiaHomework: return "Pobieranie zadań domowych..."
        case .apiLuckyNumber: return "Pobieranie szczęśliwego numerka..."
        case .apiNoticeTypes: return "Pobieranie typów uwag..."
        case .apiNotices: return "Pobieranie uwag..."
        case .apiAttendanceTypes: return "Pobieranie typów frekwencji..."
        case .apiAttendances: return "Pobieranie frekwencji..."
        case .apiAnnouncements: return "Pobieranie ogłoszeń..."
        case .apiPtMeetings: return "Pobieranie zebrań..."
        case .apiTeacherFreeDayTypes, .apiTeacherFreeDays, .apiSchoolFreeDays, .apiClassFreeDays:
            return "Pobieranie dni wolnych..."
        case .synergiaMessagesReceived, .messagesReceived:
            return "Pobieranie odebranych wiadomości..."
        case .synergiaMessagesSent, .messagesSent:
            return "Pobieranie wysłanych wiadomości..."
        case .messagesTrash:
            return "Pobieranie kosza wiadomości..."
        }
    }
}

public struct LibrusFeatureEndpoint: Sendable {
    public let endpointId: LibrusEndpointID
    public let loginMethod: LoginMethod

    public init(_ endpointId: LibrusEndpointID, _ loginMethod: LoginMethod) {
        self.endpointId = endpointId
        self.loginMethod = loginMethod
    }
}

public struct LibrusFeatureDefinition: Sendable {
    public let featureType: FeatureType
    public let priority: Int
    public let endpoints: [LibrusFeatureEndpoint]
    public let requiresLuckyNumberMissing: Bool

    public var requiredLoginMethods: Set<LoginMethod> {
        Set(endpoints.map(\.loginMethod))
    }

    public init(
        featureType: FeatureType,
        priority: Int = 0,
        endpoints: [LibrusFeatureEndpoint],
        requiresLuckyNumberMissing: Bool = false
    ) {
        self.featureType = featureType
        self.priority = priority
        self.endpoints = endpoints
        self.requiresLuckyNumberMissing = requiresLuckyNumberMissing
    }
}

public enum LibrusFeatureMap {
    public static let features: [LibrusFeatureDefinition] = [
        LibrusFeatureDefinition(
            featureType: .alwaysNeeded,
            endpoints: [LibrusFeatureEndpoint(.apiLessons, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .timetable,
            endpoints: [
                LibrusFeatureEndpoint(.apiTimetables, .librusApi),
                LibrusFeatureEndpoint(.apiSubstitutions, .librusApi)
            ]
        ),
        LibrusFeatureDefinition(
            featureType: .agenda,
            endpoints: [
                LibrusFeatureEndpoint(.apiEvents, .librusApi),
                LibrusFeatureEndpoint(.apiEventTypes, .librusApi),
                LibrusFeatureEndpoint(.apiPtMeetings, .librusApi),
                LibrusFeatureEndpoint(.apiTeacherFreeDayTypes, .librusApi),
                LibrusFeatureEndpoint(.apiTeacherFreeDays, .librusApi),
                LibrusFeatureEndpoint(.apiSchoolFreeDays, .librusApi),
                LibrusFeatureEndpoint(.apiClassFreeDays, .librusApi)
            ]
        ),
        LibrusFeatureDefinition(
            featureType: .grades,
            endpoints: [
                LibrusFeatureEndpoint(.apiNormalGradeCategories, .librusApi),
                LibrusFeatureEndpoint(.apiPointGradeCategories, .librusApi),
                LibrusFeatureEndpoint(.apiDescriptiveGradeCategories, .librusApi),
                LibrusFeatureEndpoint(.apiDescriptiveTextGradeCategories, .librusApi),
                LibrusFeatureEndpoint(.apiBehaviourGradeCategories, .librusApi),
                LibrusFeatureEndpoint(.apiNormalGradeComments, .librusApi),
                LibrusFeatureEndpoint(.apiBehaviourGradeComments, .librusApi),
                LibrusFeatureEndpoint(.apiNormalGrades, .librusApi),
                LibrusFeatureEndpoint(.apiPointGrades, .librusApi),
                LibrusFeatureEndpoint(.apiDescriptiveGrades, .librusApi),
                LibrusFeatureEndpoint(.apiTextGrades, .librusApi),
                LibrusFeatureEndpoint(.apiDescriptiveTextGrades, .librusApi),
                LibrusFeatureEndpoint(.apiBehaviourGrades, .librusApi)
            ]
        ),
        LibrusFeatureDefinition(
            featureType: .behaviour,
            endpoints: [LibrusFeatureEndpoint(.apiNotices, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .attendance,
            endpoints: [
                LibrusFeatureEndpoint(.apiAttendanceTypes, .librusApi),
                LibrusFeatureEndpoint(.apiAttendances, .librusApi)
            ]
        ),
        LibrusFeatureDefinition(
            featureType: .announcements,
            endpoints: [LibrusFeatureEndpoint(.apiAnnouncements, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .studentInfo,
            priority: 0,
            endpoints: [LibrusFeatureEndpoint(.apiMe, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .schoolInfo,
            endpoints: [
                LibrusFeatureEndpoint(.apiSchools, .librusApi),
                LibrusFeatureEndpoint(.apiUnits, .librusApi)
            ]
        ),
        LibrusFeatureDefinition(
            featureType: .classInfo,
            endpoints: [LibrusFeatureEndpoint(.apiClasses, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .teamInfo,
            endpoints: [LibrusFeatureEndpoint(.apiVirtualClasses, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .luckyNumber,
            endpoints: [LibrusFeatureEndpoint(.apiLuckyNumber, .librusApi)],
            requiresLuckyNumberMissing: true
        ),
        LibrusFeatureDefinition(
            featureType: .teachers,
            endpoints: [LibrusFeatureEndpoint(.apiUsers, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .subjects,
            endpoints: [LibrusFeatureEndpoint(.apiSubjects, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .classrooms,
            endpoints: [LibrusFeatureEndpoint(.apiClassrooms, .librusApi)]
        ),
        LibrusFeatureDefinition(
            featureType: .studentInfo,
            priority: 1,
            endpoints: [LibrusFeatureEndpoint(.synergiaInfo, .librusSynergia)]
        ),
        LibrusFeatureDefinition(
            featureType: .studentNumber,
            endpoints: [LibrusFeatureEndpoint(.synergiaInfo, .librusSynergia)]
        ),
        LibrusFeatureDefinition(
            featureType: .homework,
            endpoints: [LibrusFeatureEndpoint(.synergiaHomework, .librusSynergia)]
        ),
        LibrusFeatureDefinition(
            featureType: .messagesInbox,
            endpoints: [LibrusFeatureEndpoint(.messagesReceived, .librusMessages)]
        ),
        LibrusFeatureDefinition(
            featureType: .messagesSent,
            endpoints: [LibrusFeatureEndpoint(.messagesSent, .librusMessages)]
        )
    ]
}
