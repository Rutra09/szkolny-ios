// szkolny-ios/Sources/SzkolnyCore/Models/UserEntities.swift

import Foundation
import GRDB

public struct NoteRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "notes"

    public enum OwnerType: String, Codable, CaseIterable, Sendable {
        case none = "NONE"
        case event = "EVENT"
        case day = "DAY"
        case lesson = "LESSON"
        case message = "MESSAGE"
        case eventSubject = "EVENT_SUBJECT"
        case lessonSubject = "LESSON_SUBJECT"
        case grade = "GRADE"
        case attendance = "ATTENDANCE"
        case behavior = "BEHAVIOR"
        case announcement = "ANNOUNCEMENT"
    }

    public var profileId: Int
    public var id: Int64
    public var ownerType: OwnerType
    public var ownerId: Int64?
    public var replacesOriginal: Bool
    public var topic: String?
    public var body: String
    public var color: Int64?
    public var addedDate: Int64

    public init(
        profileId: Int,
        id: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        ownerType: OwnerType = .none,
        ownerId: Int64? = nil,
        replacesOriginal: Bool = false,
        topic: String? = nil,
        body: String,
        color: Int64? = nil,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.profileId = profileId
        self.id = id
        self.ownerType = ownerType
        self.ownerId = ownerId
        self.replacesOriginal = replacesOriginal
        self.topic = topic
        self.body = body
        self.color = color
        self.addedDate = addedDate
    }

    public static let palette: [(name: String, hex: Int64)] = [
        ("Czerwony", 0xFFFF1744),
        ("Pomarańczowy", 0xFFFF9100),
        ("Żółty", 0xFFFFEA00),
        ("Zielony", 0xFF00C853),
        ("Morski", 0xFF00BFA5),
        ("Niebieski", 0xFF0091EA),
        ("Fioletowy", 0xFF6200EA),
        ("Różowy", 0xFFD500F9),
        ("Brązowy", 0xFF795548),
        ("Szary", 0xFF9E9E9E)
    ]
}

public struct AppNotificationRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "notifications"

    public var id: Int64?
    public var title: String
    public var text: String
    public var textLong: String?
    public var typeRaw: Int
    public var profileId: Int?
    public var profileName: String?
    public var posted: Bool
    public var navTargetRaw: Int?
    public var extraEntityId: Int64?
    public var addedDate: Int64

    public init(
        id: Int64? = nil,
        title: String,
        text: String,
        textLong: String? = nil,
        type: NotificationType,
        profileId: Int?,
        profileName: String?,
        posted: Bool = true,
        navTarget: NavTarget? = nil,
        extraEntityId: Int64? = nil,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.title = title
        self.text = text
        self.textLong = textLong
        self.typeRaw = type.rawValue
        self.profileId = profileId
        self.profileName = profileName
        self.posted = posted
        self.navTargetRaw = navTarget?.rawValue
        self.extraEntityId = extraEntityId
        self.addedDate = addedDate
    }

    public var type: NotificationType {
        NotificationType(rawValue: typeRaw) ?? .general
    }

    public var navTarget: NavTarget? {
        navTargetRaw.flatMap { NavTarget(rawValue: $0) }
    }
}

public struct MetadataRecord: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "metadata"

    public var profileId: Int
    public var thingType: MetadataType
    public var thingId: Int64
    public var seen: Bool
    public var notified: Bool

    public init(
        profileId: Int,
        thingType: MetadataType,
        thingId: Int64,
        seen: Bool = false,
        notified: Bool = false
    ) {
        self.profileId = profileId
        self.thingType = thingType
        self.thingId = thingId
        self.seen = seen
        self.notified = notified
    }
}
