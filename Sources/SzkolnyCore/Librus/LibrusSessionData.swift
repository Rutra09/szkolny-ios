// szkolny-ios/Sources/SzkolnyCore/Librus/LibrusSessionData.swift

import Foundation
import GRDB

public enum DataRemoveModel: Sendable {
    case timetable(dateFrom: SchoolDate?, dateTo: SchoolDate?, isExtra: Bool = false)
    case grades(all: Bool = false, semester: Int? = nil, type: Int? = nil)
    case events(type: Int64? = nil, exceptType: Int64? = nil, exceptTypes: [Int64]? = nil)
    case attendance(dateFrom: SchoolDate)

    public func commit(profileId: Int, in db: Database, referenceToday: SchoolDate = .today()) throws {
        switch self {
        case let .timetable(dateFrom, dateTo, isExtra):
            if let dateFrom, let dateTo {
                try db.execute(
                    sql: """
                    UPDATE timetable SET keep = 0
                    WHERE profileId = ? AND isExtra = ? AND type != -1
                    AND ((type != 3 AND date >= ? AND date <= ?) OR ((type = 3 OR type = 1) AND oldDate >= ? AND oldDate <= ?))
                    """,
                    arguments: [profileId, isExtra, dateFrom.value, dateTo.value, dateFrom.value, dateTo.value]
                )
            } else if let dateFrom {
                try db.execute(
                    sql: """
                    UPDATE timetable SET keep = 0
                    WHERE profileId = ? AND isExtra = ? AND type != -1
                    AND ((type != 3 AND date >= ?) OR ((type = 3 OR type = 1) AND oldDate >= ?))
                    """,
                    arguments: [profileId, isExtra, dateFrom.value, dateFrom.value]
                )
            } else if let dateTo {
                try db.execute(
                    sql: """
                    UPDATE timetable SET keep = 0
                    WHERE profileId = ? AND isExtra = ? AND type != -1
                    AND ((type != 3 AND date <= ?) OR ((type = 3 OR type = 1) AND oldDate <= ?))
                    """,
                    arguments: [profileId, isExtra, dateTo.value, dateTo.value]
                )
            }

        case let .grades(all, semester, type):
            if all {
                if let type {
                    try db.execute(
                        sql: "UPDATE grades SET keep = 0 WHERE profileId = ? AND type = ?",
                        arguments: [profileId, type]
                    )
                } else {
                    try db.execute(
                        sql: "DELETE FROM grades WHERE profileId = ?",
                        arguments: [profileId]
                    )
                }
            }
            if let semester {
                if let type {
                    try db.execute(
                        sql: "UPDATE grades SET keep = 0 WHERE profileId = ? AND semester = ? AND type = ?",
                        arguments: [profileId, semester, type]
                    )
                } else {
                    try db.execute(
                        sql: "UPDATE grades SET keep = 0 WHERE profileId = ? AND semester = ?",
                        arguments: [profileId, semester]
                    )
                }
            }

        case let .events(type, exceptType, exceptTypes):
            let todayVal = referenceToday.value
            if let type {
                try db.execute(
                    sql: "UPDATE events SET keep = 0 WHERE profileId = ? AND addedManually = 0 AND date >= ? AND type = ?",
                    arguments: [profileId, todayVal, type]
                )
            } else if let exceptType {
                try db.execute(
                    sql: "UPDATE events SET keep = 0 WHERE profileId = ? AND addedManually = 0 AND date >= ? AND type != ?",
                    arguments: [profileId, todayVal, exceptType]
                )
            } else if let exceptTypes, !exceptTypes.isEmpty {
                let placeholders = exceptTypes.map { _ in "?" }.joined(separator: ",")
                var args: [any DatabaseValueConvertible] = [profileId, todayVal]
                args.append(contentsOf: exceptTypes)
                try db.execute(
                    sql: "UPDATE events SET keep = 0 WHERE profileId = ? AND addedManually = 0 AND date >= ? AND type NOT IN (\(placeholders))",
                    arguments: StatementArguments(args)
                )
            } else {
                try db.execute(
                    sql: "UPDATE events SET keep = 0 WHERE profileId = ? AND addedManually = 0 AND date >= ?",
                    arguments: [profileId, todayVal]
                )
            }

        case let .attendance(dateFrom):
            try db.execute(
                sql: "UPDATE attendances SET keep = 0 WHERE profileId = ? AND date >= ?",
                arguments: [profileId, dateFrom.value]
            )
        }
    }
}

public struct GradeCategoryKey: Hashable, Sendable {
    public let type: Int
    public let categoryId: Int64

    public init(type: Int, categoryId: Int64) {
        self.type = type
        self.categoryId = categoryId
    }
}

public final class LibrusSessionData: @unchecked Sendable {
    public let secrets: any SecretStorage
    public var loginStore: LoginStoreRecord
    public var profile: ProfileRecord?

    public var profileId: Int { profile?.id ?? -1 }

    // Satisfied and planned login methods & endpoints
    public var satisfiedMethods: Set<LoginMethod> = []
    public var targetLoginMethods: [LoginMethod] = []
    public var targetEndpoints: [(id: LibrusEndpointID, lastSync: Int64?)] = []
    public var weekStart: SchoolDate?

    // Ephemeral reCAPTCHA token passed during login
    public var recaptchaCode: String?
    public var recaptchaTimeMillis: Int64 = 0

    // Fallback flag when wiadomosci.librus.pl requires invisible reCAPTCHA or denies access
    public var messagesLoginSuccessful: Bool = true

    // Sync caches (preloaded from DB if profile != nil)
    public var endpointTimers: [EndpointTimerRecord] = []
    public var teacherList: [Int64: TeacherRecord] = [:]
    public var subjectList: [Int64: SubjectRecord] = [:]
    public var teamList: [Int64: TeamRecord] = [:]
    public var lessonRanges: [Int: LessonRangeRecord] = [:]
    public var gradeCategories: [GradeCategoryKey: GradeCategoryRecord] = [:]

