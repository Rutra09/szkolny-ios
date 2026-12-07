// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/GradeRepository.swift

import Foundation
import GRDB

public struct GradeRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func grades(profileId: Int) throws -> [GradeFull] {
        try db.writer.read { db in
            let records = try GradeRecord
                .filter(Column("profileId") == profileId)
                .order(Column("addedDate").desc)
                .fetchAll(db)
            let subjects = Dictionary(uniqueKeysWithValues: try SubjectRecord
                .filter(Column("profileId") == profileId)
                .fetchAll(db).map { ($0.id, $0) })
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId)
                .fetchAll(db).map { ($0.id, $0) })
            let meta = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.grade.rawValue)
                .fetchAll(db)
            let seenMap = Dictionary(uniqueKeysWithValues: meta.map { ($0.thingId, $0.seen) })

            return records.map { g in
                let subj = subjects[g.subjectId]
                let teacher = teachers[g.teacherId]
                return GradeFull(
                    grade: g,
                    subjectName: subj?.longName ?? "Przedmiot",
                    subjectShortName: subj?.shortName ?? "",
                    teacherName: teacher?.fullName ?? "Nauczyciel",
                    seen: seenMap[g.id] ?? true
                )
            }
        }
    }

    public func subjects(profileId: Int) throws -> [SubjectRecord] {
        try db.writer.read { db in
            try SubjectRecord
                .filter(Column("profileId") == profileId)
                .order(Column("longName").asc)
                .fetchAll(db)
        }
    }

    public func categories(profileId: Int) throws -> [GradeCategoryRecord] {
        try db.writer.read { db in
            try GradeCategoryRecord
                .filter(Column("profileId") == profileId)
                .fetchAll(db)
        }
    }

    public func markGradeSeen(profileId: Int, gradeId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, MetadataType.grade.rawValue, gradeId]
            )
        }
    }

    public func markAllSeen(profileId: Int) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ?",
                arguments: [profileId, MetadataType.grade.rawValue]
            )
        }
    }
}
