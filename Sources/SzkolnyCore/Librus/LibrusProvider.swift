// szkolny-ios/Sources/SzkolnyCore/Librus/LibrusProvider.swift

import Foundation

public final class LibrusProvider: EdziennikProvider, @unchecked Sendable {
    private let db: AppDatabase
    private let secrets: any SecretStorage
    private let http: any HTTPClientProtocol
    private let challengeHandler: (@Sendable (UserActionChallenge) async throws -> String?)?

    public init(
        db: AppDatabase,
        secrets: any SecretStorage = KeychainSecretStorage(),
        http: any HTTPClientProtocol = URLSessionHTTPClient(),
        challengeHandler: (@Sendable (UserActionChallenge) async throws -> String?)? = nil
    ) {
        self.db = db
        self.secrets = secrets
        self.http = http
        self.challengeHandler = challengeHandler
    }

    // MARK: - First Login

    public func firstLogin(credentials: LoginCredentials) async throws -> (loginStore: LoginStoreRecord, profiles: [ProfileRecord]) {
        let profileRepo = ProfileRepository(db: db)
        let storeId = try profileRepo.nextLoginStoreID()
        var nextProfileId = try profileRepo.nextProfileID()

        let loginStore = LoginStoreRecord(id: storeId, type: .librus, mode: credentials.mode)
        let session = LibrusSessionData(loginStore: loginStore, profile: nil, secrets: secrets, db: nil)
        if let recaptcha = credentials.recaptchaToken, !recaptcha.isEmpty {
            session.recaptchaCode = recaptcha
            session.recaptchaTimeMillis = Int64(Date().timeIntervalSince1970 * 1000)
        }

        switch credentials.mode {
        case .librusEmail:
            session.portalEmail = credentials.email
            session.portalPassword = credentials.password
            try await LibrusPortalAuth.authenticate(session: session, http: http, challengeHandler: challengeHandler)

            let portalClient = LibrusPortalClient(http: http)
            let (_, json, response) = try await portalClient.portalGet(
                tag: "LibrusFirstLogin",
                path: LibrusConstants.portalAccountsPath,
                accessToken: session.portalAccessToken
            )

            guard let accounts = LibrusJSON.array(json, "accounts") else {
                return (session.loginStore, [])
            }
            let lastMod = LibrusJSON.int64(json, "lastModification") ?? response.dateHeaderUnix

            var profiles: [ProfileRecord] = []
            for account in accounts {
                if let state = LibrusJSON.string(account, "state") {
                    if state == "requiring_an_action" {
                        throw ApiError(tag: "LibrusFirstLogin", code: .librusPortalSynergiaDisconnected, statusCode: response.statusCode, responseSnippet: response.text)
                    } else if state == "need-activation" {
                        throw ApiError(tag: "LibrusFirstLogin", code: .loginLibrusPortalNotActivated, statusCode: response.statusCode, responseSnippet: response.text)
                    }
                }

                guard LibrusJSON.int(account, "id") != nil,
                      let login = LibrusJSON.string(account, "login"),
                      let accessToken = LibrusJSON.string(account, "accessToken") else {
                    continue
                }
                let isParent = LibrusJSON.string(account, "group") == "parent"
                let studentNameLong = TextUtilities.fixName(LibrusJSON.string(account, "studentName"))
                let studentNameShort = TextUtilities.shortName(from: studentNameLong)
                let tokenExpiry = lastMod + LibrusConstants.daySeconds

                var profile = ProfileRecord(
                    id: nextProfileId,
                    loginStoreId: storeId,
                    loginStoreType: .librus,
                    name: studentNameLong,
                    subname: credentials.email,
                    studentNameLong: studentNameLong,
                    studentNameShort: studentNameShort,
                    accountName: isParent ? studentNameLong : nil
                )
                nextProfileId += 1

                if let accId = LibrusJSON.int(account, "id") {
                    profile.setStudentValue(String(accId), forKey: "accountId")
                }
                profile.setStudentValue(login, forKey: "accountLogin")
                profile.setStudentValue(String(tokenExpiry), forKey: "accountTokenTime")

                session.profile = profile
                session.apiLogin = login
                session.apiAccessToken = accessToken
                session.apiTokenExpiryTime = tokenExpiry
                if let finalProfile = session.profile {
                    profiles.append(finalProfile)
                }
            }
            session.profile = nil
            return (session.loginStore, profiles)

        case .librusSynergia:
            session.apiLogin = credentials.email
            session.apiPassword = credentials.password
            try await LibrusApiAuth.authenticate(session: session, http: http)
            return try await buildDirectProfile(session: session, storeId: storeId, profileId: nextProfileId)

        case .librusJst:
            session.apiCode = credentials.code
            session.apiPin = credentials.pin
            try await LibrusApiAuth.authenticate(session: session, http: http)
            return try await buildDirectProfile(session: session, storeId: storeId, profileId: nextProfileId)
        }
    }

