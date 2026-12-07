// szkolny-ios/Sources/SzkolnyCore/Models/AttendanceEntities.swift

import Foundation
import GRDB

public struct AttendanceRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "attendances"

    public static let typeUnknown = -1
    public static let typePresent = 0
    public static let typeAbsent = 1
    public static let typeAbsentExcused = 2
    public static let typeReleased = 3
    public static let typeBelated = 4
    public static let typeBelatedExcused = 5
    public static let typeDayFree = 6
    public static let typePresentCustom = 10

    public var profileId: Int
    public var id: Int64
    public var baseType: Int
    public var typeName: String
    public var typeShort: String
    public var typeSymbol: String
    public var typeColor: Int?
    public var date: Int
    public var startTime: Int?
    public var semester: Int
    public var teacherId: Int64
    public var subjectId: Int64
    public var addedDate: Int64
    public var lessonTopic: String?
    public var lessonNumber: Int?
    public var isCounted: Bool
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        baseType: Int,
        typeName: String,
        typeShort: String,
        typeSymbol: String,
        typeColor: Int? = nil,
        date: SchoolDate,
        startTime: SchoolTime? = nil,
        semester: Int,
        teacherId: Int64,
        subjectId: Int64,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        lessonTopic: String? = nil,
        lessonNumber: Int? = nil,
        isCounted: Bool = true,
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.baseType = baseType
        self.typeName = typeName
        self.typeShort = typeShort
        self.typeSymbol = typeSymbol
        self.typeColor = typeColor
        self.date = date.value
        self.startTime = startTime?.value
        self.semester = semester
        self.teacherId = teacherId
        self.subjectId = subjectId
        self.addedDate = addedDate
        self.lessonTopic = lessonTopic
        self.lessonNumber = lessonNumber
        self.isCounted = isCounted
        self.keep = keep
    }

    public var schoolDate: SchoolDate { SchoolDate(value: date) }
    public var schoolTime: SchoolTime? { startTime.map { SchoolTime(value: $0) } }

    public var isPresenceForStats: Bool {
        switch baseType {
        case Self.typePresent, Self.typePresentCustom, Self.typeBelated, Self.typeBelatedExcused:
            return true
        default:
            return false
        }
    }

    public var isAbsenceForStats: Bool {
        switch baseType {
        case Self.typeAbsent, Self.typeAbsentExcused:
            return true
        default:
            return false
        }
    }
}

public struct AttendanceTypeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "attendanceTypes"

    public var profileId: Int
    public var id: Int64
    public var baseType: Int
    public var typeName: String
    public var typeShort: String
    public var typeSymbol: String
    public var typeColor: Int?

    public init(
        profileId: Int,
        id: Int64,
        baseType: Int,
        typeName: String,
        typeShort: String,
        typeSymbol: String,
        typeColor: Int? = nil
    ) {
        self.profileId = profileId
        self.id = id
        self.baseType = baseType
        self.typeName = typeName
        self.typeShort = typeShort
        self.typeSymbol = typeSymbol
        self.typeColor = typeColor
    }
}

public struct AttendanceFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { attendance.id }
    public var attendance: AttendanceRecord
    public var subjectName: String
    public var teacherName: String
    public var seen: Bool

    public init(
        attendance: AttendanceRecord,
        subjectName: String = "",
        teacherName: String = "",
        seen: Bool = true
    ) {
        self.attendance = attendance
        self.subjectName = subjectName
        self.teacherName = teacherName
        self.seen = seen
    }
}

public struct AttendanceStatBucket: Identifiable, Hashable, Sendable {
    public var id: Int { baseType }
    public let baseType: Int
    public let title: String
    public let shortLabel: String
    public let colorHex: Int
    public let count: Int
    public let percentage: Double

    public init(baseType: Int, title: String, shortLabel: String, colorHex: Int, count: Int, percentage: Double) {
        self.baseType = baseType
        self.title = title
        self.shortLabel = shortLabel
        self.colorHex = colorHex
        self.count = count
        self.percentage = percentage
    }
}

public struct SubjectAttendanceSummary: Identifiable, Hashable, Sendable {
    public var id: Int64 { subjectId }
    public let subjectId: Int64
    public let subjectName: String
    public let presentCount: Int
    public let absentCount: Int
    public let belatedCount: Int
    public let excusedCount: Int
    public let releasedCount: Int
    public let totalCounted: Int
    public let percentage: Double

    public init(
        subjectId: Int64,
        subjectName: String,
        presentCount: Int,
        absentCount: Int,
        belatedCount: Int,
        excusedCount: Int,
        releasedCount: Int,
        totalCounted: Int,
        percentage: Double
    ) {
        self.subjectId = subjectId
        self.subjectName = subjectName
        self.presentCount = presentCount
        self.absentCount = absentCount
        self.belatedCount = belatedCount
        self.excusedCount = excusedCount
        self.releasedCount = releasedCount
        self.totalCounted = totalCounted
        self.percentage = percentage
    }

    public var isBelowFiftyPercent: Bool {
        totalCounted > 0 && percentage < 50.0
    }
}