    // On-demand maps
    public var classrooms: [Int64: ClassroomRecord] = [:]
    public var attendanceTypes: [Int64: AttendanceTypeRecord] = [:]
    public var noticeTypes: [Int64: NoticeTypeRecord] = [:]
    public var eventTypes: [Int64: EventTypeRecord] = [:]
    public var teacherAbsenceTypes: [Int64: TeacherAbsenceTypeRecord] = [:]
    public var librusLessons: [Int64: LibrusLessonRecord] = [:]

    // Replace/conflict options
    public var replaceTeachers: Bool = false
    public var eventListReplace: Bool = false
    public var messageListReplace: Bool = false
    public var announcementListReplace: Bool = false

    // Pending entity writes
    public var toRemove: [DataRemoveModel] = []
    public var lessonList: [LessonRecord] = []
    public var gradeList: [GradeRecord] = []
    public var eventList: [EventRecord] = []
    public var noticeList: [NoticeRecord] = []
    public var attendanceList: [AttendanceRecord] = []
    public var announcementList: [AnnouncementRecord] = []
    public var luckyNumberList: [LuckyNumberRecord] = []
    public var teacherAbsenceList: [TeacherAbsenceRecord] = []
    public var messageList: [MessageRecord] = []
    public var messageRecipientList: [MessageRecipientRecord] = []
    public var messageRecipientIgnoreList: [MessageRecipientRecord] = []
    public var metadataList: [MetadataRecord] = []
    public var setSeenMetadataList: [MetadataRecord] = []

    public init(
        loginStore: LoginStoreRecord,
        profile: ProfileRecord? = nil,
        secrets: any SecretStorage = InMemorySecretStorage(),
        db: AppDatabase? = nil
    ) {
        self.loginStore = loginStore
        self.profile = profile
        self.secrets = secrets
        if let db, let profile {
            loadCaches(from: db, profileId: profile.id)
        }
    }

    public func loadCaches(from db: AppDatabase, profileId: Int) {
        do {
            try db.writer.read { dbConn in
                self.endpointTimers = try EndpointTimerRecord.filter(Column("profileId") == profileId).fetchAll(dbConn)
                let teachers = try TeacherRecord.filter(Column("profileId") == profileId).fetchAll(dbConn)
                self.teacherList = Dictionary(uniqueKeysWithValues: teachers.map { ($0.id, $0) })
                let subjects = try SubjectRecord.filter(Column("profileId") == profileId).fetchAll(dbConn)
                self.subjectList = Dictionary(uniqueKeysWithValues: subjects.map { ($0.id, $0) })
                let teams = try TeamRecord.filter(Column("profileId") == profileId).fetchAll(dbConn)
                self.teamList = Dictionary(uniqueKeysWithValues: teams.map { ($0.id, $0) })
                let ranges = try LessonRangeRecord.filter(Column("profileId") == profileId).fetchAll(dbConn)
                self.lessonRanges = Dictionary(uniqueKeysWithValues: ranges.map { ($0.lessonNumber, $0) })
                let categories = try GradeCategoryRecord.filter(Column("profileId") == profileId).fetchAll(dbConn)
                self.gradeCategories = Dictionary(uniqueKeysWithValues: categories.map { (GradeCategoryKey(type: $0.type, categoryId: $0.categoryId), $0) })
            }
        } catch {
            // Leave empty caches if DB read fails
        }
    }

    public func preloadClassroomsIfNeeded(from db: AppDatabase) {
        guard classrooms.isEmpty, profileId != -1 else { return }
        if let list = try? db.writer.read({ try ClassroomRecord.filter(Column("profileId") == profileId).fetchAll($0) }) {
            for item in list { classrooms[item.id] = item }
        }
    }

    public func preloadEventTypesIfNeeded(from db: AppDatabase) {
        guard eventTypes.isEmpty, profileId != -1 else { return }
        if let list = try? db.writer.read({ try EventTypeRecord.filter(Column("profileId") == profileId).fetchAll($0) }) {
            for item in list { eventTypes[item.id] = item }
        }
    }

    public func preloadAttendanceTypesIfNeeded(from db: AppDatabase) {
        guard attendanceTypes.isEmpty, profileId != -1 else { return }
        if let list = try? db.writer.read({ try AttendanceTypeRecord.filter(Column("profileId") == profileId).fetchAll($0) }) {
            for item in list { attendanceTypes[item.id] = item }
        }
    }

    public func preloadLibrusLessonsIfNeeded(from db: AppDatabase) {
        guard librusLessons.isEmpty, profileId != -1 else { return }
        if let list = try? db.writer.read({ try LibrusLessonRecord.filter(Column("profileId") == profileId).fetchAll($0) }) {
            for item in list { librusLessons[item.lessonId] = item }
        }
    }

    public func preloadNoticeTypesIfNeeded(from db: AppDatabase) {
        guard noticeTypes.isEmpty, profileId != -1 else { return }
        if let list = try? db.writer.read({ try NoticeTypeRecord.filter(Column("profileId") == profileId).fetchAll($0) }) {
            for item in list { noticeTypes[item.id] = item }
        }
    }

    public func preloadTeacherAbsenceTypesIfNeeded(from db: AppDatabase) {
        guard teacherAbsenceTypes.isEmpty, profileId != -1 else { return }
        if let list = try? db.writer.read({ try TeacherAbsenceTypeRecord.filter(Column("profileId") == profileId).fetchAll($0) }) {
            for item in list { teacherAbsenceTypes[item.id] = item }
        }
    }

    // MARK: - SecretStorage Key Helpers

    private func storeSecretKey(_ name: String) -> String {
        "librus.store.\(loginStore.id).\(name)"
    }

    private func profileSecretKey(_ name: String) -> String {
        "librus.profile.\(profileId).\(name)"
    }

    public static func cleanupSecrets(for profile: ProfileRecord, secrets: any SecretStorage) {
        secrets.removeAllWithPrefix("librus.profile.\(profile.id).")
    }

    public static func cleanupStoreSecrets(loginStoreId: Int, secrets: any SecretStorage) {
        secrets.removeAllWithPrefix("librus.store.\(loginStoreId).")
    }