    private func buildDirectProfile(
        session: LibrusSessionData,
        storeId: Int,
        profileId: Int
    ) async throws -> (loginStore: LoginStoreRecord, profiles: [ProfileRecord]) {
        let apiClient = LibrusApiClient(http: http)
        let (_, json, _) = try await apiClient.apiGet(tag: "LibrusFirstLogin", endpoint: "Me", accessToken: session.apiAccessToken)
        let me = LibrusJSON.dict(json, "Me")
        let account = LibrusJSON.dict(me, "Account")
        let user = LibrusJSON.dict(me, "User")

        let login = LibrusJSON.string(account, "Login") ?? session.apiLogin ?? ""
        let groupId = LibrusJSON.int(account, "GroupId") ?? 0
        let isParent = (5...6).contains(groupId)
        let studentNameLong = TextUtilities.buildFullName(
            first: LibrusJSON.string(user, "FirstName"),
            last: LibrusJSON.string(user, "LastName")
        )
        let studentNameShort = TextUtilities.shortName(from: studentNameLong)
        let accountNameLong = isParent
            ? TextUtilities.buildFullName(first: LibrusJSON.string(account, "FirstName"), last: LibrusJSON.string(account, "LastName"))
            : nil

        var profile = ProfileRecord(
            id: profileId,
            loginStoreId: storeId,
            loginStoreType: .librus,
            name: studentNameLong.isEmpty ? login : studentNameLong,
            subname: login,
            studentNameLong: studentNameLong.isEmpty ? login : studentNameLong,
            studentNameShort: studentNameShort.isEmpty ? login : studentNameShort,
            accountName: (accountNameLong?.isEmpty == true) ? nil : accountNameLong
        )

        let isPremium = (LibrusJSON.bool(account, "IsPremium") == true) || (LibrusJSON.bool(account, "IsPremiumDemo") == true)
        profile.setStudentValue(isPremium ? "true" : "false", forKey: "isPremium")
        if let accId = LibrusJSON.int(account, "Id") {
            profile.setStudentValue(String(accId), forKey: "accountId")
        }

        // Copy pending store-scoped secrets onto the concrete profile ID
        session.copyPendingSecretsToProfile(profile)
        session.profile = profile
        session.apiLogin = session.apiLogin ?? login
        let finalProfile = session.profile ?? profile
        return (session.loginStore, [finalProfile])
    }

    // MARK: - Full / Targeted Sync

