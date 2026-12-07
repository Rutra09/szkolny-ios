// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/UserContentRepository.swift

import Foundation
import GRDB

public struct UserContentRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func notes(profileId: Int) throws -> [NoteRecord] {
        try db.writer.read { db in
            try NoteRecord
                .filter(Column("profileId") == profileId)
                .order(Column("addedDate").desc)
                .fetchAll(db)
        }
    }

    public func saveNote(_ note: NoteRecord) throws {
        try db.writer.write { db in
            try note.save(db)
        }
    }

    public func deleteNote(id: Int64) throws {
        try db.writer.write { db in
            try db.execute(sql: "DELETE FROM notes WHERE id = ?", arguments: [id])
        }
    }

    public func notifications(profileId: Int? = nil) throws -> [AppNotificationRecord] {
        try db.writer.read { db in
            var req = AppNotificationRecord.all()
            if let profileId {
                req = req.filter(Column("profileId") == profileId)
            }
            return try req.order(Column("addedDate").desc).limit(300).fetchAll(db)
        }
    }

    public func insertNotifications(_ list: [AppNotificationRecord]) throws {
        guard !list.isEmpty else { return }
        try db.writer.write { db in
            for item in list {
                try item.insert(db)
            }
        }
    }

    public func clearNotifications(profileId: Int? = nil) throws {
        try db.writer.write { db in
            if let profileId {
                try db.execute(sql: "DELETE FROM notifications WHERE profileId = ?", arguments: [profileId])
            } else {
                try db.execute(sql: "DELETE FROM notifications")
            }
        }
    }

    public func unseenCounts(profileId: Int) throws -> [MetadataType: Int] {
        try db.writer.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT thingType, COUNT(*) AS cnt FROM metadata WHERE profileId = ? AND seen = 0 GROUP BY thingType",
                arguments: [profileId]
            )
            var result: [MetadataType: Int] = [:]
            for row in rows {
                let rawType: Int = row["thingType"]
                let count: Int = row["cnt"]
                if let type = MetadataType(rawValue: rawType) {
                    result[type] = count
                }
            }
            return result
        }
    }

    public func markAllSeen(profileId: Int) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1, notified = 1 WHERE profileId = ?",
                arguments: [profileId]
            )
        }
    }

    public func markAllSeen(profileId: Int, thingTypes: [MetadataType]) throws {
        guard !thingTypes.isEmpty else { return }
        let rawList = thingTypes.map { String($0.rawValue) }.joined(separator: ",")
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1, notified = 1 WHERE profileId = ? AND thingType IN (\(rawList))",
                arguments: [profileId]
            )
        }
    }

    // MARK: - Friends

    public func friends(profileId: Int) throws -> [FriendRecord] {
        try db.writer.read { db in
            try FriendRecord
                .filter(Column("profileId") == profileId)
                .order(Column("name").asc)
                .fetchAll(db)
        }
    }

    public func saveFriend(_ friend: FriendRecord) throws {
        try db.writer.write { db in
            try friend.save(db)
        }
    }

    public func deleteFriend(id: Int64) throws {
        try db.writer.write { db in
            try db.execute(sql: "DELETE FROM friends WHERE id = ?", arguments: [id])
        }
    }
}
