// szkolny-ios/Sources/SzkolnyCore/Models/SchoolEntities.swift

import Foundation
import GRDB

public struct SubjectRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "subjects"

    public var profileId: Int
    public var id: Int64
    public var longName: String
    public var shortName: String
    public var color: Int

    public init(
        profileId: Int,
        id: Int64,
        longName: String,
        shortName: String,
        color: Int? = nil
    ) {
        self.profileId = profileId
        self.id = id
        self.longName = longName
        self.shortName = shortName
        self.color = color ?? Self.colorFromName(longName)
    }

    public static func colorFromName(_ name: String) -> Int {
        let palette: [Int] = [
            0xFF2196F3, 0xFF009688, 0xFF4CAF50, 0xFFFF9800,
            0xFF9C27B0, 0xFFE91E63, 0xFF3F51B5, 0xFF00BCD4,
            0xFF8BC34A, 0xFFFF5722, 0xFF795548, 0xFF607D8B
        ]
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return palette[abs(hash) % palette.count]
    }
}

public struct TeacherRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "teachers"

    public static let typeTeacher = 0
    public static let typeEducator = 1
    public static let typePedagogue = 2
    public static let typeLibrarian = 3
    public static let typeSecretariat = 4
    public static let typePrincipal = 5
    public static let typeSchoolAdmin = 6
    public static let typeSpecialist = 7
    public static let typeSuperAdmin = 10
    public static let typeStudent = 12
    public static let typeParent = 14
    public static let typeParentsCouncil = 15
    public static let typeSchoolParentsCouncil = 16
    public static let typeOther = 24
    public static let isTeacherMask = 127

    public var profileId: Int
    public var id: Int64
    public var loginId: String?
    public var name: String
    public var surname: String
    public var type: Int
    public var typeDescription: String?
    public var subjectsJson: String

    public init(
        profileId: Int,
        id: Int64,
        name: String = "",
        surname: String = "",
        loginId: String? = nil,
        type: Int = 0,
        typeDescription: String? = nil,
        subjectIds: [Int64] = []
    ) {
        self.profileId = profileId
        self.id = id
        self.loginId = loginId
        self.name = name
        self.surname = surname
        self.type = type
        self.typeDescription = typeDescription
        self.subjectsJson = Self.encodeIds(subjectIds)
    }

    public var fullName: String {
        "\(name) \(surname)".trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var fullNameLastFirst: String {
        "\(surname) \(name)".trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var shortName: String {
        let initial = name.first.map { "\($0)." } ?? ""
        return "\(initial)\(surname)"
    }

    public var initials: String {
        let n = name.first.map(String.init) ?? ""
        let s = surname.first.map(String.init) ?? ""
        return (n + s).uppercased()
    }

    public var isTeacher: Bool { type <= Self.isTeacherMask }

    public func isType(_ checkingType: Int) -> Bool {
        (type & (1 << checkingType)) != 0
    }

    public mutating func setTeacherType(_ t: Int) {
        type |= (1 << t)
    }

    public var subjectIds: [Int64] {
        get {
            guard let data = subjectsJson.data(using: .utf8),
                  let arr = try? JSONDecoder().decode([Int64].self, from: data) else {
                return []
            }
            return arr
        }
        set {
            subjectsJson = Self.encodeIds(newValue)
        }
    }

    public func roleDescriptions(subjects: [Int64: SubjectRecord] = [:]) -> [String] {
        let map: [(Int, String)] = [
            (Self.typeTeacher, "Nauczyciel"),
            (Self.typeEducator, "Wychowawca"),
            (Self.typePedagogue, "Pedagog"),
            (Self.typeLibrarian, "Bibliotekarz"),
            (Self.typeSecretariat, "Sekretariat"),
            (Self.typePrincipal, "Dyrektor"),
            (Self.typeSchoolAdmin, "Administrator szkoły"),
            (Self.typeSpecialist, "Specjalista"),
            (Self.typeSuperAdmin, "Pomoc techniczna"),
            (Self.typeStudent, "Uczeń"),
            (Self.typeParent, "Rodzic"),
            (Self.typeParentsCouncil, "Rada Rodziców"),
            (Self.typeSchoolParentsCouncil, "Szkolna Rada Rodziców"),
            (Self.typeOther, "Inny")
        ]
        var roles = map.compactMap { (bit, label) -> String? in
            guard isType(bit) else { return nil }
            if let desc = typeDescription, !desc.isEmpty,
               [Self.typeEducator, Self.typeParent, Self.typeStudent, Self.typeParentsCouncil, Self.typeOther].contains(bit) {
                return "\(label) (\(desc))"
            }
            return label
        }
        let subjectNames = subjectIds.compactMap { subjects[$0]?.longName }.filter { !$0.isEmpty }
        if !subjectNames.isEmpty {
            roles.append(subjectNames.joined(separator: ", "))
        }
        return roles
    }

    private static func encodeIds(_ ids: [Int64]) -> String {
        guard let data = try? JSONEncoder().encode(ids),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }
}

public struct TeacherAbsenceRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "teacherAbsence"

    public var profileId: Int
    public var id: Int64
    public var type: Int64
    public var name: String?
    public var dateFrom: Int
    public var dateTo: Int
    public var timeFrom: Int?
    public var timeTo: Int?
    public var teacherId: Int64
    public var addedDate: Int64
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        type: Int64 = -1,
        name: String? = nil,
        dateFrom: SchoolDate,
        dateTo: SchoolDate,
        timeFrom: SchoolTime? = nil,
        timeTo: SchoolTime? = nil,
        teacherId: Int64,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.type = type
        self.name = name
        self.dateFrom = dateFrom.value
        self.dateTo = dateTo.value
        self.timeFrom = timeFrom?.value
        self.timeTo = timeTo?.value
        self.teacherId = teacherId
        self.addedDate = addedDate
        self.keep = keep
    }
}