    // MARK: - Portal Credentials & Tokens

    public var portalEmail: String? {
        get { secrets.getString(storeSecretKey("email")) ?? loginStore.metadataDictionary()["email"] }
        set {
            secrets.setString(newValue, forKey: storeSecretKey("email"))
            loginStore.setMetadata(newValue, forKey: "email")
        }
    }

    public var portalPassword: String? {
        get { secrets.getString(storeSecretKey("password")) }
        set { secrets.setString(newValue, forKey: storeSecretKey("password")) }
    }

    public var portalAccessToken: String? {
        get { secrets.getString(storeSecretKey("accessToken")) }
        set { secrets.setString(newValue, forKey: storeSecretKey("accessToken")) }
    }

    public var portalRefreshToken: String? {
        get { secrets.getString(storeSecretKey("refreshToken")) }
        set { secrets.setString(newValue, forKey: storeSecretKey("refreshToken")) }
    }

    public var portalTokenExpiryTime: Int64 {
        get { Int64(secrets.getString(storeSecretKey("tokenExpiryTime")) ?? "0") ?? 0 }
        set { secrets.setString(String(newValue), forKey: storeSecretKey("tokenExpiryTime")) }
    }

    // MARK: - Synergia / API Credentials & Tokens

    public var apiLogin: String? {
        get {
            if profileId != -1, let v = secrets.getString(profileSecretKey("accountLogin")) ?? profile?.getStudentString("accountLogin") {
                return v
            }
            return secrets.getString(storeSecretKey("accountLogin"))
        }
        set {
            if profileId != -1 {
                secrets.setString(newValue, forKey: profileSecretKey("accountLogin"))
                profile?.setStudentValue(newValue, forKey: "accountLogin")
            } else {
                secrets.setString(newValue, forKey: storeSecretKey("accountLogin"))
            }
        }
    }

    public var apiPassword: String? {
        get {
            if profileId != -1, let v = secrets.getString(profileSecretKey("accountPassword")) {
                return v
            }
            return secrets.getString(storeSecretKey("accountPassword"))
        }
        set {
            if profileId != -1 {
                secrets.setString(newValue, forKey: profileSecretKey("accountPassword"))
            } else {
                secrets.setString(newValue, forKey: storeSecretKey("accountPassword"))
            }
        }
    }

    public var apiCode: String? {
        get {
            if profileId != -1, let v = secrets.getString(profileSecretKey("accountCode")) ?? profile?.getStudentString("accountCode") {
                return v
            }
            return secrets.getString(storeSecretKey("accountCode"))
        }
        set {
            if profileId != -1 {
                secrets.setString(newValue, forKey: profileSecretKey("accountCode"))
                profile?.setStudentValue(newValue, forKey: "accountCode")
            } else {
                secrets.setString(newValue, forKey: storeSecretKey("accountCode"))
            }
        }
    }

    public var apiPin: String? {
        get {
            if profileId != -1, let v = secrets.getString(profileSecretKey("accountPin")) {
                return v
            }
            return secrets.getString(storeSecretKey("accountPin"))
        }
        set {
            if profileId != -1 {
                secrets.setString(newValue, forKey: profileSecretKey("accountPin"))
            } else {
                secrets.setString(newValue, forKey: storeSecretKey("accountPin"))
            }
        }
    }

    public var apiAccessToken: String? {
        get {
            if profileId != -1, let v = secrets.getString(profileSecretKey("accountToken")) ?? profile?.getStudentString("accountToken") {
                return v
            }
            return secrets.getString(storeSecretKey("accountToken"))
        }
        set {
            if profileId != -1 {
                secrets.setString(newValue, forKey: profileSecretKey("accountToken"))
            } else {
                secrets.setString(newValue, forKey: storeSecretKey("accountToken"))
            }
        }
    }

    public var apiRefreshToken: String? {
        get {
            if profileId != -1, let v = secrets.getString(profileSecretKey("accountRefreshToken")) {
                return v
            }
            return secrets.getString(storeSecretKey("accountRefreshToken"))
        }
        set {
            if profileId != -1 {
                secrets.setString(newValue, forKey: profileSecretKey("accountRefreshToken"))
            } else {
                secrets.setString(newValue, forKey: storeSecretKey("accountRefreshToken"))
            }
        }
    }

    public var apiTokenExpiryTime: Int64 {
        get {
            if profileId != -1,
               let raw = secrets.getString(profileSecretKey("accountTokenTime")) ?? profile?.getStudentString("accountTokenTime"),
               let val = Int64(raw) {
                return val
            }
            return Int64(secrets.getString(storeSecretKey("accountTokenTime")) ?? "0") ?? 0
        }
        set {
            if profileId != -1 {
                secrets.setString(String(newValue), forKey: profileSecretKey("accountTokenTime"))
                profile?.setStudentValue(String(newValue), forKey: "accountTokenTime")
            } else {
                secrets.setString(String(newValue), forKey: storeSecretKey("accountTokenTime"))
            }
        }
    }

    // MARK: - Synergia & Messages Session IDs

    public var synergiaSessionId: String? {
        get { secrets.getString(profileSecretKey("accountSID")) }
        set { secrets.setString(newValue, forKey: profileSecretKey("accountSID")) }
    }

    public var synergiaSessionIdExpiryTime: Int64 {
        get { Int64(secrets.getString(profileSecretKey("accountSIDTime")) ?? "0") ?? 0 }
        set { secrets.setString(String(newValue), forKey: profileSecretKey("accountSIDTime")) }
    }

    public var messagesSessionId: String? {
        get { secrets.getString(profileSecretKey("messagesSID")) }
        set { secrets.setString(newValue, forKey: profileSecretKey("messagesSID")) }
    }

    public var messagesSessionIdExpiryTime: Int64 {
        get { Int64(secrets.getString(profileSecretKey("messagesSIDTime")) ?? "0") ?? 0 }
        set { secrets.setString(String(newValue), forKey: profileSecretKey("messagesSIDTime")) }
    }

    // MARK: - Student Metadata Properties