    public func sync(
        profile: ProfileRecord,
        features: Set<FeatureType>?,
        weekStart: SchoolDate?,
        onProgress: (@Sendable (SyncProgress) -> Void)?
    ) async throws -> SyncResult {
        let session = try await makeSession(for: profile)
        session.prepare(featureTypes: features, weekStart: weekStart, in: db)

        var seenErrorCodes: Set<ApiErrorCode> = []
        var completedCount = 0
        var succeededEndpointCount = 0
        var skippedCount = 0
        var lastSkippedOptionalError: ApiError?
        var unavailableMethods: Set<LoginMethod> = []
        var endpointsQueue = session.targetEndpoints
        let initialQueueCount = endpointsQueue.count

        DiagnosticLogStore.shared.info(
            "LibrusSync",
            "Start sync profileId=\(profile.id) mode=\(session.loginStore.mode.rawValue) endpoints=\(endpointsQueue.count)"
        )

        while true {
            do {
                while !endpointsQueue.isEmpty {
                    try Task.checkCancellation()
                    let next = endpointsQueue.removeFirst()

                    if shouldSkipDisabledFeatureEndpoint(next.id, session: session) {
                        DiagnosticLogStore.shared.info("LibrusSync", "Skip disabled \(next.id)")
                        skippedCount += 1
                        completedCount += 1
                        continue
                    }

                    let requiredMethod = Self.requiredLoginMethod(for: next.id)
                    if unavailableMethods.contains(requiredMethod) {
                        DiagnosticLogStore.shared.info("LibrusSync", "Skip \(next.id) (method \(requiredMethod) unavailable)")
                        skippedCount += 1
                        completedCount += 1
                        continue
                    }

                    let authMethods = Self.authChain(for: requiredMethod, loginMode: session.loginStore.mode)
                    let total = max(1, completedCount + endpointsQueue.count + 1)

                    do {
                        for method in authMethods {
                            try Task.checkCancellation()
                            if unavailableMethods.contains(method) {
                                throw ApiError(tag: "LibrusSync", code: .loginMethodNotSatisfied)
                            }
                            if !session.satisfiedMethods.contains(method) {
                                onProgress?(SyncProgress(
                                    stepMessage: progressTitle(for: method),
                                    progress: Double(completedCount) / Double(total)
                                ))
                                DiagnosticLogStore.shared.info("LibrusSync", "Authenticating \(method) for \(next.id)")
                                try await authenticate(method: method, session: session)
                            }
                        }
                    } catch let authErr as ApiError {
                        let willRetry = !seenErrorCodes.contains(authErr.code) && Self.isRetryableErrorCode(authErr.code)
                        if !willRetry,
                           (requiredMethod == .librusSynergia || requiredMethod == .librusMessages),
                           Self.isSoftUnavailableAuthError(authErr) {
                            DiagnosticLogStore.shared.warning(
                                "LibrusSync",
                                "Method \(requiredMethod) failed for \(next.id): \(authErr.errorDescription ?? "\(authErr.code)") — skipping remaining \(requiredMethod) endpoints"
                            )
                            unavailableMethods.insert(requiredMethod)
                            if requiredMethod == .librusSynergia {
                                unavailableMethods.insert(.librusMessages)
                            }
                            lastSkippedOptionalError = authErr
                            skippedCount += 1
                            completedCount += 1
                            continue
                        }
                        endpointsQueue.insert(next, at: 0)
                        throw authErr
                    }

                    onProgress?(SyncProgress(
                        stepMessage: next.id.progressTitlePL,
                        progress: Double(completedCount) / Double(total)
                    ))

                    do {
                        try await executeEndpoint(next.id, session: session)
                        succeededEndpointCount += 1
                    } catch let err as ApiError {
                        if err.code == .librusApiTimetableNotPublic {
                            session.timetableNotPublic = true
                            DiagnosticLogStore.shared.info("LibrusSync", "Timetable not public; continuing")
                            skippedCount += 1
                            completedCount += 1
                            continue
                        }
                        if err.code == .librusApiLuckyNumberNotActive
                            || err.code == .librusApiNotesNotActive
                            || err.code == .librusApiDeviceRegistered {
                            DiagnosticLogStore.shared.info("LibrusSync", "Module not active on \(next.id): \(err.code)")
                            skippedCount += 1
                            completedCount += 1
                            continue
                        }
                        if next.id == .apiClassrooms && err.statusCode == 500 {
                            DiagnosticLogStore.shared.warning("LibrusSync", "Skipping Classrooms after HTTP 500")
                            skippedCount += 1
                            completedCount += 1
                            continue
                        }

                        let willRetry = !seenErrorCodes.contains(err.code) && Self.isRetryableErrorCode(err.code)
                        if willRetry {
                            DiagnosticLogStore.shared.warning(
                                "LibrusSync",
                                "Retrying auth after \(next.id) error: \(err.errorDescription ?? "\(err.code)")"
                            )
                            endpointsQueue.insert(next, at: 0)
                            throw err
                        }

                        if Self.isOptionalEndpoint(next.id) && Self.isSkippableOptionalError(err) {
                            DiagnosticLogStore.shared.warning(
                                "LibrusSync",
                                "Skipping optional endpoint \(next.id): \(err.errorDescription ?? "\(err.code)")"
                            )
                            lastSkippedOptionalError = err
                            skippedCount += 1
                            completedCount += 1
                            continue
                        }

                        endpointsQueue.insert(next, at: 0)
                        throw err
                    }
                    completedCount += 1
                }

                break
            } catch let err as ApiError {
                do {
                    try await handleRetryableError(err, session: session, seenErrorCodes: &seenErrorCodes)
                } catch {
                    DiagnosticLogStore.shared.error(
                        "LibrusSync",
                        "Sync aborted profileId=\(profile.id) succeeded=\(succeededEndpointCount) error=\(error.localizedDescription)"
                    )
                    if succeededEndpointCount > 0 {
                        _ = try? session.saveData(to: db)
                    }
                    throw error
                }
            }
        }

        if initialQueueCount > 0 && succeededEndpointCount == 0, let lastSkippedOptionalError {
            DiagnosticLogStore.shared.error(
                "LibrusSync",
                "Sync finished with 0 succeeded endpoints; surfacing skipped error: \(lastSkippedOptionalError.localizedDescription)"
            )
            throw lastSkippedOptionalError
        }

        let notifications = try session.saveData(to: db)
        let updatedProfile = session.profile ?? profile
        DiagnosticLogStore.shared.info(
            "LibrusSync",
            "Sync completed profileId=\(profile.id) succeeded=\(succeededEndpointCount) skipped=\(skippedCount) notifications=\(notifications.count)"
        )
        onProgress?(SyncProgress(stepMessage: "Gotowe", progress: 1.0))
        return SyncResult(profile: updatedProfile, notifications: notifications)
    }

