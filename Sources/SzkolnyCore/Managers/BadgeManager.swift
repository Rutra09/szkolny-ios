// szkolny-ios/Sources/SzkolnyCore/Managers/BadgeManager.swift

import Foundation
import GRDB

public struct BadgeSummary: Hashable, Sendable {
    public let counts: [MetadataType: Int]

    public init(counts: [MetadataType: Int] = [:]) {
        self.counts = counts
    }

    public func count(for type: MetadataType) -> Int {
        counts[type] ?? 0
    }

    public var grades: Int { count(for: .grade) }
    public var notices: Int { count(for: .notice) }
    public var attendance: Int { count(for: .attendance) }
    public var events: Int { count(for: .event) }
    public var homework: Int { count(for: .homework) }
    public var lessonChanges: Int { count(for: .lessonChange) }
    public var messages: Int { count(for: .message) }
    public var luckyNumbers: Int { count(for: .luckyNumber) }
    public var announcements: Int { count(for: .announcement) }
    public var teacherAbsences: Int { count(for: .teacherAbsence) }

    public var total: Int {
        counts.values.reduce(0, +)
    }
}

public struct BadgeManager: Sendable {
    private let db: AppDatabase
    private let userContentRepo: UserContentRepository

    public init(db: AppDatabase) {
        self.db = db
        self.userContentRepo = UserContentRepository(db: db)
    }

    public func unseenCounts(profileId: Int) throws -> [MetadataType: Int] {
        try userContentRepo.unseenCounts(profileId: profileId)
    }

    public func badgeSummary(profileId: Int) throws -> BadgeSummary {
        BadgeSummary(counts: try unseenCounts(profileId: profileId))
    }

    public func totalUnseen(profileId: Int) throws -> Int {
        try unseenCounts(profileId: profileId).values.reduce(0, +)
    }

    public func count(for type: MetadataType, profileId: Int) throws -> Int {
        try unseenCounts(profileId: profileId)[type] ?? 0
    }

    public func markSeen(profileId: Int, type: MetadataType, thingId: Int64) throws {
        try db.writer.write { dbConn in
            try dbConn.execute(
                sql: "UPDATE metadata SET seen = 1, notified = 1 WHERE profileId = ? AND thingType = ? AND thingId = ?",
                arguments: [profileId, type.rawValue, thingId]
            )
        }
    }

    public func markAllSeen(profileId: Int, type: MetadataType) throws {
        try db.writer.write { dbConn in
            try dbConn.execute(
                sql: "UPDATE metadata SET seen = 1, notified = 1 WHERE profileId = ? AND thingType = ?",
                arguments: [profileId, type.rawValue]
            )
        }
    }

    public func markEverythingSeen(profileId: Int) throws {
        try userContentRepo.markAllSeen(profileId: profileId)
    }
}