    public var isPremium: Bool {
        get { profile?.getStudentBool("isPremium", defaultValue: false) ?? false }
        set { profile?.setStudentValue(newValue ? "true" : "false", forKey: "isPremium") }
    }

    public var schoolName: String? {
        get { profile?.getStudentString("schoolName") }
        set { profile?.setStudentValue(newValue, forKey: "schoolName") }
    }

    public var unitId: Int64 {
        get { profile?.getStudentInt64("unitId") ?? 0 }
        set { profile?.setStudentValue(String(newValue), forKey: "unitId") }
    }

    public var startPointsSemester1: Int {
        get { profile?.getStudentInt("startPointsSemester1") ?? 0 }
        set { profile?.setStudentValue(String(newValue), forKey: "startPointsSemester1") }
    }

    public var startPointsSemester2: Int {
        get { profile?.getStudentInt("startPointsSemester2") ?? 0 }
        set { profile?.setStudentValue(String(newValue), forKey: "startPointsSemester2") }
    }

    public var enablePointGrades: Bool {
        get { profile?.getStudentBool("enablePointGrades", defaultValue: true) ?? true }
        set { profile?.setStudentValue(newValue ? "true" : "false", forKey: "enablePointGrades") }
    }

    public var enableDescriptiveGrades: Bool {
        get { profile?.getStudentBool("enableDescriptiveGrades", defaultValue: true) ?? true }
        set { profile?.setStudentValue(newValue ? "true" : "false", forKey: "enableDescriptiveGrades") }
    }

    public var timetableNotPublic: Bool {
        get { profile?.getStudentBool("timetableNotPublic", defaultValue: false) ?? false }
        set { profile?.setStudentValue(newValue ? "true" : "false", forKey: "timetableNotPublic") }
    }

    public var teamClass: TeamRecord? {
        teamList.values.first { $0.type == TeamRecord.typeClass }
    }

    // MARK: - Login Validity & Satisfaction

    public static func currentTimeUnix() -> Int64 {
        Int64(Date().timeIntervalSince1970)
    }

    public var isPortalLoginValid: Bool {
        portalTokenExpiryTime - 30 > Self.currentTimeUnix()
            && !(portalRefreshToken ?? "").isEmpty
            && !(portalAccessToken ?? "").isEmpty
    }

    public var isApiLoginValid: Bool {
        apiTokenExpiryTime - 30 > Self.currentTimeUnix()
            && !(apiAccessToken ?? "").isEmpty
    }

    public var isSynergiaLoginValid: Bool {
        synergiaSessionIdExpiryTime - 30 > Self.currentTimeUnix()
            && !(synergiaSessionId ?? "").isEmpty
    }

    public var isMessagesLoginValid: Bool {
        messagesSessionIdExpiryTime - 30 > Self.currentTimeUnix()
            && !(messagesSessionId ?? "").isEmpty
    }

    public func satisfyLoginMethods(cookieStore: CookieStore? = nil) async {
        satisfiedMethods.removeAll()
        if isPortalLoginValid {
            satisfiedMethods.insert(.librusPortal)
        }
        if isApiLoginValid {
            satisfiedMethods.insert(.librusApi)
        }
        if isSynergiaLoginValid {
            satisfiedMethods.insert(.librusSynergia)
            if let cookieStore, let sid = synergiaSessionId {
                await cookieStore.setCookie(host: "synergia.librus.pl", name: "DZIENNIKSID", value: sid)
            }
        }
        if isMessagesLoginValid {
            satisfiedMethods.insert(.librusMessages)
            if let cookieStore, let sid = messagesSessionId {
                await cookieStore.setCookie(host: "wiadomosci.librus.pl", name: "DZIENNIKSID", value: sid)
            }
        }
    }

    public func generateUserCode() -> String {
        "\(schoolName ?? ""):\(apiLogin ?? "")"
    }

    public func copyPendingSecretsToProfile(_ targetProfile: ProfileRecord) {
        let prevProfile = profile
        profile = targetProfile
        if let login = secrets.getString(storeSecretKey("accountLogin")) {
            apiLogin = login
        }
        if let pass = secrets.getString(storeSecretKey("accountPassword")) {
            apiPassword = pass
        }
        if let code = secrets.getString(storeSecretKey("accountCode")) {
            apiCode = code
        }
        if let pin = secrets.getString(storeSecretKey("accountPin")) {
            apiPin = pin
        }
        if let token = secrets.getString(storeSecretKey("accountToken")) {
            apiAccessToken = token
        }
        if let refresh = secrets.getString(storeSecretKey("accountRefreshToken")) {
            apiRefreshToken = refresh
        }
        if let expStr = secrets.getString(storeSecretKey("accountTokenTime")), let exp = Int64(expStr) {
            apiTokenExpiryTime = exp
        }
        profile = prevProfile
    }

    // MARK: - Endpoint & LoginMethod Planning

    public func shouldSyncLuckyNumber(in db: AppDatabase) -> Bool {
        (try? SchoolMetaRepository(db: db).nearestLuckyNumber(profileId: profileId, fromDate: .today())) == nil
    }

