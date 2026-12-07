// szkolny-ios/Sources/SzkolnyCore/Networking/EdziennikProvider.swift

import Foundation

public struct SyncProgress: Sendable {
    public let stepMessage: String
    public let progress: Double

    public init(stepMessage: String, progress: Double) {
        self.stepMessage = stepMessage
        self.progress = progress
    }
}

public enum UserActionChallenge: Sendable, Equatable {
    case recaptcha(siteKey: String, referer: String, userAgent: String)
}

public struct LoginCredentials: Sendable {
    public let mode: LoginMode
    public let email: String
    public let password: String
    public let code: String
    public let pin: String
    public let recaptchaToken: String?

    public init(
        mode: LoginMode,
        email: String = "",
        password: String = "",
        code: String = "",
        pin: String = "",
        recaptchaToken: String? = nil
    ) {
        self.mode = mode
        self.email = email
        self.password = password
        self.code = code
        self.pin = pin
        self.recaptchaToken = recaptchaToken
    }
}

public struct SyncResult: Sendable {
    public let profile: ProfileRecord
    public let notifications: [AppNotificationRecord]

    public init(profile: ProfileRecord, notifications: [AppNotificationRecord]) {
        self.profile = profile
        self.notifications = notifications
    }
}

public protocol EdziennikProvider: Sendable {
    func firstLogin(credentials: LoginCredentials) async throws -> (loginStore: LoginStoreRecord, profiles: [ProfileRecord])
    func sync(
        profile: ProfileRecord,
        features: Set<FeatureType>?,
        weekStart: SchoolDate?,
        onProgress: (@Sendable (SyncProgress) -> Void)?
    ) async throws -> SyncResult
    func getMessage(profile: ProfileRecord, message: MessageFull) async throws -> MessageFull
    func getRecipientList(profile: ProfileRecord) async throws -> [TeacherRecord]
    func sendMessage(profile: ProfileRecord, recipients: [TeacherRecord], subject: String, text: String) async throws -> MessageFull?
    func getEventDetails(profile: ProfileRecord, event: EventFull) async throws -> EventFull
    func markAnnouncementRead(profile: ProfileRecord, announcement: AnnouncementFull) async throws -> AnnouncementFull
    func markAllAnnouncementsRead(profile: ProfileRecord) async throws
    func downloadMessageAttachment(profile: ProfileRecord, message: MessageRecord, attachment: AttachmentInfo, destinationDirectory: URL) async throws -> URL
    func downloadHomeworkAttachment(profile: ProfileRecord, event: EventFull, attachment: AttachmentInfo, destinationDirectory: URL) async throws -> URL
}