    // MARK: - Interactive Operations

    public func getMessage(profile: ProfileRecord, message: MessageFull) async throws -> MessageFull {
        let session = try await makeSession(for: profile)
        let result: MessageFull = try await withRetryLoop(session: session, targetMethod: .librusMessages) {
            if session.messagesLoginSuccessful && session.satisfiedMethods.contains(.librusMessages) {
                return try await LibrusMessagesEndpoints.fetchMessageDetail(
                    session: session,
                    client: LibrusMessagesClient(http: self.http),
                    message: message
                )
            } else {
                return try await LibrusSynergiaEndpoints.fetchMessageDetail(
                    session: session,
                    client: LibrusSynergiaClient(http: self.http),
                    message: message
                )
            }
        }
        _ = try session.saveData(to: db)
        return result
    }

    public func getRecipientList(profile: ProfileRecord) async throws -> [TeacherRecord] {
        let session = try await makeSession(for: profile)
        let result: [TeacherRecord] = try await withRetryLoop(session: session, targetMethod: .librusMessages) {
            try await LibrusMessagesEndpoints.fetchRecipientList(
                session: session,
                client: LibrusMessagesClient(http: self.http)
            )
        }
        _ = try session.saveData(to: db)
        return result
    }

    public func sendMessage(
        profile: ProfileRecord,
        recipients: [TeacherRecord],
        subject: String,
        text: String
    ) async throws -> MessageFull? {
        let session = try await makeSession(for: profile)
        let result: MessageFull? = try await withRetryLoop(session: session, targetMethod: .librusMessages) {
            try await LibrusMessagesEndpoints.sendMessage(
                session: session,
                client: LibrusMessagesClient(http: self.http),
                recipients: recipients,
                subject: subject,
                text: text
            )
        }
        _ = try session.saveData(to: db)
        return result
    }