public struct TeacherAbsenceTypeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "teacherAbsenceTypes"

    public var profileId: Int
    public var id: Int64
    public var name: String

    public init(profileId: Int, id: Int64, name: String) {
        self.profileId = profileId
        self.id = id
        self.name = name
    }
}

public struct TeamRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "teams"

    public static let typeClass = 1
    public static let typeVirtual = 2

    public var profileId: Int
    public var id: Int64
    public var type: Int
    public var name: String
    public var code: String
    public var teacherId: Int64

    public init(profileId: Int, id: Int64, name: String, type: Int, code: String, teacherId: Int64) {
        self.profileId = profileId
        self.id = id
        self.type = type
        self.name = name
        self.code = code
        self.teacherId = teacherId
    }
}

public struct ClassroomRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "classrooms"

    public var profileId: Int
    public var id: Int64
    public var name: String

    public init(profileId: Int, id: Int64, name: String) {
        self.profileId = profileId
        self.id = id
        self.name = name
    }
}

public struct LessonRangeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "lessonRanges"

    public var id: Int { lessonNumber }
    public var profileId: Int
    public var lessonNumber: Int
    public var startTime: Int
    public var endTime: Int

    public init(profileId: Int, lessonNumber: Int, startTime: SchoolTime, endTime: SchoolTime) {
        self.profileId = profileId
        self.lessonNumber = lessonNumber
        self.startTime = startTime.value
        self.endTime = endTime.value
    }

    public var start: SchoolTime { SchoolTime(value: startTime) }
    public var end: SchoolTime { SchoolTime(value: endTime) }
}

public struct LibrusLessonRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "librusLessons"

    public var id: Int64 { lessonId }
    public var profileId: Int
    public var lessonId: Int64
    public var teacherId: Int64
    public var subjectId: Int64
    public var teamId: Int64?

    public init(profileId: Int, lessonId: Int64, teacherId: Int64, subjectId: Int64, teamId: Int64? = nil) {
        self.profileId = profileId
        self.lessonId = lessonId
        self.teacherId = teacherId
        self.subjectId = subjectId
        self.teamId = teamId
    }
}

public struct LuckyNumberRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "luckyNumbers"

    public var id: Int { date }
    public var profileId: Int
    public var date: Int
    public var number: Int
    public var keep: Bool

    public init(profileId: Int, date: SchoolDate, number: Int, keep: Bool = true) {
        self.profileId = profileId
        self.date = date.value
        self.number = number
        self.keep = keep
    }

    public var schoolDate: SchoolDate { SchoolDate(value: date) }
}