    public func prepare(
        featureTypes: Set<FeatureType>?,
        weekStart: SchoolDate? = nil,
        onlyEndpoints: Set<LibrusEndpointID>? = nil,
        in db: AppDatabase
    ) {
        self.weekStart = weekStart
        var possibleMethods = satisfiedMethods
        for method in LoginMethod.allCases where method.isPossible(mode: loginStore.mode, fakeLogin: false) {
            possibleMethods.insert(method)
        }

        let requested: Set<FeatureType>
        if let featureTypes, !featureTypes.isEmpty {
            requested = featureTypes.union(FeatureType.necessaryFeatures)
        } else {
            requested = Set(FeatureType.userSelectableFeatures).union(FeatureType.necessaryFeatures)
        }
        let forceFeatureType = featureTypes?.count == 1 ? featureTypes?.first : nil

        targetEndpoints.removeAll()
        targetLoginMethods.removeAll()

        var matchingFeatures: [LibrusFeatureDefinition] = []
        for featureId in requested {
            let candidates = LibrusFeatureMap.features.filter { def in
                def.featureType == featureId
                    && def.requiredLoginMethods.isSubset(of: possibleMethods)
                    && (!def.requiresLuckyNumberMissing || shouldSyncLuckyNumber(in: db))
            }
            matchingFeatures.append(contentsOf: candidates)
        }

        // Sort by featureType rawValue then priority, deduplicating by featureType
        matchingFeatures.sort {
            if $0.featureType.rawValue != $1.featureType.rawValue {
                return $0.featureType.rawValue < $1.featureType.rawValue
            }
            return $0.priority < $1.priority
        }
        var seenFeatureTypes: Set<FeatureType> = []
        let selectedFeatures = matchingFeatures.filter { seenFeatureTypes.insert($0.featureType).inserted }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        var requiredMethods: [LoginMethod] = []
        var endpointMap: [LibrusEndpointID: Int64?] = [:]

        for feature in selectedFeatures {
            for ep in feature.endpoints {
                if let onlyEndpoints, !onlyEndpoints.contains(ep.endpointId) {
                    continue
                }
                let timer = endpointTimers.first(where: { $0.endpointId == ep.endpointId.rawValue })
                    ?? EndpointTimerRecord(profileId: profileId, endpointId: ep.endpointId.rawValue)

                let explicitlyRequested = onlyEndpoints?.contains(ep.endpointId) == true
                let isAlways = timer.nextSync == EndpointTimerRecord.syncAlways
                let matchesForcedFeature = forceFeatureType != nil && timer.featureType == forceFeatureType
                let isDue = timer.nextSync != EndpointTimerRecord.syncNever && timer.nextSync < nowMs

                if explicitlyRequested || isAlways || matchesForcedFeature || isDue {
                    endpointMap[ep.endpointId] = timer.lastSync
                    requiredMethods.append(ep.loginMethod)
                }
            }
        }

        targetEndpoints = endpointMap.keys.sorted().map { ($0, endpointMap[$0] ?? nil) }
        expandLoginDependencies(for: requiredMethods)
    }

    public func prepareFor(loginMethod: LoginMethod) {
        targetLoginMethods.removeAll()
        expandLoginDependencies(for: [loginMethod])
    }

    private func expandLoginDependencies(for methods: [LoginMethod]) {
        var collected: Set<LoginMethod> = []
        for method in methods {
            var current: LoginMethod? = method
            while let m = current {
                collected.insert(m)
                if m == .librusApi && loginStore.mode == .librusEmail {
                    current = .librusPortal
                } else {
                    current = m.requiredMethod
                }
            }
        }
        targetLoginMethods = collected.sorted { $0.rawValue < $1.rawValue }
    }

    public func setSyncNext(
        endpointId: LibrusEndpointID,
        syncInSeconds: Int64? = nil,
        forceFeatureType: FeatureType? = nil,
        syncAtMillis: Int64? = nil
    ) {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        var nextSync = EndpointTimerRecord.syncAlways
        if let syncInSeconds {
            if syncInSeconds < 10 {
                nextSync = syncInSeconds
            } else {
                nextSync = nowMs + syncInSeconds * 1000
            }
        }
        if let syncAtMillis {
            nextSync = syncAtMillis
        }

        let record = EndpointTimerRecord(
            profileId: profileId,
            endpointId: endpointId.rawValue,
            lastSync: nowMs,
            nextSync: nextSync,
            featureType: forceFeatureType
        )
        endpointTimers.removeAll { $0.endpointId == endpointId.rawValue }
        endpointTimers.append(record)
    }

    // MARK: - Lookup / Upsert Helpers

    public func gradeCategory(id: Int64, type: Int) -> GradeCategoryRecord? {
        gradeCategories[GradeCategoryKey(type: type, categoryId: id)]
    }

    public func setGradeCategory(_ category: GradeCategoryRecord) {
        gradeCategories[GradeCategoryKey(type: category.type, categoryId: category.categoryId)] = category
    }

    public func getOrCreateTeacher(firstName: String, lastName: String, loginId: String? = nil, id: Int64? = nil) -> TeacherRecord {
        let cleanFirst = TextUtilities.fixName(firstName)
        let cleanLast = TextUtilities.fixName(lastName)
        let targetFull = TextUtilities.buildFullName(first: cleanFirst, last: cleanLast)

        if let id, var existing = teacherList[id] {
            if let loginId { existing.loginId = loginId }
            teacherList[id] = existing
            return existing
        }
        if let existing = teacherList.values.first(where: { $0.fullName == targetFull }) {
            var copy = existing
            if let loginId { copy.loginId = loginId }
            if cleanFirst.count > 1 { copy.name = cleanFirst }
            if !cleanLast.isEmpty { copy.surname = cleanLast }
            teacherList[copy.id] = copy
            return copy
        }
        let resolvedId = id ?? (-1 * max(1, abs(TextUtilities.crc16(targetFull))))
        let created = TeacherRecord(
            profileId: profileId,
            id: resolvedId,
            name: cleanFirst,
            surname: cleanLast,
            loginId: loginId
        )
        teacherList[created.id] = created
        return created
    }

    public func getOrCreateTeacherByLastFirst(_ fullNameLastFirst: String, loginId: String? = nil) -> TeacherRecord {
        let cleaned = TextUtilities.fixName(fullNameLastFirst)
        if let existing = teacherList.values.first(where: { $0.fullNameLastFirst == cleaned }) {
            var copy = existing
            if let loginId { copy.loginId = loginId }
            teacherList[copy.id] = copy
            return copy
        }
        let parts = TextUtilities.splitLastFirst(cleaned)
        if parts.surname.isEmpty {
            return getOrCreateTeacher(firstName: parts.name, lastName: "", loginId: loginId)
        }
        return getOrCreateTeacher(firstName: parts.name, lastName: parts.surname, loginId: loginId)
    }

    // MARK: - Transactional Persistence + Notification Generation