    public func getEventDetails(profile: ProfileRecord, event: EventFull) async throws -> EventFull {
        let session = try await makeSession(for: profile)
        let result: EventFull = try await withRetryLoop(session: session, targetMethod: .librusSynergia) {
            try await LibrusSynergiaEndpoints.fetchHomeworkDetail(
                session: session,
                client: LibrusSynergiaClient(http: self.http),
                event: event
            )
        }
        _ = try session.saveData(to: db)
        return result
    }

    public func markAnnouncementRead(profile: ProfileRecord, announcement: AnnouncementFull) async throws -> AnnouncementFull {
        let session = try await makeSession(for: profile)
        let result: AnnouncementFull = try await withRetryLoop(session: session, targetMethod: .librusApi) {
            try await LibrusBehaviourEndpoints.markAnnouncementAsRead(
                session: session,
                client: LibrusApiClient(http: self.http),
                announcement: announcement
            )
        }
        _ = try session.saveData(to: db)
        return result
    }

    public func markAllAnnouncementsRead(profile: ProfileRecord) async throws {
        let session = try await makeSession(for: profile)
        try await withRetryLoop(session: session, targetMethod: .librusSynergia) {
            try await LibrusSynergiaEndpoints.markAllAnnouncementsAsRead(
                session: session,
                client: LibrusSynergiaClient(http: self.http),
                db: self.db
            )
        }
        _ = try session.saveData(to: db)
    }

    public func downloadMessageAttachment(
        profile: ProfileRecord,
        message: MessageRecord,
        attachment: AttachmentInfo,
        destinationDirectory: URL
    ) async throws -> URL {
        let session = try await makeSession(for: profile)
        let safeName = attachment.name.isEmpty ? "zalacznik_\(attachment.id)" : (attachment.name as NSString).lastPathComponent
        let destURL = destinationDirectory.appendingPathComponent(safeName)

        return try await withRetryLoop(session: session, targetMethod: .librusMessages) {
            let messagesClient = LibrusMessagesClient(http: self.http)
            if session.messagesLoginSuccessful && session.satisfiedMethods.contains(.librusMessages) {
                return try await LibrusMessagesEndpoints.downloadAttachment(
                    session: session,
                    client: messagesClient,
                    messageId: message.id,
                    attachmentId: attachment.id,
                    destinationURL: destURL
                )
            } else {
                return try await LibrusSynergiaEndpoints.downloadMessageAttachment(
                    client: LibrusSynergiaClient(http: self.http),
                    messagesClient: messagesClient,
                    messageId: message.id,
                    attachmentId: attachment.id,
                    destinationURL: destURL
                )
            }
        }
    }

    public func downloadHomeworkAttachment(
        profile: ProfileRecord,
        event: EventFull,
        attachment: AttachmentInfo,
        destinationDirectory: URL
    ) async throws -> URL {
        let session = try await makeSession(for: profile)
        let safeName = attachment.name.isEmpty ? "zadanie_\(attachment.id)" : (attachment.name as NSString).lastPathComponent
        let destURL = destinationDirectory.appendingPathComponent(safeName)

        return try await withRetryLoop(session: session, targetMethod: .librusSynergia) {
            try await LibrusSynergiaEndpoints.downloadHomeworkAttachment(
                client: LibrusSynergiaClient(http: self.http),
                messagesClient: LibrusMessagesClient(http: self.http),
                attachmentId: attachment.id,
                destinationURL: destURL
            )
        }
    }

    // MARK: - Internal Orchestration & Single-Retry Error Loop

    private func makeSession(for profile: ProfileRecord) async throws -> LibrusSessionData {
        let repo = ProfileRepository(db: db)
        let loginStore = try repo.loginStore(id: profile.loginStoreId)
            ?? LoginStoreRecord(id: profile.loginStoreId, type: .librus, mode: .librusSynergia)
        let session = LibrusSessionData(loginStore: loginStore, profile: profile, secrets: secrets, db: db)
        await session.satisfyLoginMethods(cookieStore: http.cookies)
        return session
    }

