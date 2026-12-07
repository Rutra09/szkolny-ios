// szkolny-ios/Tests/SzkolnyCoreTests/LibrusParsersTests.swift

import XCTest
import SzkolnyCore

final class LibrusParsersTests: XCTestCase {
    private func makeSession(emptyProfile: Bool = false) -> LibrusSessionData {
        let store = LoginStoreRecord(id: 1, type: .librus, mode: .librusEmail)
        let profile = ProfileRecord(
            id: 1,
            loginStoreId: 1,
            name: "Jan Kowalski",
            studentNameLong: "Jan Kowalski",
            studentNameShort: "J. Kowalski",
            empty: emptyProfile
        )
        return LibrusSessionData(
            loginStore: store,
            profile: profile,
            secrets: InMemorySecretStorage(),
            db: nil
        )
    }

    func testParseGradesCategoriesCommentsAndImprovements() throws {
        let session = makeSession()

        let categoriesJSON = """
        {
          "Categories": [
            { "Id": 10, "Name": "Sprawdzian", "CountToTheAverage": true, "Weight": 3, "Color": { "Id": 5 } },
            { "Id": 11, "Name": "Aktywność", "CountToTheAverage": false, "Weight": 1, "Color": { "Id": 12 } }
          ]
        }
        """.data(using: .utf8)!
        try LibrusGradesEndpoints.parseNormalGradeCategoriesJSON(categoriesJSON, session: session)

        let commentsJSON = """
        {
          "Comments": [
            { "Id": 77, "Text": "  Funkcja   kwadratowa  " }
          ]
        }
        """.data(using: .utf8)!
        try LibrusGradesEndpoints.parseNormalGradeCommentsJSON(commentsJSON, session: session)

        let gradesJSON = """
        {
          "Grades": [
            {
              "Id": 101,
              "Grade": "1",
              "Semester": 1,
              "Category": { "Id": 10 },
              "AddedBy": { "Id": 50 },
              "Subject": { "Id": 20 },
              "AddDate": "2025-01-10 10:15:00",
              "IsConstituent": true,
              "Comments": [{ "Id": 77 }]
            },
            {
              "Id": 102,
              "Grade": "5-",
              "Semester": 1,
              "Category": { "Id": 10 },
              "AddedBy": { "Id": 50 },
              "Subject": { "Id": 20 },
              "AddDate": "2025-01-20 12:00:00",
              "IsConstituent": true,
              "Improvement": { "Id": 101 }
            },
            {
              "Id": 103,
              "Grade": "5",
              "Semester": 1,
              "Category": { "Id": 11 },
              "AddedBy": { "Id": 50 },
              "Subject": { "Id": 20 },
              "AddDate": "2025-01-25 12:00:00",
              "IsSemester": true
            }
          ]
        }
        """.data(using: .utf8)!

        let parsed = try LibrusGradesEndpoints.parseGradesJSON(gradesJSON, session: session)
        XCTAssertEqual(parsed.count, 3)

        let oldGrade = parsed.first(where: { $0.id == 101 })
        XCTAssertEqual(oldGrade?.weight ?? -1, 3.0, accuracy: 0.001)
        XCTAssertEqual(oldGrade?.description, "Funkcja kwadratowa")
        XCTAssertEqual(oldGrade?.parentId, 102)
        XCTAssertEqual(oldGrade?.isImproved, true)
        XCTAssertEqual(oldGrade?.color, LibrusConstants.colorHex(for: 5))

        let improvedGrade = parsed.first(where: { $0.id == 102 })
        XCTAssertEqual(improvedGrade?.value ?? 0, 4.75, accuracy: 0.001)
        XCTAssertEqual(improvedGrade?.isImprovement, true)

        let semFinal = parsed.first(where: { $0.id == 103 })
        XCTAssertEqual(semFinal?.type, GradeRecord.typeSemester1Final)
        XCTAssertEqual(semFinal?.weight ?? -1, 0.0, accuracy: 0.001)
    }