    @discardableResult
    public func saveData(to db: AppDatabase) throws -> [AppNotificationRecord] {
        guard var currentProfile = profile else {
            return []
        }

        let wasEmpty = currentProfile.empty
        currentProfile.userCode = generateUserCode()
        let yearLabel = "\(currentProfile.studentSchoolYearStart)/\(currentProfile.studentSchoolYearStart + 1)"
        let classPart = [currentProfile.studentClassName, yearLabel]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " - ")
        let roleLabel = currentProfile.isParent ? "Rodzic" : "Uczeń"
        currentProfile.subname = classPart.isEmpty ? roleLabel : "\(classPart) (\(roleLabel))"
        self.profile = currentProfile

        let generatedNotifications: [AppNotificationRecord] = try db.writer.write { dbConn in
            try currentProfile.save(dbConn)
            try loginStore.save(dbConn)

            for timer in endpointTimers {
                try timer.save(dbConn)
            }

            for teacher in teacherList.values {
                if replaceTeachers {
                    try teacher.save(dbConn)
                } else {
                    try teacher.insert(dbConn, onConflict: .ignore)
                }
            }

            for subject in subjectList.values {
                try subject.save(dbConn)
            }

            try dbConn.execute(sql: "DELETE FROM teams WHERE profileId = ?", arguments: [currentProfile.id])
            for team in teamList.values {
                try team.save(dbConn)
            }

            try dbConn.execute(sql: "DELETE FROM lessonRanges WHERE profileId = ?", arguments: [currentProfile.id])
            for range in lessonRanges.values {
                try range.save(dbConn)
            }

            try dbConn.execute(sql: "DELETE FROM gradeCategories WHERE profileId = ?", arguments: [currentProfile.id])
            for category in gradeCategories.values {
                try category.save(dbConn)
            }

            for classroom in classrooms.values { try classroom.save(dbConn) }
            for attType in attendanceTypes.values { try attType.save(dbConn) }
            for noticeType in noticeTypes.values { try noticeType.save(dbConn) }
            for eventType in eventTypes.values { try eventType.save(dbConn) }
            for absenceType in teacherAbsenceTypes.values { try absenceType.save(dbConn) }
            for lesson in librusLessons.values { try lesson.save(dbConn) }

            for model in toRemove {
                try model.commit(profileId: currentProfile.id, in: dbConn)
            }

            for meta in metadataList {
                try meta.insert(dbConn, onConflict: .ignore)
            }
            for meta in setSeenMetadataList {
                let exists = try Int.fetchOne(
                    dbConn,
                    sql: "SELECT COUNT(*) FROM metadata WHERE profileId = ? AND thingType = ? AND thingId = ?",
                    arguments: [meta.profileId, meta.thingType.rawValue, meta.thingId]
                ) ?? 0
                if exists == 0 {
                    try meta.insert(dbConn)
                } else {
                    try dbConn.execute(
                        sql: "UPDATE metadata SET seen = ? WHERE profileId = ? AND thingType = ? AND thingId = ?",
                        arguments: [meta.seen, meta.profileId, meta.thingType.rawValue, meta.thingId]
                    )
                }
            }

            for lesson in lessonList {
                try lesson.save(dbConn)
            }
            if !lessonList.isEmpty || toRemove.contains(where: { if case .timetable = $0 { return true }; return false }) {
                try dbConn.execute(sql: "DELETE FROM timetable WHERE profileId = ? AND keep = 0", arguments: [currentProfile.id])
            }

            for grade in gradeList {
                try grade.save(dbConn)
            }
            if !gradeList.isEmpty || toRemove.contains(where: { if case .grades = $0 { return true }; return false }) {
                try dbConn.execute(sql: "DELETE FROM grades WHERE profileId = ? AND keep = 0", arguments: [currentProfile.id])
            }

            if eventListReplace {
                for ev in eventList { try ev.save(dbConn) }
            } else {
                for ev in eventList {
                    // Preserve local user `isDone` state on existing events if already stored
                    let existingDone = try Bool.fetchOne(
                        dbConn,
                        sql: "SELECT isDone FROM events WHERE profileId = ? AND id = ?",
                        arguments: [ev.profileId, ev.id]
                    )
                    var merged = ev
                    if let existingDone {
                        merged.isDone = existingDone
                    }
                    try merged.save(dbConn)
                }
            }
            if !eventList.isEmpty || toRemove.contains(where: { if case .events = $0 { return true }; return false }) {
                try dbConn.execute(sql: "DELETE FROM events WHERE profileId = ? AND keep = 0", arguments: [currentProfile.id])
            }

            if !noticeList.isEmpty {
                try dbConn.execute(sql: "DELETE FROM notices WHERE profileId = ?", arguments: [currentProfile.id])
                for notice in noticeList { try notice.save(dbConn) }
            }

            for att in attendanceList {
                try att.save(dbConn)
            }
            if !attendanceList.isEmpty || toRemove.contains(where: { if case .attendance = $0 { return true }; return false }) {
                try dbConn.execute(sql: "DELETE FROM attendances WHERE profileId = ? AND keep = 0", arguments: [currentProfile.id])
            }

            for ann in announcementList {
                if announcementListReplace {
                    try ann.save(dbConn)
                } else {
                    try ann.save(dbConn)
                }
            }

            for ln in luckyNumberList {
                try ln.save(dbConn)
            }

            for ta in teacherAbsenceList {
                try ta.save(dbConn)
            }

            for msg in messageList {
                if !messageListReplace,
                   let existingBody = try String.fetchOne(
                       dbConn,
                       sql: "SELECT body FROM messages WHERE profileId = ? AND id = ?",
                       arguments: [msg.profileId, msg.id]
                   ),
                   msg.body == nil {
                    var copy = msg
                    copy.body = existingBody
                    if let existingAtts = try String.fetchOne(
                        dbConn,
                        sql: "SELECT attachmentsJson FROM messages WHERE profileId = ? AND id = ?",
                        arguments: [msg.profileId, msg.id]
                    ), !existingAtts.isEmpty, existingAtts != "[]", copy.attachmentsJson == "[]" {
                        copy.attachmentsJson = existingAtts
                        copy.hasAttachments = true
                    }
                    if let existingStarred = try Bool.fetchOne(
                        dbConn,
                        sql: "SELECT isStarred FROM messages WHERE profileId = ? AND id = ?",
                        arguments: [msg.profileId, msg.id]
                    ) {
                        copy.isStarred = existingStarred
                    }
                    try copy.save(dbConn)
                } else {
                    try msg.save(dbConn)
                }
            }

            for rec in messageRecipientList {
                try rec.save(dbConn)
            }
            for rec in messageRecipientIgnoreList {
                try rec.insert(dbConn, onConflict: .ignore)
            }

            // Clean up orphaned metadata rows
            try Self.deleteUnusedMetadata(profileId: currentProfile.id, in: dbConn)

            // Generate notifications for unnotified items (unless profile was empty on initial sync)
            let createdNotifications: [AppNotificationRecord]
            if wasEmpty {
                createdNotifications = []
            } else {
                createdNotifications = try Self.buildPendingNotifications(profile: currentProfile, in: dbConn)
                for notif in createdNotifications {
                    try notif.insert(dbConn)
                }
            }

            // Mark all metadata for this profile as notified and mark profile non-empty
            try dbConn.execute(
                sql: "UPDATE metadata SET notified = 1 WHERE profileId = ?",
                arguments: [currentProfile.id]
            )
            try dbConn.execute(
                sql: "UPDATE profiles SET empty = 0 WHERE id = ?",
                arguments: [currentProfile.id]
            )

            return createdNotifications
        }