    private func withRetryLoop<T>(
        session: LibrusSessionData,
        targetMethod: LoginMethod,
        operation: () async throws -> T
    ) async throws -> T {
        session.prepareFor(loginMethod: targetMethod)
        var seenErrorCodes: Set<ApiErrorCode> = []

        while true {
            do {
                for method in session.targetLoginMethods {
                    if !session.satisfiedMethods.contains(method) {
                        try await authenticate(method: method, session: session)
                    }
                }
                return try await operation()
            } catch let err as ApiError {
                try await handleRetryableError(err, session: session, seenErrorCodes: &seenErrorCodes)
            }
        }
    }

    private func authenticate(method: LoginMethod, session: LibrusSessionData) async throws {
        switch method {
        case .librusPortal:
            try await LibrusPortalAuth.authenticate(session: session, http: http, challengeHandler: challengeHandler)
        case .librusApi:
            try await LibrusApiAuth.authenticate(session: session, http: http)
        case .librusSynergia:
            try await LibrusSynergiaAuth.authenticate(session: session, http: http)
        case .librusMessages:
            try await LibrusMessagesAuth.authenticate(session: session, http: http)
        }
    }

    private func handleRetryableError(
        _ error: ApiError,
        session: LibrusSessionData,
        seenErrorCodes: inout Set<ApiErrorCode>
    ) async throws {
        if seenErrorCodes.contains(error.code) {
            throw error
        }
        seenErrorCodes.insert(error.code)

        switch error.code {
        case .librusPortalAccessDenied:
            session.satisfiedMethods.remove(.librusPortal)
            session.portalTokenExpiryTime = 0
            session.prepareFor(loginMethod: .librusPortal)

        case .librusApiAccessDenied, .librusApiTokenExpired:
            session.satisfiedMethods.remove(.librusApi)
            session.apiTokenExpiryTime = 0
            session.prepareFor(loginMethod: .librusApi)

        case .librusSynergiaAccessDenied:
            session.satisfiedMethods.remove(.librusSynergia)
            session.synergiaSessionIdExpiryTime = 0
            session.prepareFor(loginMethod: .librusSynergia)

        case .librusMessagesAccessDenied:
            session.satisfiedMethods.remove(.librusMessages)
            session.messagesSessionIdExpiryTime = 0
            session.prepareFor(loginMethod: .librusMessages)

        case .loginLibrusPortalNoCode,
             .loginLibrusPortalCsrfMissing,
             .loginLibrusPortalCsrfExpired,
             .loginLibrusPortalCodeRevoked,
             .loginLibrusPortalCodeExpired:
            session.satisfiedMethods.remove(.librusPortal)
            session.prepareFor(loginMethod: .librusPortal)

        case .loginLibrusPortalNoRefresh,
             .loginLibrusPortalRefreshRevoked,
             .loginLibrusPortalRefreshInvalid:
            session.portalRefreshToken = nil
            session.satisfiedMethods.remove(.librusPortal)
            session.prepareFor(loginMethod: .librusPortal)

        case .loginLibrusSynergiaTokenInvalid,
             .loginLibrusSynergiaNoToken,
             .loginLibrusSynergiaNoSessionId:
            session.satisfiedMethods.remove(.librusSynergia)
            session.prepareFor(loginMethod: .librusSynergia)

        case .loginLibrusMessagesNoSessionId:
            session.satisfiedMethods.remove(.librusMessages)
            session.prepareFor(loginMethod: .librusMessages)

        default:
            throw error
        }
    }

