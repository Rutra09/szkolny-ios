// szkolny-ios/Sources/SzkolnyCore/Models/MessageEntities.swift

import Foundation
import GRDB

public struct AttachmentInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: Int64
    public var name: String
    public var size: Int64

    public init(id: Int64, name: String, size: Int64 = -1) {
        self.id = id
        self.name = name
        self.size = size
    }

    public static func encodeList(_ list: [AttachmentInfo]) -> String {
        guard !list.isEmpty,
              let data = try? JSONEncoder().encode(list),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    public static func decodeList(_ json: String) -> [AttachmentInfo] {
        guard let data = json.data(using: .utf8),
              let list = try? JSONDecoder().decode([AttachmentInfo].self, from: data) else {
            return []
        }
        return list
    }
}

public struct MessageRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "messages"

    public static let typeReceived = 0
    public static let typeSent = 1
    public static let typeDeleted = 2
    public static let typeDraft = 3

    public var profileId: Int
    public var id: Int64
    public var type: Int
    public var subject: String
    public var body: String?
    public var senderId: Int64?
    public var addedDate: Int64
    public var isStarred: Bool
    public var hasAttachments: Bool
    public var attachmentsJson: String
    public var keep: Bool

    public init(
        profileId: Int,
        id: Int64,
        type: Int,
        subject: String,
        body: String? = nil,
        senderId: Int64? = nil,
        addedDate: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        isStarred: Bool = false,
        hasAttachments: Bool = false,
        attachments: [AttachmentInfo] = [],
        keep: Bool = true
    ) {
        self.profileId = profileId
        self.id = id
        self.type = type
        self.subject = subject
        self.body = body
        self.senderId = senderId
        self.addedDate = addedDate
        self.isStarred = isStarred
        self.hasAttachments = hasAttachments || !attachments.isEmpty
        self.attachmentsJson = AttachmentInfo.encodeList(attachments)
        self.keep = keep
    }

    public var isReceived: Bool { type == Self.typeReceived }
    public var isSent: Bool { type == Self.typeSent }
    public var isDeleted: Bool { type == Self.typeDeleted }

    public var attachments: [AttachmentInfo] {
        get { AttachmentInfo.decodeList(attachmentsJson) }
        set {
            attachmentsJson = AttachmentInfo.encodeList(newValue)
            if !newValue.isEmpty { hasAttachments = true }
        }
    }
}

public struct MessageRecipientRecord: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "messageRecipients"

    public var profileId: Int
    public var id: Int64
    public var replyId: Int64
    public var readDate: Int64
    public var messageId: Int64
    public var fullName: String?

    public init(
        profileId: Int,
        id: Int64,
        replyId: Int64 = -1,
        readDate: Int64 = -1,
        messageId: Int64,
        fullName: String? = nil
    ) {
        self.profileId = profileId
        self.id = id
        self.replyId = replyId
        self.readDate = readDate
        self.messageId = messageId
        self.fullName = fullName
    }
}

public struct MessageFull: Identifiable, Hashable, Sendable {
    public var id: Int64 { message.id }
    public var message: MessageRecord
    public var senderName: String
    public var recipients: [MessageRecipientRecord]
    public var seen: Bool

    public init(
        message: MessageRecord,
        senderName: String = "",
        recipients: [MessageRecipientRecord] = [],
        seen: Bool = true
    ) {
        self.message = message
        self.senderName = senderName
        self.recipients = recipients
        self.seen = seen
    }

    public var recipientSummary: String {
        let names = recipients.compactMap { $0.fullName }.filter { !$0.isEmpty }
        if !names.isEmpty {
            return names.joined(separator: ", ")
        }
        return senderName
    }
}
