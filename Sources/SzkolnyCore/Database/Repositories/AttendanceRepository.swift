// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/AttendanceRepository.swift

import Foundation
import GRDB

public struct AttendanceRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func attendances(profileId: Int) throws -> [AttendanceFull] {
        try db.writer.read { db in
            let records = try AttendanceRecord
                .filter(Column("profileId") == profileId)
                .order(Column("date").desc, Column("lessonNumber").desc)
                .fetchAll(db)
            let subjects = Dictionary(uniqueKeysWithValues: try SubjectRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let meta = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.attendance.rawValue)
                .fetchAll(db)
            let seenMap = Dictionary(uniqueKeysWithValues: meta.map { ($0.thingId, $0.seen) })

            return records.map { a in
                AttendanceFull(
                    attendance: a,
                    subjectName: subjects[a.subjectId]?.longName ?? "Przedmiot",
                    teacherName: teachers[a.teacherId]?.fullName ?? "Nauczyciel",
                    seen: seenMap[a.id] ?? true
                )
            }
        }
    }

    public func markSeen(profileId: Int, attendanceId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, MetadataType.attendance.rawValue, attendanceId]
            )
        }
    }
}