    private func executeEndpoint(_ endpointId: LibrusEndpointID, session: LibrusSessionData) async throws {
        let apiClient = LibrusApiClient(http: http)
        let synergiaClient = LibrusSynergiaClient(http: http)
        let messagesClient = LibrusMessagesClient(http: http)

        switch endpointId {
        case .apiMe, .apiSchools, .apiUnits, .apiClasses, .apiVirtualClasses,
             .apiUsers, .apiSubjects, .apiClassrooms, .apiLessons, .apiLuckyNumber:
            try await LibrusCoreEndpoints.fetch(endpointId: endpointId, session: session, client: apiClient, db: db)

        case .apiTimetables:
            try await LibrusTimetableEndpoints.fetch(session: session, client: apiClient, db: db)

        case .apiNormalGradeCategories, .apiPointGradeCategories, .apiDescriptiveGradeCategories,
             .apiTextGradeCategories, .apiBehaviourGradeCategories, .apiNormalGradeComments,
             .apiBehaviourGradeComments, .apiNormalGrades, .apiPointGrades,
             .apiDescriptiveGrades, .apiTextGrades, .apiBehaviourGrades:
            try await LibrusGradesEndpoints.fetch(endpointId: endpointId, session: session, client: apiClient)

        case .apiEventTypes, .apiEvents, .apiHomework, .apiPtMeetings, .apiTeacherFreeDays:
            try await LibrusAgendaEndpoints.fetch(endpointId: endpointId, session: session, client: apiClient, db: db)

        case .apiAttendanceTypes, .apiAttendances:
            try await LibrusAttendanceEndpoints.fetch(endpointId: endpointId, session: session, client: apiClient, db: db)

        case .apiNoticeTypes, .apiNotices, .apiAnnouncements:
            try await LibrusBehaviourEndpoints.fetch(endpointId: endpointId, session: session, client: apiClient, db: db)

        case .synergiaInfo:
            try await LibrusSynergiaEndpoints.fetchInfo(session: session, client: synergiaClient)

        case .synergiaHomework:
            try await LibrusSynergiaEndpoints.fetchHomework(session: session, client: synergiaClient, db: db)

        case .synergiaMessagesReceived:
            try await LibrusSynergiaEndpoints.fetchMessages(session: session, client: synergiaClient, type: MessageRecord.typeReceived)

        case .synergiaMessagesSent:
            try await LibrusSynergiaEndpoints.fetchMessages(session: session, client: synergiaClient, type: MessageRecord.typeSent)

        case .messagesReceived:
            if session.messagesLoginSuccessful {
                try await LibrusMessagesEndpoints.fetchList(session: session, client: messagesClient, type: MessageRecord.typeReceived)
            } else {
                try await LibrusSynergiaEndpoints.fetchMessages(session: session, client: synergiaClient, type: MessageRecord.typeReceived)
            }

        case .messagesSent:
            if session.messagesLoginSuccessful {
                try await LibrusMessagesEndpoints.fetchList(session: session, client: messagesClient, type: MessageRecord.typeSent)
            } else {
                try await LibrusSynergiaEndpoints.fetchMessages(session: session, client: synergiaClient, type: MessageRecord.typeSent)
            }

        default:
            break
        }
    }

    private func progressTitle(for method: LoginMethod) -> String {
        switch method {
        case .librusPortal: return "Logowanie do Portalu Librus..."
        case .librusApi: return "Autoryzacja Librus API..."
        case .librusSynergia: return "Logowanie do Synergii..."
        case .librusMessages: return "Logowanie do Wiadomości..."
        }
    }

    private func shouldSkipDisabledFeatureEndpoint(_ endpointId: LibrusEndpointID, session: LibrusSessionData) -> Bool {
        switch endpointId {
        case .apiPointGradeCategories, .apiPointGrades:
            return !session.enablePointGrades
        case .apiDescriptiveGradeCategories, .apiDescriptiveTextGradeCategories,
             .apiDescriptiveGrades, .apiTextGrades, .apiDescriptiveTextGrades:
            return !session.enableDescriptiveGrades
        default:
            return false
        }
    }

    private static func requiredLoginMethod(for endpointId: LibrusEndpointID) -> LoginMethod {
        switch endpointId {
        case .synergiaInfo, .synergiaGrades, .synergiaHomework,
             .synergiaMessagesReceived, .synergiaMessagesSent:
            return .librusSynergia
        case .messagesReceived, .messagesSent, .messagesTrash:
            return .librusMessages
        default:
            return .librusApi
        }
    }

