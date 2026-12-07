// szkolny-ios/Sources/SzkolnyCore/Database/Repositories/MessageRepository.swift

import Foundation
import GRDB

public struct MessageRepository: Sendable {
    private let db: AppDatabase

    public init(db: AppDatabase) {
        self.db = db
    }

    public func messages(profileId: Int, type: Int? = nil) throws -> [MessageFull] {
        try db.writer.read { db in
            var req = MessageRecord.filter(Column("profileId") == profileId)
            if let type {
                req = req.filter(Column("type") == type)
            }
            let records = try req.order(Column("addedDate").desc).fetchAll(db)
            let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord
                .filter(Column("profileId") == profileId).fetchAll(db).map { ($0.id, $0) })
            let allRecipients = try MessageRecipientRecord
                .filter(Column("profileId") == profileId)
                .fetchAll(db)
            let recipientsByMsg = Dictionary(grouping: allRecipients, by: { $0.messageId })
            let meta = try MetadataRecord
                .filter(Column("profileId") == profileId && Column("thingType") == MetadataType.message.rawValue)
                .fetchAll(db)
            let seenMap = Dictionary(uniqueKeysWithValues: meta.map { ($0.thingId, $0.seen) })

            return records.map { msg in
                let recs = (recipientsByMsg[msg.id] ?? []).map { rec -> MessageRecipientRecord in
                    var copy = rec
                    if (copy.fullName ?? "").isEmpty, let t = teachers[copy.id] {
                        copy.fullName = t.fullName
                    }
                    return copy
                }
                let senderName = msg.senderId.flatMap { teachers[$0]?.fullName } ?? "Ja"
                return MessageFull(
                    message: msg,
                    senderName: senderName,
                    recipients: recs,
                    seen: seenMap[msg.id] ?? true
                )
            }
        }
    }

    public func toggleStarred(profileId: Int, messageId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE messages SET isStarred = NOT isStarred WHERE profileId = ? AND id = ?",
                arguments: [profileId, messageId]
            )
        }
    }

    public func markSeen(profileId: Int, messageId: Int64) throws {
        try db.writer.write { db in
            try db.execute(
                sql: "UPDATE metadata SET seen = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, MetadataType.message.rawValue, messageId]
            )
        }
    }
}
