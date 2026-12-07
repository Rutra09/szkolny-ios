// szkolny-ios/Tests/SzkolnyCoreTests/DiagnosticLogAndSyncTests.swift

import XCTest
import SzkolnyCore

private actor MockSyncHTTPClient: HTTPClientProtocol {
    nonisolated let cookies = CookieStore()
    private(set) var requestedPaths: [String] = []

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let path = request.url.path
        requestedPaths.append("\(request.method.rawValue) \(path)")

        func jsonResponse(_ status: Int, _ body: String) -> HTTPResponse {
            HTTPResponse(
                statusCode: status,
                headers: ["Content-Type": "application/json"],
                data: Data(body.utf8),
                url: request.url
            )
        }

        // Simulate real-world 403s on AutoLoginToken + optional school-disabled endpoints
        if path.hasSuffix("/AutoLoginToken") {
            return jsonResponse(403, #"{"Status":"Error","Code":"AccessDeny","Message":"Access deny"}"#)
        }
        if path.contains("/PointGrades")
            || path.contains("/BaseTextGrades")
            || path.contains("/DescriptiveGrades")
            || path.contains("/DescriptiveTextGrades")
            || path.contains("/TextGrades")
            || path.contains("/BehaviourGrades")
            || path.contains("/ParentTeacherConferences")
            || path.contains("/TeacherFreeDays")
            || path.contains("/Classrooms")
            || path.contains("/VirtualClasses")
            || path.contains("/HomeWorkAssignments")
            || path.contains("/LuckyNumbers") {
            return jsonResponse(403, #"{"Code":"Insufficient scopes","Message":"Insufficient scopes"}"#)
        }

        if path.hasSuffix("/Me") {
            return jsonResponse(200, #"{"Me":{"Account":{"Id":1,"Login":"123u","GroupId":8,"IsPremium":false,"FirstName":"Jan","LastName":"Kowalski"},"User":{"FirstName":"Jan","LastName":"Kowalski"}}}"#)
        }
        if path.hasSuffix("/Schools") {
            return jsonResponse(200, #"{"School":{"Id":10,"Name":"Liceum Testowe","Town":"Krakow","LessonsRange":[{"From":"08:00","To":"08:45"}]}}"#)
        }
        if path.hasSuffix("/Units") {
            return jsonResponse(200, #"{"Units":[]}"#)
        }
        if path.hasSuffix("/Classes") {
            return jsonResponse(200, #"{"Class":{"Id":100,"Number":2,"Symbol":"A"}}"#)
        }
        if path.hasSuffix("/Users") {
            return jsonResponse(200, #"{"Users":[{"Id":50,"FirstName":"Maria","LastName":"Nowak"}]}"#)
        }
        if path.hasSuffix("/Subjects") {
            return jsonResponse(200, #"{"Subjects":[{"Id":20,"Name":"Matematyka","Short":"Mat"}]}"#)
        }
        if path.hasSuffix("/Lessons") {
            return jsonResponse(200, #"{"Lessons":[]}"#)
        }
        if path.hasSuffix("/Grades/Categories") {
            return jsonResponse(200, #"{"Categories":[{"Id":10,"Name":"Sprawdzian","CountToTheAverage":true,"Weight":3,"Color":{"Id":5}}]}"#)
        }
        if path.hasSuffix("/Grades/Comments") {
            return jsonResponse(200, #"{"Comments":[]}"#)
        }
        if path.hasSuffix("/Grades") {
            return jsonResponse(200, #"{"Grades":[{"Id":9001,"Grade":"5","Semester":1,"Category":{"Id":10},"AddedBy":{"Id":50},"Subject":{"Id":20},"AddDate":"2026-03-10 10:00:00","IsConstituent":true}]}"#)
        }
        if path.hasSuffix("/HomeWorks/Categories") {
            return jsonResponse(200, #"{"Categories":[]}"#)
        }
        if path.hasSuffix("/HomeWorks") {
            return jsonResponse(200, #"{"HomeWorks":[]}"#)
        }
        if path.hasSuffix("/Attendances/Types") {
            return jsonResponse(200, #"{"Types":[]}"#)
        }
        if path.hasSuffix("/Attendances") {
            return jsonResponse(200, #"{"Attendances":[]}"#)
        }
        if path.hasSuffix("/Notes/Categories") {
            return jsonResponse(200, #"{"Categories":[]}"#)
        }
        if path.hasSuffix("/Notes") {
            return jsonResponse(200, #"{"Notes":[]}"#)
        }
        if path.hasSuffix("/SchoolNotices") {
            return jsonResponse(200, #"{"SchoolNotices":[]}"#)
        }
        if path.contains("/Timetables") {
            return jsonResponse(200, #"{"Timetable":{}}"#)
        }

        return jsonResponse(200, "{}")
    }

    func download(url: URL, method: HTTPMethod, headers: [String: String], destinationURL: URL) async throws -> URL {
        destinationURL
    }
}

final class DiagnosticLogAndSyncTests: XCTestCase {
    func testRedactSecretsMasksCredentialsWhileKeepingDiagnostics() {
        let raw = """
        GET https://api.librus.pl/2.0/PointGrades Authorization: Bearer abc.def_123+456/== Basic dXNlcjpwYXNz \
        Cookie: DZIENNIKSID=sess_xyz_999; other=1 \
        {"access_token":"tok_abc","refresh_token":"ref_xyz","Token":"auto_777","password":"my_secret_pw"} \
        https://synergia.librus.pl/LogowaniePoTokenie/secret_auto_tok/uczen \
        jwt=eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NSJ9.dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk \
        email=uczen.test@example.com status=403 Insufficient scopes
        """

        let redacted = DiagnosticLogStore.redactSecrets(raw)

        XCTAssertFalse(redacted.contains("abc.def_123+456/=="))
        XCTAssertFalse(redacted.contains("dXNlcjpwYXNz"))
        XCTAssertFalse(redacted.contains("sess_xyz_999"))
        XCTAssertFalse(redacted.contains("tok_abc"))
        XCTAssertFalse(redacted.contains("ref_xyz"))
        XCTAssertFalse(redacted.contains("auto_777"))
        XCTAssertFalse(redacted.contains("my_secret_pw"))
        XCTAssertFalse(redacted.contains("secret_auto_tok"))
        XCTAssertFalse(redacted.contains("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"))
        XCTAssertFalse(redacted.contains("uczen.test@example.com"))

        XCTAssertTrue(redacted.contains("Bearer [REDACTED]"))
        XCTAssertTrue(redacted.contains("DZIENNIKSID=[REDACTED]"))
        XCTAssertTrue(redacted.contains("[REDACTED_JWT]"))
        XCTAssertTrue(redacted.contains("[REDACTED_EMAIL]"))
        XCTAssertTrue(redacted.contains("https://api.librus.pl/2.0/PointGrades"))
        XCTAssertTrue(redacted.contains("status=403 Insufficient scopes"))
    }

    func testDiagnosticLogStoreRingBufferAndHeaderExport() {
        let store = DiagnosticLogStore(maxEntries: 3, persistToFile: false)
        store.info("Sync", "Step 1")
        store.network("HTTP", "GET /Me -> 200")
        store.warning("LibrusApi", "Optional 403 user=test@example.com")
        store.error("LibrusSync", "Failure DZIENNIKSID=secret_sid")

        let entries = store.entries()
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries.map(\.tag), ["HTTP", "LibrusApi", "LibrusSync"])

        let exported = store.exportText(
            header: "App: Szkolny.eu iOS v1.0.1\nMode: librusEmail",
            levelFilter: [.warning, .error]
        )
        XCTAssertTrue(exported.contains("App: Szkolny.eu iOS v1.0.1\nMode: librusEmail"))
        XCTAssertTrue(exported.contains("[WARN] [LibrusApi]"))
        XCTAssertTrue(exported.contains("[ERR] [LibrusSync] Failure DZIENNIKSID=[REDACTED]"))
        XCTAssertFalse(exported.contains("secret_sid"))
        XCTAssertFalse(exported.contains("test@example.com"))
        XCTAssertFalse(exported.contains("GET /Me"))
    }

    func testApiErrorDescriptionIncludesTagAndHTTPStatus() {
        let err = ApiError(tag: "LibrusApiPointGrades", code: .librusApiInsufficientScopes, statusCode: 403)
        XCTAssertEqual(
            err.errorDescription,
            "[LibrusApiPointGrades] Niewystarczające uprawnienia tokenu Librus API. (HTTP 403)"
        )
    }

    func testSyncSkipsOptional403EndpointsAndUnavailableSynergiaGracefully() async throws {
        let db = try AppDatabase.inMemory()
        let secrets = InMemorySecretStorage()
        let profileRepo = ProfileRepository(db: db)

        let store = LoginStoreRecord(id: 1, type: .librus, mode: .librusSynergia)
        let profile = ProfileRecord(
            id: 1,
            loginStoreId: 1,
            loginStoreType: .librus,
            name: "Jan Kowalski",
            studentNameLong: "Jan Kowalski",
            studentNameShort: "Jan K."
        )
        try profileRepo.save(loginStore: store, profiles: [profile])

        let seedSession = LibrusSessionData(loginStore: store, profile: profile, secrets: secrets, db: db)
        seedSession.apiLogin = "123u"
        seedSession.apiAccessToken = "valid_mock_api_token"
        seedSession.apiTokenExpiryTime = LibrusSessionData.currentTimeUnix() + 3600

        let mockHTTP = MockSyncHTTPClient()
        let provider = LibrusProvider(db: db, secrets: secrets, http: mockHTTP)

        let result = try await provider.sync(profile: profile, features: nil, weekStart: nil, onProgress: nil)
        XCTAssertEqual(result.profile.id, 1)

        let grades = try GradeRepository(db: db).grades(profileId: 1)
        XCTAssertEqual(grades.count, 1)
        XCTAssertEqual(grades.first?.grade.name, "5")

        let paths = await mockHTTP.requestedPaths
        XCTAssertTrue(paths.contains(where: { $0.hasPrefix("POST ") && $0.hasSuffix("/AutoLoginToken") }))
        XCTAssertTrue(paths.contains(where: { $0.hasSuffix("/Grades") }))
        XCTAssertTrue(paths.contains(where: { $0.hasSuffix("/PointGrades") }))
    }
}