    private static func authChain(for method: LoginMethod, loginMode: LoginMode) -> [LoginMethod] {
        var reversed: [LoginMethod] = []
        var current: LoginMethod? = method
        while let m = current {
            reversed.append(m)
            if m == .librusApi && loginMode == .librusEmail {
                current = .librusPortal
            } else {
                current = m.requiredMethod
            }
        }
        return reversed.reversed()
    }

    private static func isRetryableErrorCode(_ code: ApiErrorCode) -> Bool {
        switch code {
        case .librusPortalAccessDenied,
             .librusApiAccessDenied,
             .librusApiTokenExpired,
             .librusSynergiaAccessDenied,
             .librusMessagesAccessDenied,
             .loginLibrusPortalNoCode,
             .loginLibrusPortalCsrfMissing,
             .loginLibrusPortalCsrfExpired,
             .loginLibrusPortalCodeRevoked,
             .loginLibrusPortalCodeExpired,
             .loginLibrusPortalNoRefresh,
             .loginLibrusPortalRefreshRevoked,
             .loginLibrusPortalRefreshInvalid,
             .loginLibrusSynergiaTokenInvalid,
             .loginLibrusSynergiaNoToken,
             .loginLibrusSynergiaNoSessionId,
             .loginLibrusMessagesNoSessionId:
            return true
        default:
            return false
        }
    }

    private static func isOptionalEndpoint(_ endpointId: LibrusEndpointID) -> Bool {
        switch endpointId {
        case .apiUnits,
             .apiVirtualClasses,
             .apiClassrooms,
             .apiTimetables,
             .apiSubstitutions,
             .apiPointGradeCategories,
             .apiDescriptiveGradeCategories,
             .apiTextGradeCategories,
             .apiDescriptiveTextGradeCategories,
             .apiBehaviourGradeCategories,
             .apiBehaviourGradeComments,
             .apiNormalGradeComments,
             .apiPointGrades,
             .apiDescriptiveGrades,
             .apiTextGrades,
             .apiDescriptiveTextGrades,
             .apiBehaviourGrades,
             .apiHomework,
             .apiLuckyNumber,
             .apiNoticeTypes,
             .apiNotices,
             .apiAnnouncements,
             .apiPtMeetings,
             .apiTeacherFreeDayTypes,
             .apiTeacherFreeDays,
             .apiSchoolFreeDays,
             .apiClassFreeDays,
             .synergiaInfo,
             .synergiaGrades,
             .synergiaHomework,
             .synergiaMessagesReceived,
             .synergiaMessagesSent,
             .messagesReceived,
             .messagesSent,
             .messagesTrash:
            return true
        case .apiMe,
             .apiSchools,
             .apiClasses,
             .apiUsers,
             .apiSubjects,
             .apiLessons,
             .apiNormalGradeCategories,
             .apiNormalGrades,
             .apiEventTypes,
             .apiEvents,
             .apiAttendanceTypes,
             .apiAttendances:
            return false
        }
    }

    private static func isSkippableOptionalError(_ error: ApiError) -> Bool {
        switch error.code {
        case .librusApiInsufficientScopes,
             .librusApiResourceAccessDenied,
             .librusApiResourceNotFound,
             .librusApiDataNotFound,
             .librusApiLuckyNumberNotActive,
             .librusApiNotesNotActive,
             .librusApiTimetableNotPublic,
             .librusApiDeviceRegistered,
             .librusSynergiaAccessDenied,
             .librusMessagesAccessDenied:
            return true
        default:
            return error.statusCode == 403 || error.statusCode == 404
        }
    }

    private static func isSoftUnavailableAuthError(_ error: ApiError) -> Bool {
        if isSkippableOptionalError(error) {
            return true
        }
        switch error.code {
        case .librusApiAccessDenied,
             .loginMethodNotSatisfied,
             .loginLibrusSynergiaNoToken,
             .loginLibrusSynergiaTokenInvalid,
             .loginLibrusSynergiaNoSessionId,
             .loginLibrusMessagesNoSessionId:
            return true
        default:
            return error.statusCode == 401 || error.statusCode == 403
        }
    }
}
