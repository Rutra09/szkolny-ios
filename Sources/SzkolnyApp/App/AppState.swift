// szkolny-ios/Sources/SzkolnyApp/App/AppState.swift

import Foundation
import Observation
import SzkolnyCore

@MainActor
@Observable
public final class AppState {
    public let db: AppDatabase
    public let secrets: any SecretStorage
    public let settings: SettingsStore
    public let profileRepo: ProfileRepository
    public let gradeRepo: GradeRepository
    public let timetableRepo: TimetableRepository
    public let agendaRepo: AgendaRepository
    public let attendanceRepo: AttendanceRepository
    public let behaviourRepo: BehaviourRepository
    public let messageRepo: MessageRepository
    public let schoolMetaRepo: SchoolMetaRepository
    public let userContentRepo: UserContentRepository
    public let gradesManager: GradesManager
    public let timetableManager: TimetableManager
    public let attendanceManager: AttendanceManager

    public let syncCoordinator: SyncCoordinator
    public let notificationService: NotificationService

    public var profiles: [ProfileRecord] = []
    public var activeProfile: ProfileRecord?
    public var selectedNavTarget: NavTarget = .home
    public var unseenCounts: [MetadataType: Int] = [:]
    public var isSyncing: Bool = false
    public var syncProgress: SyncProgress?
    public var lastErrorMessage: String?
    public var activeChallenge: UserActionChallenge?
    public var dataVersion: Int = 0
    public var showLoginSheet: Bool = false
    public var showSearchSheet: Bool = false
    public var showProfileSwitcher: Bool = false
    public var showLogsSheet: Bool = false

    private let httpClient: any HTTPClientProtocol
    private var challengeContinuation: CheckedContinuation<String?, Never>?

    public init(
        db: AppDatabase? = nil,
        secrets: any SecretStorage = KeychainSecretStorage(),
        settings: SettingsStore = SettingsStore(),
        httpClient: any HTTPClientProtocol = URLSessionHTTPClient()
    ) {
        let resolvedDB: AppDatabase
        var startupError: String?
        if let db {
            resolvedDB = db
        } else {
            do {
                resolvedDB = try AppDatabase.openOnDisk()
            } catch {
                startupError = "Nie udało się otworzyć bazy danych: \(error.localizedDescription)"
                resolvedDB = try! AppDatabase.inMemory()
            }
        }

        self.db = resolvedDB
        self.secrets = secrets
        self.settings = settings
        self.httpClient = httpClient

        self.profileRepo = ProfileRepository(db: resolvedDB)
        self.gradeRepo = GradeRepository(db: resolvedDB)
        self.timetableRepo = TimetableRepository(db: resolvedDB)
        self.agendaRepo = AgendaRepository(db: resolvedDB)
        self.attendanceRepo = AttendanceRepository(db: resolvedDB)
        self.behaviourRepo = BehaviourRepository(db: resolvedDB)
        self.messageRepo = MessageRepository(db: resolvedDB)
        self.schoolMetaRepo = SchoolMetaRepository(db: resolvedDB)
        self.userContentRepo = UserContentRepository(db: resolvedDB)

        self.gradesManager = GradesManager()
        self.timetableManager = TimetableManager()
        self.attendanceManager = AttendanceManager()

        let notifService = NotificationService()
        self.notificationService = notifService
        self.syncCoordinator = SyncCoordinator(notificationService: notifService)
        self.lastErrorMessage = startupError

        self.syncCoordinator.bind(to: self)
        reloadProfiles()
    }

    public func makeProvider() -> any EdziennikProvider {
        LibrusProvider(
            db: db,
            secrets: secrets,
            http: httpClient,
            challengeHandler: { [weak self] challenge in
                guard let self else { return nil }
                return await self.requestChallenge(challenge)
            }
        )
    }

    public func reloadProfiles() {
        do {
            let loaded = try profileRepo.activeProfiles()
            profiles = loaded
            if let current = loaded.first(where: { $0.id == settings.activeProfileId }) {
                activeProfile = current
            } else {
                activeProfile = loaded.first
                settings.activeProfileId = activeProfile?.id ?? 0
            }
        } catch {
            lastErrorMessage = "Nie udało się wczytać profili: \(error.localizedDescription)"
            profiles = []
            activeProfile = nil
        }
        refreshBadges()
    }

    public func selectProfile(_ profile: ProfileRecord) {
        activeProfile = profile
        settings.activeProfileId = profile.id
        notifyDataChanged()
    }

    public func refreshBadges() {
        guard let profileId = activeProfile?.id else {
            unseenCounts = [:]
            return
        }
        do {
            let counts = try userContentRepo.unseenCounts(profileId: profileId)
            unseenCounts = counts
            let total = counts.values.reduce(0, +)
            Task {
                await notificationService.updateAppBadge(count: total)
            }
        } catch {
            unseenCounts = [:]
        }
    }

    public func notifyDataChanged() {
        dataVersion &+= 1
        refreshBadges()
    }

    public func syncActiveProfile(
        features: Set<FeatureType>? = nil,
        weekStart: SchoolDate? = nil
    ) async {
        guard let profile = activeProfile else { return }
        await syncCoordinator.sync(profile: profile, features: features, weekStart: weekStart)
    }

    public func syncAllProfiles() async {
        await syncCoordinator.syncAllProfiles()
    }