    func testParseTimetableNormalCancelledSubstitutionAndShifted() throws {
        let session = makeSession()
        session.classrooms[1] = ClassroomRecord(profileId: 1, id: 1, name: "12")
        session.classrooms[2] = ClassroomRecord(profileId: 1, id: 2, name: "24")

        let json = """
        {
          "Timetable": {
            "2025-03-10": [
              [],
              [
                {
                  "LessonNo": 1,
                  "HourFrom": "08:00",
                  "HourTo": "08:45",
                  "Subject": { "Id": 10 },
                  "Teacher": { "Id": 20 },
                  "Classroom": { "Id": 1 },
                  "Class": { "Id": 30 },
                  "IsSubstitutionClass": false,
                  "IsCanceled": false
                }
              ],
              [
                {
                  "LessonNo": 2,
                  "HourFrom": "08:55",
                  "HourTo": "09:40",
                  "Subject": { "Id": 10 },
                  "Teacher": { "Id": 20 },
                  "Classroom": { "Id": 1 },
                  "IsSubstitutionClass": false,
                  "IsCanceled": true
                }
              ],
              [
                {
                  "LessonNo": 3,
                  "HourFrom": "09:50",
                  "HourTo": "10:35",
                  "Subject": { "Id": 11 },
                  "Teacher": { "Id": 21 },
                  "Classroom": { "Id": 2 },
                  "IsSubstitutionClass": true,
                  "IsCanceled": false,
                  "OrgDate": "2025-03-10",
                  "OrgLessonNo": 3,
                  "OrgHourFrom": "09:50",
                  "OrgHourTo": "10:35",
                  "OrgSubject": { "Id": 10 },
                  "OrgTeacher": { "Id": 20 },
                  "OrgClassroom": { "Id": 1 }
                }
              ],
              [
                {
                  "LessonNo": 4,
                  "HourFrom": "10:45",
                  "HourTo": "11:30",
                  "Subject": { "Id": 10 },
                  "Teacher": { "Id": 20 },
                  "Classroom": { "Id": 1 },
                  "IsSubstitutionClass": true,
                  "IsCanceled": true,
                  "NewDate": "2025-03-11",
                  "NewLessonNo": 1,
                  "NewHourFrom": "08:00",
                  "NewHourTo": "08:45",
                  "NewSubject": { "Id": 10 },
                  "NewTeacher": { "Id": 20 },
                  "NewClassroom": { "Id": 2 }
                }
              ]
            ],
            "2025-03-11": [
              [
                {
                  "LessonNo": 1,
                  "HourFrom": "08:00",
                  "HourTo": "08:45",
                  "Subject": { "Id": 10 },
                  "Teacher": { "Id": 20 },
                  "Classroom": { "Id": 2 },
                  "IsSubstitutionClass": true,
                  "IsCanceled": false,
                  "OrgDate": "2025-03-10",
                  "OrgLessonNo": 4,
                  "OrgHourFrom": "10:45",
                  "OrgHourTo": "11:30",
                  "OrgSubject": { "Id": 10 },
                  "OrgTeacher": { "Id": 20 },
                  "OrgClassroom": { "Id": 1 }
                }
              ]
            ],
            "2025-03-12": []
          }
        }
        """.data(using: .utf8)!

        let weekStart = SchoolDate(year: 2025, month: 3, day: 10)
        let refToday = SchoolDate(year: 2025, month: 3, day: 9)
        let lessons = try LibrusTimetableEndpoints.parseTimetableJSON(
            json,
            session: session,
            weekStart: weekStart,
            referenceToday: refToday
        )

        XCTAssertEqual(lessons.count, 6)
        XCTAssertEqual(lessons.filter { $0.type == LessonRecord.typeNormal }.count, 1)
        XCTAssertEqual(lessons.filter { $0.type == LessonRecord.typeCancelled }.count, 1)
        XCTAssertEqual(lessons.filter { $0.type == LessonRecord.typeChange }.count, 1)
        XCTAssertEqual(lessons.filter { $0.type == LessonRecord.typeShiftedSource }.count, 1)
        XCTAssertEqual(lessons.filter { $0.type == LessonRecord.typeShiftedTarget }.count, 1)
        XCTAssertEqual(lessons.filter { $0.type == LessonRecord.typeNoLessons }.count, 1)

        let shiftedSrc = lessons.first(where: { $0.type == LessonRecord.typeShiftedSource })
        XCTAssertEqual(shiftedSrc?.displayDate, SchoolDate(year: 2025, month: 3, day: 10))
        XCTAssertEqual(shiftedSrc?.date, 20250311)
        XCTAssertEqual(shiftedSrc?.displayClassroom, "12")
        XCTAssertEqual(shiftedSrc?.classroom, "24")

        let sub = lessons.first(where: { $0.type == LessonRecord.typeChange })
        XCTAssertEqual(sub?.oldSubjectId, 10)
        XCTAssertEqual(sub?.subjectId, 11)
        XCTAssertFalse(session.metadataList.isEmpty)
    }

