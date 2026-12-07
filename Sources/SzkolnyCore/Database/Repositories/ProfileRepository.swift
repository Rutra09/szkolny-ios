// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/ProfileRepository.swift

import Foundation
import GRDB

public struct ProfileRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func allProfiles() throws -> [ProfileRecord] {
        try db.writer.read { db in
            try ProfileRecord.order(Column("archived").asc, Column("id").asc).fetchAll(db)
        }
    }

    public func activeProfiles() throws -> [ProfileRecord] {
        try db.writer.read { db in
            try ProfileRecord
                .filter(Column("archived") == false)
                .order(Column("id").asc)
                .fetchAll(db)
        }
    }

    public func profile(id: Int) throws -> ProfileRecord? {
        try db.writer.read { db in
            try ProfileRecord.filter(Column("id") == id).fetchOne(db)
        }
    }

    public func loginStore(id: Int) throws -> LoginStoreRecord? {
        try db.writer.read { db in
            try LoginStoreRecord.filter(Column("id") == id).fetchOne(db)
        }
    }

    public func save(profile: ProfileRecord) throws {
        try db.writer.write { db in
            try profile.save(db)
        }
    }

    public func save(loginStore: LoginStoreRecord, profiles: [ProfileRecord]) throws {
        try db.writer.write { db in
            try loginStore.save(db)
            for p in profiles {
                try p.save(db)
            }
        }
    }

    public func nextLoginStoreID() throws -> Int {
        try db.writer.read { db in
            let maxId = try Int.fetchOne(db, sql: "SELECT MAX(id) FROM loginStores") ?? 0
            return maxId + 1
        }
    }

    public func nextProfileID() throws -> Int {
        try db.writer.read { db in
            let maxId = try Int.fetchOne(db, sql: "SELECT MAX(id) FROM profiles") ?? 0
            return maxId + 1
        }
    }

    public func deleteProfile(id: Int) throws {
        try db.writer.write { db in
            let tablesWithProfileId = [
                "profiles", "endpointTimers", "config", "subjects", "teachers",
                "teacherAbsenceTypes", "teacherAbsence", "teams", "classrooms",
                "lessonRanges", "librusLessons", "luckyNumbers", "gradeCategories",
                "grades", "timetable", "timetableManual", "eventTypes", "events",
                "attendanceTypes", "attendances", "noticeTypes", "notices",
                "announcements", "messages", "messageRecipients", "notes", "friends", "metadata"
            ]
            for table in tablesWithProfileId {
                let col = table == "profiles" ? "id" : "profileId"
                try db.execute(sql: "DELETE FROM \(table) WHERE \(col) = ?", arguments: [id])
            }
            try db.execute(sql: "DELETE FROM notifications WHERE profileId = ?", arguments: [id])
        }
    }

    public func endpointTimers(profileId: Int) throws -> [EndpointTimerRecord] {
        try db.writer.read { db in
            try EndpointTimerRecord.filter(Column("profileId") == profileId).fetchAll(db)
        }
    }

    public func saveEndpointTimers(_ timers: [EndpointTimerRecord]) throws {
        guard !timers.isEmpty else { return }
        try db.writer.write { db in
            for timer in timers {
                try timer.save(db)
            }
        }
    }

    public func configValue(profileId: Int = -1, key: String) throws -> String? {
        try db.writer.read { db in
            try ConfigEntryRecord
                .filter(Column("profileId") == profileId && Column("key") == key)
                .fetchOne(db)?
                .value
        }
    }

    public func setConfigValue(profileId: Int = -1, key: String, value: String?) throws {
        try db.writer.write { db in
            let entry = ConfigEntryRecord(profileId: profileId, key: key, value: value)
            try entry.save(db)
        }
    }
}