        currentProfile.empty = false
        self.profile = currentProfile
        clearPendingSyncBuffers()
        return generatedNotifications
    }

    public func clearPendingSyncBuffers() {
        toRemove.removeAll()
        lessonList.removeAll()
        gradeList.removeAll()
        eventList.removeAll()
        noticeList.removeAll()
        attendanceList.removeAll()
        announcementList.removeAll()
        luckyNumberList.removeAll()
        teacherAbsenceList.removeAll()
        messageList.removeAll()
        messageRecipientList.removeAll()
        messageRecipientIgnoreList.removeAll()
        metadataList.removeAll()
        setSeenMetadataList.removeAll()
        classrooms.removeAll()
        attendanceTypes.removeAll()
        noticeTypes.removeAll()
        eventTypes.removeAll()
        teacherAbsenceTypes.removeAll()
        librusLessons.removeAll()
        replaceTeachers = false
        eventListReplace = false
        messageListReplace = false
        announcementListReplace = false
    }

    private static func deleteUnusedMetadata(profileId: Int, in db: Database) throws {
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM grades WHERE profileId = ?)",
            arguments: [profileId, MetadataType.grade.rawValue, profileId]
        )
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM notices WHERE profileId = ?)",
            arguments: [profileId, MetadataType.notice.rawValue, profileId]
        )
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM attendances WHERE profileId = ?)",
            arguments: [profileId, MetadataType.attendance.rawValue, profileId]
        )
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM events WHERE profileId = ? AND type != -1)",
            arguments: [profileId, MetadataType.event.rawValue, profileId]
        )
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM events WHERE profileId = ? AND type = -1)",
            arguments: [profileId, MetadataType.homework.rawValue, profileId]
        )
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM announcements WHERE profileId = ?)",
            arguments: [profileId, MetadataType.announcement.rawValue, profileId]
        )
        try db.execute(
            sql: "DELETE FROM metadata WHERE profileId = ? AND thingType = ? AND thingId NOT IN (SELECT id FROM messages WHERE profileId = ?)",
            arguments: [profileId, MetadataType.message.rawValue, profileId]
        )
    }

    private static func buildPendingNotifications(profile: ProfileRecord, in db: Database) throws -> [AppNotificationRecord] {
        var result: [AppNotificationRecord] = []
        let pid = profile.id
        let today = SchoolDate.today()
        let subjects = Dictionary(uniqueKeysWithValues: try SubjectRecord.filter(Column("profileId") == pid).fetchAll(db).map { ($0.id, $0) })
        let teachers = Dictionary(uniqueKeysWithValues: try TeacherRecord.filter(Column("profileId") == pid).fetchAll(db).map { ($0.id, $0) })
        let eventTypes = Dictionary(uniqueKeysWithValues: try EventTypeRecord.filter(Column("profileId") == pid).fetchAll(db).map { ($0.id, $0) })

        let unnotifiedRows = try MetadataRecord
            .filter(Column("profileId") == pid && Column("notified") == false)
            .fetchAll(db)
        let byType = Dictionary(grouping: unnotifiedRows, by: { $0.thingType })

        // 1. Grades
        if let gradeIds = byType[.grade]?.map(\.thingId), !gradeIds.isEmpty {
            let grades = try GradeRecord
                .filter(Column("profileId") == pid && gradeIds.contains(Column("id")))
                .fetchAll(db)
            for g in grades {
                let subj = subjects[g.subjectId]?.longName ?? "Przedmiot"
                let teacher = teachers[g.teacherId]?.fullName ?? "-"
                result.append(AppNotificationRecord(
                    title: NotificationType.grade.displayTitle,
                    text: "Nowa ocena \(g.name) z przedmiotu \(subj)",
                    textLong: "Ocena: \(g.name) (waga \(g.weight))\nPrzedmiot: \(subj)\nKategoria: \(g.category ?? "-")\nNauczyciel: \(teacher)",
                    type: .grade,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .grades,
                    extraEntityId: g.id,
                    addedDate: g.addedDate
                ))
            }
        }

        // 2. Timetable lesson changes
        if let lessonIds = byType[.lessonChange]?.map(\.thingId), !lessonIds.isEmpty {
            let lessons = try LessonRecord
                .filter(Column("profileId") == pid && lessonIds.contains(Column("id")))
                .fetchAll(db)
            for l in lessons where (l.displayDate ?? today) >= today {
                let subjName = l.displaySubjectId.flatMap { subjects[$0]?.longName } ?? "Lekcja"
                let dateStr = l.displayDate?.formattedPL ?? ""
                let kind = l.isCancelled ? "Odwołana lekcja" : "Zmiana w planie"
                result.append(AppNotificationRecord(
                    title: NotificationType.timetableLessonChange.displayTitle,
                    text: "\(kind) (\(dateStr)): \(subjName)",
                    type: .timetableLessonChange,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .timetable,
                    extraEntityId: l.id
                ))
            }
        }

        // 3. Events & Homework
        let eventMetaIds = (byType[.event]?.map(\.thingId) ?? []) + (byType[.homework]?.map(\.thingId) ?? [])
        if !eventMetaIds.isEmpty {
            let events = try EventRecord
                .filter(Column("profileId") == pid && eventMetaIds.contains(Column("id")) && Column("date") >= today.value)
                .fetchAll(db)
            for ev in events {
                let subj = subjects[ev.subjectId]?.longName ?? ""
                let typeName = eventTypes[ev.type]?.name ?? AgendaRepository.defaultEventTypeMeta(ev.type).name
                let notifType: NotificationType = ev.isHomework ? .homework : .event
                let text = ev.isHomework
                    ? "Zadanie domowe\(subj.isEmpty ? "" : " (\(subj))") na \(ev.schoolDate.formattedPL)"
                    : "\(typeName) (\(ev.schoolDate.formattedPL))\(subj.isEmpty ? "" : ": \(subj)")"
                result.append(AppNotificationRecord(
                    title: notifType.displayTitle,
                    text: text,
                    textLong: ev.topic,
                    type: notifType,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: ev.isHomework ? .homework : .agenda,
                    extraEntityId: ev.id,
                    addedDate: ev.addedDate
                ))
            }
        }

        // 4. Notices
        if let noticeIds = byType[.notice]?.map(\.thingId), !noticeIds.isEmpty {
            let notices = try NoticeRecord
                .filter(Column("profileId") == pid && noticeIds.contains(Column("id")))
                .fetchAll(db)
            for n in notices {
                let teacher = teachers[n.teacherId]?.fullName ?? "Nauczyciel"
                let label: String
                switch n.type {
                case NoticeRecord.typePositive: label = "Pochwała"
                case NoticeRecord.typeNegative: label = "Uwaga"
                default: label = "Wpis"
                }
                result.append(AppNotificationRecord(
                    title: NotificationType.notice.displayTitle,
                    text: "\(label) od \(teacher)",
                    textLong: n.text,
                    type: .notice,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .behaviour,
                    extraEntityId: n.id,
                    addedDate: n.addedDate
                ))
            }
        }

        // 5. Attendances
        if let attIds = byType[.attendance]?.map(\.thingId), !attIds.isEmpty {
            let attendances = try AttendanceRecord
                .filter(Column("profileId") == pid && attIds.contains(Column("id")))
                .fetchAll(db)
            for a in attendances {
                let subj = subjects[a.subjectId]?.longName ?? ""
                result.append(AppNotificationRecord(
                    title: NotificationType.attendance.displayTitle,
                    text: "\(a.typeName)\(subj.isEmpty ? "" : " (\(subj))") – \(a.schoolDate.formattedPL)",
                    type: .attendance,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .attendance,
                    extraEntityId: a.id,
                    addedDate: a.addedDate
                ))
            }
        }

        // 6. Announcements
        if let annIds = byType[.announcement]?.map(\.thingId), !annIds.isEmpty {
            let anns = try AnnouncementRecord
                .filter(Column("profileId") == pid && annIds.contains(Column("id")))
                .fetchAll(db)
            for a in anns {
                let teacher = teachers[a.teacherId]?.fullName ?? "Szkoła"
                result.append(AppNotificationRecord(
                    title: NotificationType.announcement.displayTitle,
                    text: "\(teacher): \(a.subject)",
                    type: .announcement,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .announcements,
                    extraEntityId: a.id,
                    addedDate: a.addedDate
                ))
            }
        }

        // 7. Messages
        if let msgIds = byType[.message]?.map(\.thingId), !msgIds.isEmpty {
            let msgs = try MessageRecord
                .filter(Column("profileId") == pid && msgIds.contains(Column("id")))
                .fetchAll(db)
            for m in msgs where m.isReceived {
                let sender = m.senderId.flatMap { teachers[$0]?.fullName } ?? "Nadawca"
                result.append(AppNotificationRecord(
                    title: NotificationType.message.displayTitle,
                    text: "\(sender): \(m.subject)",
                    type: .message,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .messages,
                    extraEntityId: m.id,
                    addedDate: m.addedDate
                ))
            }
        }

        // 8. Lucky Number
        if let lnDates = byType[.luckyNumber]?.map({ Int($0.thingId) }), !lnDates.isEmpty {
            let numbers = try LuckyNumberRecord
                .filter(Column("profileId") == pid && lnDates.contains(Column("date")) && Column("date") >= today.value)
                .fetchAll(db)
            for ln in numbers {
                let isYours = profile.studentNumber != -1 && profile.studentNumber == ln.number
                let text = isYours
                    ? "Twój szczęśliwy numerek (\(ln.number)) na \(ln.schoolDate.formattedPL)!"
                    : "Szczęśliwy numerek na \(ln.schoolDate.formattedPL): \(ln.number)"
                result.append(AppNotificationRecord(
                    title: NotificationType.luckyNumber.displayTitle,
                    text: text,
                    type: .luckyNumber,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .home
                ))
            }
        }

        // 9. Teacher Absences
        if let absenceIds = byType[.teacherAbsence]?.map(\.thingId), !absenceIds.isEmpty {
            let absences = try TeacherAbsenceRecord
                .filter(Column("profileId") == pid && absenceIds.contains(Column("id")))
                .fetchAll(db)
            for ab in absences {
                let teacher = teachers[ab.teacherId]?.fullName ?? "Nauczyciel"
                result.append(AppNotificationRecord(
                    title: NotificationType.teacherAbsence.displayTitle,
                    text: "Nieobecność nauczyciela: \(teacher)",
                    type: .teacherAbsence,
                    profileId: pid,
                    profileName: profile.name,
                    navTarget: .agenda,
                    extraEntityId: ab.id,
                    addedDate: ab.addedDate
                ))
            }
        }

        return result
    }
}