    func testParseAttendancesAndTypes() throws {
        let session = makeSession()
        session.lessonRanges[1] = LessonRangeRecord(
            profileId: 1,
            lessonNumber: 1,
            startTime: SchoolTime(hour: 8, minute: 0),
            endTime: SchoolTime(hour: 8, minute: 45)
        )
        session.librusLessons[500] = LibrusLessonRecord(
            profileId: 1,
            lessonId: 500,
            teacherId: 40,
            subjectId: 12
        )

        let typesJSON = """
        {
          "Types": [
            { "Id": 100, "Name": "Obecność", "Short": "ob", "Standard": true, "ColorRGB": "009688" },
            { "Id": 1, "Name": "Nieobecność", "Short": "nb", "Standard": true, "StandardType": { "Id": 1 }, "ColorRGB": "#FF3D00" }
          ]
        }
        """.data(using: .utf8)!
        try LibrusAttendanceEndpoints.parseAttendanceTypesJSON(typesJSON, session: session)

        let attJSON = """
        {
          "Attendances": [
            {
              "Id": "t9001",
              "LessonNo": 1,
              "Date": "2025-03-10",
              "Semester": 2,
              "Type": { "Id": 1 },
              "Lesson": { "Id": 500 },
              "AddedBy": { "Id": 40 },
              "AddDate": "2025-03-10 08:05:00"
            },
            {
              "Id": "t9002",
              "LessonNo": 1,
              "Date": "2025-03-10",
              "Semester": 2,
              "Type": { "Id": 100 },
              "Lesson": { "Id": 500 },
              "AddDate": "2025-03-10 08:05:00"
            }
          ]
        }
        """.data(using: .utf8)!

        let records = try LibrusAttendanceEndpoints.parseAttendanceJSON(attJSON, session: session)
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records[0].id, 9001)
        XCTAssertEqual(records[0].baseType, AttendanceRecord.typeAbsent)
        XCTAssertEqual(records[0].subjectId, 12)
        XCTAssertEqual(records[0].schoolTime, SchoolTime(hour: 8, minute: 0))
        XCTAssertEqual(records[1].baseType, AttendanceRecord.typePresent)
        // Presence does not create unseen attendance metadata
        XCTAssertEqual(session.metadataList.count, 1)
        XCTAssertEqual(session.metadataList.first?.thingId, 9001)
    }

    func testParseEventsLuckyNumberNoticesAndAnnouncements() throws {
        let session = makeSession()

        let eventsJSON = """
        {
          "HomeWorks": [
            {
              "Id": 3001,
              "Date": "2025-03-20",
              "TimeFrom": "09:50",
              "Content": "Sprawdzian z optyki",
              "Category": { "Id": 1 },
              "CreatedBy": { "Id": 15 },
              "Subject": { "Id": 8 },
              "Class": { "Id": 3 },
              "AddDate": "2025-03-10 12:00:00",
              "onlineLessonUrl": { "text": "Meet", "url": "https://meet.example.com/abc" }
            }
          ]
        }
        """.data(using: .utf8)!
        let events = try LibrusAgendaEndpoints.parseEventsJSON(eventsJSON, session: session)
        XCTAssertEqual(events.count, 1)
        XCTAssertTrue(events[0].topic.contains("Sprawdzian z optyki"))
        XCTAssertTrue(events[0].topic.contains("https://meet.example.com/abc"))
        XCTAssertEqual(events[0].schoolDate, SchoolDate(year: 2025, month: 3, day: 20))

        let luckyJSON = """
        {
          "LuckyNumber": {
            "LuckyNumber": 17,
            "LuckyNumberDay": "2025-03-11"
          }
        }
        """.data(using: .utf8)!
        let refToday = SchoolDate(year: 2025, month: 3, day: 11)
        let nextSync = try LibrusCoreEndpoints.parseLuckyNumberJSON(luckyJSON, session: session, referenceToday: refToday)
        XCTAssertEqual(session.luckyNumberList.first?.number, 17)
        XCTAssertEqual(session.luckyNumberList.first?.schoolDate, refToday)
        XCTAssertEqual(nextSync, refToday.combine(with: SchoolTime(hour: 15, minute: 0)))

        let noticeTypesJSON = """
        { "Categories": [{ "Id": 4, "CategoryName": "Pochwała" }] }
        """.data(using: .utf8)!
        try LibrusBehaviourEndpoints.parseNoticeTypesJSON(noticeTypesJSON, session: session)

        let noticesJSON = """
        {
          "Notes": [
            {
              "Id": 88,
              "Date": "2025-03-10",
              "Text": "Wzorowa aktywność na lekcji",
              "Category": { "Id": 4 },
              "Teacher": { "Id": 22 },
              "Positive": 1
            }
          ]
        }
        """.data(using: .utf8)!
        let notices = try LibrusBehaviourEndpoints.parseNoticesJSON(noticesJSON, session: session)
        XCTAssertEqual(notices.count, 1)
        XCTAssertEqual(notices[0].type, NoticeRecord.typePositive)
        XCTAssertEqual(notices[0].category, "Pochwała")

        let announcementsJSON = """
        {
          "SchoolNotices": [
            {
              "Id": "ANN-2025-01",
              "Subject": "Rekolekcje wielkopostne",
              "Content": "Szczegóły w załączniku.",
              "StartDate": "2025-03-24",
              "EndDate": "2025-03-26",
              "AddedBy": { "Id": 2 },
              "CreationDate": "2025-03-10 09:00:00",
              "WasRead": false
            }
          ]
        }
        """.data(using: .utf8)!
        let announcements = try LibrusBehaviourEndpoints.parseAnnouncementsJSON(announcementsJSON, session: session)
        XCTAssertEqual(announcements.count, 1)
        XCTAssertEqual(announcements[0].idString, "ANN-2025-01")
        XCTAssertEqual(announcements[0].id, TextUtilities.crc32("ANN-2025-01"))
        XCTAssertEqual(session.setSeenMetadataList.last?.seen, false)
    }

    func testSynergiaHTMLScrapers() throws {
        let session = makeSession()
        session.subjectList[5] = SubjectRecord(profileId: 1, id: 5, longName: "Matematyka", shortName: "Mat")
        session.teacherList[9] = TeacherRecord(profileId: 1, id: 9, name: "Anna", surname: "Nowak")

        let infoHTML = """
        <table class="form"><tbody>
          <tr><th>Imię</th><td>Jan</td></tr>
          <tr><th>Nazwisko</th><td>Kowalski</td></tr>
          <tr><th>Numer w dzienniku</th><td>14</td></tr>
        </tbody></table>
        """
        XCTAssertEqual(try LibrusSynergiaEndpoints.parseSynergiaInfoHTML(infoHTML), 14)

        let hwListHTML = """
        <table class="myHomeworkTable"><tbody>
          <tr>
            <td>Matematyka</td>
            <td>Anna Nowak</td>
            <td>Zadania z podręcznika str. 42</td>
            <td>Kategoria</td>
            <td>2025-03-10</td>
            <td>10:00</td>
            <td>2025-03-17</td>
            <td>12:00</td>
            <td>Nie</td>
            <td><input type="button" onclick="otworz_w_oknie('/moje_zadania/podglad/7712')" value="Podgląd"></td>
          </tr>
        </tbody></table>
        """
        let hwList = try LibrusSynergiaEndpoints.parseSynergiaHomeworkHTML(
            hwListHTML,
            session: session,
            referenceToday: SchoolDate(year: 2025, month: 3, day: 11)
        )
        XCTAssertEqual(hwList.count, 1)
        XCTAssertEqual(hwList[0].id, 7712)
        XCTAssertEqual(hwList[0].subjectId, 5)
        XCTAssertEqual(hwList[0].teacherId, 9)
        XCTAssertEqual(hwList[0].isHomework, true)

        let hwDetailHTML = """
        <table class="decorated"><tbody>
          <tr><td>Przedmiot</td><td>Matematyka</td></tr>
          <tr><td>Temat</td><td>Rozwiąż równania kwadratowe</td></tr>
          <tr><td>Data</td><td>2025-03-10</td></tr>
          <tr><td>Termin</td><td>2025-03-17</td></tr>
          <tr><td>Nauczyciel</td><td>Anna Nowak</td></tr>
          <tr><td>Treść</td><td><p>Zadania <b>1–5</b> ze strony 42.</p></td></tr>
          <tr><td>Załączniki</td><td><a href="/moje_zadania/pobierz_zalacznik/9988">arkusz.pdf</a></td></tr>
        </tbody></table>
        """
        let detailedHW = try LibrusSynergiaEndpoints.parseSynergiaHomeworkDetailHTML(
            hwDetailHTML,
            event: EventFull(event: hwList[0])
        )
        XCTAssertEqual(detailedHW.event.topic, "Rozwiąż równania kwadratowe")
        XCTAssertEqual(detailedHW.event.homeworkBody, "<p>Zadania <b>1–5</b> ze strony 42.</p>")
        XCTAssertEqual(detailedHW.event.attachments.first, AttachmentInfo(id: 9988, name: "arkusz.pdf", size: -1))
        XCTAssertTrue(detailedHW.event.isDownloaded)

        let msgListHTML = """
        <table class="decorated stretch"><tbody>
          <tr>
            <td><input type="checkbox"></td>
            <td><img src="/img/zalacznik.png"></td>
            <td style="font-weight: bold;">Nowak Anna (Nauczyciel)</td>
            <td><a href="/wiadomosci/1/5/4455/f0">Konsultacje przed maturą</a></td>
            <td>2025-03-10 15:30:00</td>
          </tr>
        </tbody></table>
        """
        let msgs = try LibrusSynergiaEndpoints.parseSynergiaMessagesHTML(msgListHTML, type: MessageRecord.typeReceived, session: session)
        XCTAssertEqual(msgs.count, 1)
        XCTAssertEqual(msgs[0].id, 4455)
        XCTAssertEqual(msgs[0].subject, "Konsultacje przed maturą")
        XCTAssertTrue(msgs[0].hasAttachments)

        let msgDetailHTML = """
        <table class="container-message"><tr>
          <td></td>
          <td>
            <div>Header</div>
            <div><div class="left">Nowak Anna [Nauczyciel]</div></div>
            <div class="container-message-content"><p>Zapraszam w czwartek o 14:00.</p></div>
            <table>
              <tr><th>Plik</th></tr>
              <tr><td>harmonogram.pdf</td><td><img onclick="location.href='/wiadomosci/pobierz_zalacznik/4455/321'"></td></tr>
            </table>
            <div><div class="left">2025-03-10 16:00:00</div></div>
          </td>
        </tr></table>
        """
        let detailedMsg = try LibrusSynergiaEndpoints.parseSynergiaMessageDetailHTML(
            msgDetailHTML,
            message: MessageFull(message: msgs[0]),
            session: session
        )
        XCTAssertEqual(detailedMsg.message.body, "<p>Zapraszam w czwartek o 14:00.</p>")
        XCTAssertEqual(detailedMsg.message.attachments.first, AttachmentInfo(id: 321, name: "harmonogram.pdf", size: -1))
        XCTAssertTrue(detailedMsg.seen)
    }

    func testMessagesXMLParsingAndBase64Decoding() throws {
        let session = makeSession()

        let listXML = """
        <response><GetList><data>
          <ArrayItem>
            <messageId>9102</messageId>
            <topic>Zebranie rodziców</topic>
            <sendDate>2025-03-10 11:20:00</sendDate>
            <readDate></readDate>
            <senderFirstName>Jan</senderFirstName>
            <senderLastName>Zieliński</senderLastName>
            <isAnyFileAttached>1</isAnyFileAttached>
          </ArrayItem>
        </data></GetList></response>
        """
        let list = try LibrusMessagesEndpoints.parseMessagesListXML(listXML, type: MessageRecord.typeReceived, session: session)
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list[0].id, 9102)
        XCTAssertEqual(list[0].subject, "Zebranie rodziców")
        XCTAssertTrue(list[0].hasAttachments)

        let polishBody = "Cześć!\nZebranie odbędzie się w sali 15."
        let bodyBase64 = Data(polishBody.utf8).base64EncodedString()
        let detailXML = """
        <response><GetMessage><data>
          <Message>\(bodyBase64)</Message>
          <senderId>u_999</senderId>
          <senderGroupId>4</senderGroupId>
          <userClass>2A</userClass>
          <readDate>2025-03-10 12:00:00</readDate>
          <attachments>
            <ArrayItem>
              <id>55</id>
              <filename>lista_obecności.pdf</filename>
            </ArrayItem>
          </attachments>
        </data></GetMessage></response>
        """
        let detailed = try LibrusMessagesEndpoints.parseMessageDetailXML(
            detailXML,
            message: MessageFull(message: list[0]),
            session: session
        )
        XCTAssertEqual(detailed.message.body, "Cześć!<br>Zebranie odbędzie się w sali 15.")
        XCTAssertEqual(detailed.message.attachments.first, AttachmentInfo(id: 55, name: "lista_obecności.pdf", size: -1))
        XCTAssertEqual(session.teacherList[list[0].senderId ?? -1]?.loginId, "u_999")

        let typesXML = """
        <response><GetTypes><data><list>
          <ArrayItem><id>teachers</id><name>Nauczyciele</name></ArrayItem>
          <ArrayItem><id>tutors</id><name>Wychowawcy</name></ArrayItem>
        </list></data></GetTypes></response>
        """
        let rTypes = try LibrusMessagesEndpoints.parseRecipientTypesXML(typesXML)
        XCTAssertEqual(rTypes.count, 2)
        XCTAssertEqual(rTypes[0].id, "teachers")

        let recipientsXML = """
        <response><GetListForType><data>
          <ArrayItem>
            <label>Grupa 2A</label>
            <list>
              <ArrayItem><id>401</id><label>Kowalczyk Ewa</label></ArrayItem>
            </list>
          </ArrayItem>
        </data></GetListForType></response>
        """
        let recipients = try LibrusMessagesEndpoints.parseRecipientListXML(
            recipientsXML,
            typeId: "teachers",
            typeName: "Nauczyciele",
            session: session
        )
        XCTAssertEqual(recipients.count, 1)
        XCTAssertEqual(recipients[0].loginId, "401")
        XCTAssertEqual(recipients[0].fullName, "Ewa Kowalczyk")

        let sendXML = "<response><SendMessage><status>ok</status><data>9999</data></SendMessage></response>"
        XCTAssertEqual(try LibrusMessagesEndpoints.parseSendMessageResponseXML(sendXML), 9999)

        let dlXML = "<response><GetFileDownloadLink><downloadLink>https://sandbox.librus.pl/download?singleUseKey=abc</downloadLink></GetFileDownloadLink></response>"
        XCTAssertEqual(
            try LibrusMessagesEndpoints.parseAttachmentDownloadLinkXML(dlXML),
            "https://sandbox.librus.pl/download?singleUseKey=abc"
        )
    }
}