    public func markEverythingAsRead() async {
        guard let profile = activeProfile else { return }
        do {
            try userContentRepo.markAllSeen(profileId: profile.id)
            notifyDataChanged()
        } catch {
            DiagnosticLogStore.shared.error("AppState", "markEverythingAsRead failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
        }
    }

    public func markSectionAsRead(_ types: [MetadataType]) async {
        guard let profile = activeProfile else { return }
        do {
            try userContentRepo.markAllSeen(profileId: profile.id, thingTypes: types)
            notifyDataChanged()
        } catch {
            DiagnosticLogStore.shared.error("AppState", "markSectionAsRead failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
        }
    }

    public func completeChallenge(token: String?) {
        activeChallenge = nil
        let continuation = challengeContinuation
        challengeContinuation = nil
        continuation?.resume(returning: token)
    }

    private func requestChallenge(_ challenge: UserActionChallenge) async -> String? {
        if let existing = challengeContinuation {
            existing.resume(returning: nil)
            challengeContinuation = nil
        }
        activeChallenge = challenge
        return await withCheckedContinuation { continuation in
            challengeContinuation = continuation
        }
    }

    public func loadMessageBody(_ message: MessageFull) async -> MessageFull {
        guard let profile = activeProfile else { return message }
        if !message.seen {
            try? messageRepo.markSeen(profileId: profile.id, messageId: message.id)
            notifyDataChanged()
        }
        if let body = message.message.body, !body.isEmpty {
            return message
        }
        do {
            let provider = makeProvider()
            let updated = try await provider.getMessage(profile: profile, message: message)
            try? messageRepo.markSeen(profileId: profile.id, messageId: message.id)
            notifyDataChanged()
            return updated
        } catch {
            lastErrorMessage = error.localizedDescription
            return message
        }
    }

    public func loadRecipients() async -> [TeacherRecord] {
        guard let profile = activeProfile else { return [] }
        do {
            let provider = makeProvider()
            let list = try await provider.getRecipientList(profile: profile)
            if !list.isEmpty {
                notifyDataChanged()
                return list
            }
        } catch {
            DiagnosticLogStore.shared.error("AppState", "loadRecipients failed: \(error.localizedDescription)")
            let cached = (try? schoolMetaRepo.teachers(profileId: profile.id)) ?? []
            if !cached.isEmpty {
                return cached
            }
            lastErrorMessage = error.localizedDescription
            return []
        }
        return (try? schoolMetaRepo.teachers(profileId: profile.id)) ?? []
    }

    public func sendMessage(
        recipients: [TeacherRecord],
        subject: String,
        text: String
    ) async -> Bool {
        guard let profile = activeProfile else { return false }
        do {
            let provider = makeProvider()
            _ = try await provider.sendMessage(
                profile: profile,
                recipients: recipients,
                subject: subject,
                text: text
            )
            notifyDataChanged()
            return true
        } catch {
            DiagnosticLogStore.shared.error("AppState", "sendMessage failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    public func loadHomeworkDetails(_ event: EventFull) async -> EventFull {
        guard let profile = activeProfile else { return event }
        if !event.seen {
            try? agendaRepo.markSeen(
                profileId: profile.id,
                eventId: event.id,
                isHomework: event.event.isHomework
            )
            notifyDataChanged()
        }
        if event.event.isDownloaded && !(event.event.homeworkBody ?? "").isEmpty {
            return event
        }
        do {
            let provider = makeProvider()
            let updated = try await provider.getEventDetails(profile: profile, event: event)
            notifyDataChanged()
            return updated
        } catch {
            DiagnosticLogStore.shared.error("AppState", "loadHomeworkDetails failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
            return event
        }
    }

    public func markAnnouncementRead(_ announcement: AnnouncementFull) async {
        guard let profile = activeProfile else { return }
        if !announcement.seen {
            try? behaviourRepo.markAnnouncementSeen(profileId: profile.id, announcementId: announcement.id)
            notifyDataChanged()
        }
        do {
            let provider = makeProvider()
            _ = try await provider.markAnnouncementRead(profile: profile, announcement: announcement)
        } catch {
            // Local read state already updated; keep UI responsive
        }
    }

    public func markAllAnnouncementsRead() async {
        guard let profile = activeProfile else { return }
        try? behaviourRepo.markAllAnnouncementsSeen(profileId: profile.id)
        notifyDataChanged()
        do {
            let provider = makeProvider()
            try await provider.markAllAnnouncementsRead(profile: profile)
        } catch {
            DiagnosticLogStore.shared.error("AppState", "markAllAnnouncementsRead failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
        }
    }

    public func downloadMessageAttachment(
        message: MessageRecord,
        attachment: AttachmentInfo
    ) async -> URL? {
        guard let profile = activeProfile else { return nil }
        let destDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SzkolnyAttachments/\(profile.id)/msg_\(message.id)", isDirectory: true)
        do {
            let provider = makeProvider()
            return try await provider.downloadMessageAttachment(
                profile: profile,
                message: message,
                attachment: attachment,
                destinationDirectory: destDir
            )
        } catch {
            DiagnosticLogStore.shared.error("AppState", "downloadMessageAttachment failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
            return nil
        }
    }

    public func downloadHomeworkAttachment(
        event: EventFull,
        attachment: AttachmentInfo
    ) async -> URL? {
        guard let profile = activeProfile else { return nil }
        let destDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SzkolnyAttachments/\(profile.id)/hw_\(event.id)", isDirectory: true)
        do {
            let provider = makeProvider()
            return try await provider.downloadHomeworkAttachment(
                profile: profile,
                event: event,
                attachment: attachment,
                destinationDirectory: destDir
            )
        } catch {
            DiagnosticLogStore.shared.error("AppState", "downloadHomeworkAttachment failed: \(error.localizedDescription)")
            lastErrorMessage = error.localizedDescription
            return nil
        }
    }

    public func scheduleBackgroundSync() {
        syncCoordinator.scheduleBackgroundRefresh(intervalMinutes: settings.syncIntervalMinutes)
    }
}
