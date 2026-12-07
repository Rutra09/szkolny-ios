// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/BehaviourRepository.swift

import Foundation
import GRDB

public struct BehaviourRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func notices(profileId: Int) throws -> [NoticeFull] {
        try db.writer.read { db in
            let records = try NoticeRecord
                .filter(Column("profileId") == profileId)
                .order(Column("addedDate").desc)
                .fetchAll(db)
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let meta = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.notice.rawValue)
                .fetchAll(db)
            let seenMap = Dictionary(uniqueKeysWithValues: meta.map { ($0.thingId, $0.seen) })

            return records.map { n in
                NoticeFull(
                    notice: n,
                    teacherName: teachers[n.teacherId]?.fullName ?? "Nauczyciel",
                    seen: seenMap[n.id] ?? true
                )
            }
        }
    }

    public func announcements(profileId: Int) throws -> [AnnouncementFull] {
        try db.writer.read { db in
            let records = try AnnouncementRecord
                .filter(Column("profileId") == profileId)
                .order(Column("addedDate").desc)
                .fetchAll(db)
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let meta = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.announcement.rawValue)
                .fetchAll(db)
            let seenMap = Dictionary(uniqueKeysWithValues: meta.map { ($0.thingId, $0.seen) })

            return records.map { a in
                AnnouncementFull(
                    announcement: a,
                    teacherName: teachers[a.teacherId]?.fullName ?? "Szkoła",
                    seen: seenMap[a.id] ?? true
                )
            }
        }
    }

    public func markNoticeSeen(profileId: Int, noticeId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, MetadataType.notice.rawValue, noticeId]
            )
        }
    }

    public func markAnnouncementSeen(profileId: Int, announcementId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, MetadataType.announcement.rawValue, announcementId]
            )
        }
    }

    public func markAllAnnouncementsSeen(profileId: Int) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ?",
                arguments: [profileId, MetadataType.announcement.rawValue]
            )
        }
    }
}
