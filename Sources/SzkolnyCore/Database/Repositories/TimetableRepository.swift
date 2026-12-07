// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/TimetableRepository.swift

import Foundation
import GRDB

public struct TimetableRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func lessons(profileId: Int, date: SchoolDate) throws -> [LessonFull] {
        try lessons(profileId: profileId, from: date, to: date)
    }

    public func lessons(profileId: Int, from: SchoolDate, to: SchoolDate) throws -> [LessonFull] {
        try db.writer.read { db in
            let records = try LessonRecord
                .filter(
                    Column("profileId") == profileId &&
                    ((Column("date") >= from.value && Column("date") <= to.value) ||
                     (Column("oldDate") >= from.value && Column("oldDate") <= to.value))
                )
                .fetchAll(db)

            let subjects = Dictionary(uniqueKeysWithValues: try SubjectRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let teams = Dictionary(uniqueKeysWithValues: try TeamRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let meta = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.lessonChange.rawValue)
                .fetchAll(db)
            let seenMap = Dictionary(uniqueKeysWithValues: meta.map { ($0.thingId, $0.seen) })

            return records.map { l in
                let subj = l.displaySubjectId.flatMap { subjects[$0] }
                let teacher = l.displayTeacherId.flatMap { teachers[$0] }
                let team = l.displayTeamId.flatMap { teams[$0] }
                let oldSubj = l.oldSubjectId.flatMap { subjects[$0] }
                let oldTeacher = l.oldTeacherId.flatMap { teachers[$0] }
                return LessonFull(
                    lesson: l,
                    subjectName: subj?.longName ?? "",
                    subjectShortName: subj?.shortName ?? "",
                    teacherName: teacher?.fullName ?? "",
                    teamName: team?.name ?? "",
                    oldSubjectName: oldSubj?.longName,
                    oldTeacherName: oldTeacher?.fullName,
                    seen: seenMap[l.id] ?? true
                )
            }
        }
    }

    public func manualEntries(profileId: Int) throws -> [TimetableManualRecord] {
        try db.writer.read { db in
            try TimetableManualRecord
                .filter(Column("profileId") == profileId)
                .fetchAll(db)
        }
    }

    public func saveManualEntry(_ entry: TimetableManualRecord) throws {
        try db.writer.write { db in
            try entry.save(db)
        }
    }

    public func deleteManualEntry(id: Int64) throws {
        try db.writer.write { db in
            try db.execute(sql: "DELETE FROM timetableManual WHERE id = ?", arguments: [id])
        }
    }

    public func lessonRanges(profileId: Int) throws -> [LessonRangeRecord] {
        try db.writer.read { db in
            try LessonRangeRecord
                .filter(Column("profileId") == profileId)
                .order(Column("lessonNumber").asc)
                .fetchAll(db)
        }
    }

    public func markSeen(profileId: Int, lessonId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, MetadataType.lessonChange.rawValue, lessonId]
            )
        }
    }
}
