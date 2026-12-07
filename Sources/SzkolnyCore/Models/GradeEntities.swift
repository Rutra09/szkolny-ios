// szkolny-ios/Sources/SzkolnyCore/Models/GradeEntities.swift

import Foundation
import GRDB

public struct GradeRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "grades"

    public static let typeNormal = 0
    public static let typeSemester1Proposed = 1
    public static let typeSemester1Final = 2
    public static let typeSemester2Proposed = 3
    public static let typeSemester2Final = 4
    public static let typeYearProposed = 5
    public static let typeYearFinal = 6
    public static let typePointAvg = 10
    public static let typePointSum = 20
    public static let typeDescriptive = 30
    public static let typeDescriptiveText = 31
    public static let typeText = 40
    public static let typeNoGrade = 100

    public var profileId: Int
    public var id: Int64
    public var name: String
    public var type: Int
    public var value: Float
    public var weight: Float
    public var color: Int
    public var category: String?
    public var description: String?
    public var comment: String?
    public var semester: Int
    public var teacherId: Int64
    public var subjectId: Int64
    public var addedDate: Int64
    public var valueMax: Float?
    public var classAverage: Float?
    public var parentId: Int64?
    public var isImprovement: Bool
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        name: String,
        type: Int,
        value: Float,
        weight: Float,
        color: Int,
        category: String? = nil,
        description: String? = nil,
        comment: String? = nil,
        semester: Int,
        teacherId: Int64,
        subjectId: Int64,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        valueMax: Float? = nil,
        classAverage: Float? = nil,
        parentId: Int64? = nil,
        isImprovement: Bool = false,
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.name = name
        self.type = type
        self.value = value
        self.weight = weight
        self.color = color
        self.category = category
        self.description = description
        self.comment = comment
        self.semester = semester
        self.teacherId = teacherId
        self.subjectId = subjectId
        self.addedDate = addedDate
        self.valueMax = valueMax
        self.classAverage = classAverage
        self.parentId = parentId
        self.isImprovement = isImprovement
        self.keep = keep
    }

    public var isImproved: Bool {
        (parentId ?? -1) != -1
    }

    public var isFinalOrProposed: Bool {
        (Self.typeSemester1Proposed...Self.typeYearFinal).contains(type)
    }
}

public struct GradeCategoryRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "gradeCategories"

    public static let typeNormal = 0
    public static let typeNormalComment = 1
    public static let typeBehaviour = 2
    public static let typeBehaviourComment = 3
    public static let typeDescriptive = 4
    public static let typeText = 5
    public static let typePoint = 6

    public var id: String { "\(profileId)-\(type)-\(categoryId)" }
    public var profileId: Int
    public var categoryId: Int64
    public var type: Int
    public var weight: Float
    public var color: Int
    public var text: String
    public var valueFrom: Float
    public var valueTo: Float
    public var columnsJson: String

    public init(
        profileId: Int,
        categoryId: Int64,
        type: Int = GradeCategoryRecord.typeNormal,
        weight: Float,
        color: Int,
        text: String,
        valueFrom: Float = 0,
        valueTo: Float = 0,
        columns: [String] = []
    ) {
        self.profileId = profileId
        self.categoryId = categoryId
        self.type = type
        self.weight = weight
        self.color = color
        self.text = text
        self.valueFrom = valueFrom
        self.valueTo = valueTo
        if let data = try? JSONEncoder().encode(columns),
           let str = String(data: data, encoding: .utf8) {
            self.columnsJson = str
        } else {
            self.columnsJson = "[]"
        }
    }
}

public struct GradeFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { grade.id }
    public var grade: GradeRecord
    public var subjectName: String
    public var subjectShortName: String
    public var teacherName: String
    public var seen: Bool

    public init(
        grade: GradeRecord,
        subjectName: String = "",
        subjectShortName: String = "",
        teacherName: String = "",
        seen: Bool = true
    ) {
        self.grade = grade
        self.subjectName = subjectName
        self.subjectShortName = subjectShortName
        self.teacherName = teacherName
        self.seen = seen
    }
}

public struct GradesAverages: Hashable, Sendable {
    public var normalSum: Float = 0
    public var normalCount: Float = 0
    public var normalWeightedSum: Float = 0
    public var normalWeightedCount: Float = 0
    public var normalAvg: Float?

    public var pointSum: Float = 0
    public var pointAvgSum: Float = 0
    public var pointAvgMax: Float = 0
    public var pointAvgPercent: Float?

    public init() {}
}

public struct SemesterGradesSummary: Identifiable, Hashable, Sendable {
    public var id: Int { number }
    public let number: Int
    public var grades: [GradeFull]
    public var proposedGrade: GradeFull?
    public var finalGrade: GradeFull?
    public var averages: GradesAverages

    public init(
        number: Int,
        grades: [GradeFull] = [],
        proposedGrade: GradeFull? = nil,
        finalGrade: GradeFull? = nil,
        averages: GradesAverages = GradesAverages()
    ) {
        self.number = number
        self.grades = grades
        self.proposedGrade = proposedGrade
        self.finalGrade = finalGrade
        self.averages = averages
    }
}

public struct SubjectGradesSummary: Identifiable, Hashable, Sendable {
    public var id: Int64 { subject.id }
    public let subject: SubjectRecord
    public var semesters: [SemesterGradesSummary]
    public var yearProposed: GradeFull?
    public var yearFinal: GradeFull?
    public var averages: GradesAverages
    public var hasUnseen: Bool

    public init(
        subject: SubjectRecord,
        semesters: [SemesterGradesSummary],
        yearProposed: GradeFull? = nil,
        yearFinal: GradeFull? = nil,
        averages: GradesAverages = GradesAverages(),
        hasUnseen: Bool = false
    ) {
        self.subject = subject
        self.semesters = semesters
        self.yearProposed = yearProposed
        self.yearFinal = yearFinal
        self.averages = averages
        self.hasUnseen = hasUnseen
    }

    public var latestGradeTimestamp: Int64 {
        let all = semesters.flatMap { $0.grades } +
            semesters.compactMap { $0.proposedGrade } +
            semesters.compactMap { $0.finalGrade } +
            [yearProposed, yearFinal].compactMap { $0 }
        return all.map { $0.grade.addedDate }.max() ?? 0
    }
}
