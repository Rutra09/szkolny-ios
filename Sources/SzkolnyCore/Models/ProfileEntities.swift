// szkolny-ios/Sources/SzkolnyCore/Models/ProfileEntities.swift

import Foundation
import GRDB

public struct LoginStoreRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "loginStores"

    public var id: Int
    public var type: LoginType
    public var mode: LoginMode
    public var metadataJson: String

    public init(
        id: Int,
        type: LoginType = .librus,
        mode: LoginMode,
        metadataJson: String = "{}"
    ) {
        self.id = id
        self.type = type
        self.mode = mode
        self.metadataJson = metadataJson
    }

    public func metadataDictionary() -> [String: String] {
        guard let data = metadataJson.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return dict
    }

    public mutating func setMetadata(_ value: String?, forKey key: String) {
        var dict = metadataDictionary()
        dict[key] = value
        if let data = try? JSONEncoder().encode(dict),
           let str = String(data: data, encoding: .utf8) {
            metadataJson = str
        }
    }
}

public struct ProfileRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "profiles"

    public var id: Int
    public var loginStoreId: Int
    public var loginStoreType: LoginType
    public var name: String
    public var subname: String?
    public var studentNameLong: String
    public var studentNameShort: String
    public var accountName: String?
    public var empty: Bool
    public var archived: Bool
    public var syncEnabled: Bool
    public var userCode: String
    public var studentNumber: Int
    public var studentClassName: String?
    public var studentSchoolYearStart: Int
    public var dateSemester1Start: Int
    public var dateSemester2Start: Int
    public var dateYearEnd: Int
    public var lastReceiversSync: Int64
    public var studentDataJson: String

    public init(
        id: Int,
        loginStoreId: Int,
        loginStoreType: LoginType = .librus,
        name: String,
        subname: String? = nil,
        studentNameLong: String,
        studentNameShort: String,
        accountName: String? = nil,
        empty: Bool = true,
        archived: Bool = false,
        syncEnabled: Bool = true,
        userCode: String = "",
        studentNumber: Int = -1,
        studentClassName: String? = nil,
        studentSchoolYearStart: Int = ProfileRecord.defaultSchoolYearStart(),
        dateSemester1Start: Int? = nil,
        dateSemester2Start: Int? = nil,
        dateYearEnd: Int? = nil,
        lastReceiversSync: Int64 = 0,
        studentDataJson: String = "{}"
    ) {
        let startYear = studentSchoolYearStart
        self.id = id
        self.loginStoreId = loginStoreId
        self.loginStoreType = loginStoreType
        self.name = name
        self.subname = subname
        self.studentNameLong = studentNameLong
        self.studentNameShort = studentNameShort
        self.accountName = accountName
        self.empty = empty
        self.archived = archived
        self.syncEnabled = syncEnabled
        self.userCode = userCode
        self.studentNumber = studentNumber
        self.studentClassName = studentClassName
        self.studentSchoolYearStart = startYear
        self.dateSemester1Start = dateSemester1Start ?? SchoolDate(year: startYear, month: 9, day: 1).value
        self.dateSemester2Start = dateSemester2Start ?? SchoolDate(year: startYear + 1, month: 2, day: 1).value
        self.dateYearEnd = dateYearEnd ?? SchoolDate(year: startYear + 1, month: 6, day: 30).value
        self.lastReceiversSync = lastReceiversSync
        self.studentDataJson = studentDataJson
    }

    public static func defaultSchoolYearStart(now: Date = Date()) -> Int {
        let today = SchoolDate.today(now: now)
        return today.month < 9 ? today.year - 1 : today.year
    }

    public var isParent: Bool { accountName != nil }
    public var accountOwnerName: String { accountName ?? studentNameLong }

    public var semester1Start: SchoolDate { SchoolDate(value: dateSemester1Start) }
    public var semester2Start: SchoolDate { SchoolDate(value: dateSemester2Start) }
    public var yearEnd: SchoolDate { SchoolDate(value: dateYearEnd) }

    public func semester(for date: SchoolDate) -> Int {
        date >= semester2Start ? 2 : 1
    }

    public var currentSemester: Int {
        semester(for: .today())
    }

    public func studentDataDictionary() -> [String: String] {
        guard let data = studentDataJson.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return dict
    }

    public func getStudentString(_ key: String) -> String? {
        studentDataDictionary()[key]
    }

    public func getStudentInt(_ key: String) -> Int? {
        guard let raw = getStudentString(key) else { return nil }
        return Int(raw)
    }

    public func getStudentInt64(_ key: String) -> Int64? {
        guard let raw = getStudentString(key) else { return nil }
        return Int64(raw)
    }

    public func getStudentBool(_ key: String, defaultValue: Bool = false) -> Bool {
        guard let raw = getStudentString(key) else { return defaultValue }
        return raw == "true" || raw == "1"
    }

    public mutating func setStudentValue(_ value: String?, forKey key: String) {
        var dict = studentDataDictionary()
        dict[key] = value
        if let data = try? JSONEncoder().encode(dict),
           let str = String(data: data, encoding: .utf8) {
            studentDataJson = str
        }
    }
}

public struct EndpointTimerRecord: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "endpointTimers"

    public static let syncNever: Int64 = 0
    public static let syncAlways: Int64 = 1

    public var profileId: Int
    public var endpointId: Int
    public var lastSync: Int64?
    public var nextSync: Int64
    public var featureTypeRaw: Int?

    public init(
        profileId: Int,
        endpointId: Int,
        lastSync: Int64? = nil,
        nextSync: Int64 = EndpointTimerRecord.syncAlways,
        featureType: FeatureType? = nil
    ) {
        self.profileId = profileId
        self.endpointId = endpointId
        self.lastSync = lastSync
        self.nextSync = nextSync
        self.featureTypeRaw = featureType?.rawValue
    }

    public var featureType: FeatureType? {
        get { featureTypeRaw.flatMap { FeatureType(rawValue: $0) } }
        set { featureTypeRaw = newValue?.rawValue }
    }
}

public struct ConfigEntryRecord: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "config"

    public var profileId: Int
    public var key: String
    public var value: String?

    public init(profileId: Int = -1, key: String, value: String?) {
        self.profileId = profileId
        self.key = key
        self.value = value
    }
}
