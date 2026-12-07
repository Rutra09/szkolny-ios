// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/SchoolMetaRepository.swift

import Foundation
import GRDB

public struct SchoolMetaRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func teachers(profileId: Int) throws -> [TeacherRecord] {
        try db.writer.read { db in
            try TeacherRecord
                .filter(Column("profileId") == profileId)
                .order(Column("surname").asc, Column("name").asc)
                .fetchAll(db)
        }
    }

    public func subjectsMap(profileId: Int) throws -> [Int64: SubjectRecord] {
        try db.writer.read { db in
            Dictionary(uniqueKeysWithValues: try SubjectRecord
                .filter(Column("profileId") == profileId)
                .fetchAll(db)
                .map { ($0.id, $0) })
        }
    }

    public func teams(profileId: Int) throws -> [TeamRecord] {
        try db.writer.read { db in
            try TeamRecord.filter(Column("profileId") == profileId).fetchAll(db)
        }
    }

    public func classrooms(profileId: Int) throws -> [ClassroomRecord] {
        try db.writer.read { db in
            try ClassroomRecord.filter(Column("profileId") == profileId).fetchAll(db)
        }
    }

    public func luckyNumbers(profileId: Int) throws -> [LuckyNumberRecord] {
        try db.writer.read { db in
            try LuckyNumberRecord
                .filter(Column("profileId") == profileId)
                .order(Column("date").desc)
                .fetchAll(db)
        }
    }

    public func nearestLuckyNumber(profileId: Int, fromDate: SchoolDate = .today()) throws -> LuckyNumberRecord? {
        try db.writer.read { db in
            try LuckyNumberRecord
                .filter(Column("profileId") == profileId && Column("date") >= fromDate.value)
                .order(Column("date").asc)
                .fetchOne(db)
        }
    }

    public func teacherAbsences(profileId: Int) throws -> [TeacherAbsenceRecord] {
        try db.writer.read { db in
            try TeacherAbsenceRecord
                .filter(Column("profileId") == profileId)
                .order(Column("dateFrom").desc)
                .fetchAll(db)
        }
    }

    public func librusLessons(profileId: Int) throws -> [LibrusLessonRecord] {
        try db.writer.read { db in
            try LibrusLessonRecord.filter(Column("profileId") == profileId).fetchAll(db)
        }
    }
}
