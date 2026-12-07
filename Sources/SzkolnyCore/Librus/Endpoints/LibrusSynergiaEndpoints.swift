// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusSynergiaEndpoints.swift

import Foundation
import GRDB
import SwiftSoup

public enum LibrusSynergiaEndpoints {
    // MARK: - Sync & Action Fetchers

    public static func fetchInfo(
        session: LibrusSessionData,
        client: LibrusSynergiaClient
    ) async throws {
        let (html, _) = try await client.synergiaGet(tag: "LibrusSynergiaInfo", endpoint: "informacja")
        if let studentNumber = try parseSynergiaInfoHTML(html), var profile = session.profile {
            profile.studentNumber = studentNumber
            session.profile = profile
        }
        session.setSyncNext(endpointId: .synergiaInfo, syncInSeconds: LibrusConstants.monthSeconds)
    }

    public static func fetchHomework(
        session: LibrusSessionData,
        client: LibrusSynergiaClient,
        db: AppDatabase
    ) async throws {
        let profile = session.profile
        let fromDate: SchoolDate
        if let profile, profile.empty {
            fromDate = profile.semester1Start
        } else {
            fromDate = .today()
        }
        let toDate = SchoolDate.today().addingDays(7)

        let (html, _) = try await client.synergiaGet(
            tag: "LibrusSynergiaHomework",
            endpoint: "moje_zadania",
            method: .post,
            parameters: [
                ("dataOd", fromDate.isoDateString),
                ("dataDo", toDate.isoDateString),
                ("przedmiot", "-1")
            ]
        )

        var lessonsByDate: [Int: [LessonRecord]] = [:]
        if session.profileId != -1 {
            let pid = session.profileId
            if let rows = try? await db.writer.read({ try LessonRecord.filter(Column("profileId") == pid).fetchAll($0) }) {
                lessonsByDate = Dictionary(grouping: rows.filter { $0.date != nil }, by: { $0.date! })
            }
        }

        _ = try parseSynergiaHomeworkHTML(html, session: session, lessonsByDate: lessonsByDate)
        session.setSyncNext(
            endpointId: .synergiaHomework,
            syncInSeconds: 5 * LibrusConstants.hourSeconds,
            forceFeatureType: .homework
        )
    }

    public static func fetchHomeworkDetail(
        session: LibrusSessionData,
        client: LibrusSynergiaClient,
        event: EventFull
    ) async throws -> EventFull {
        let (html, _) = try await client.synergiaGet(
            tag: "LibrusSynergiaGetHomework",
            endpoint: "moje_zadania/podglad/\(event.id)"
        )
        let updated = try parseSynergiaHomeworkDetailHTML(html, event: event)
        session.eventList.append(updated.event)
        session.eventListReplace = true
        return updated
    }

    public static func fetchMessages(
        session: LibrusSessionData,
        client: LibrusSynergiaClient,
        type: Int
    ) async throws {
        let endpoint: String
        let syncEndpointId: LibrusEndpointID
        switch type {
        case MessageRecord.typeReceived:
            endpoint = "wiadomosci/5"
            syncEndpointId = .messagesReceived
        case MessageRecord.typeSent:
            endpoint = "wiadomosci/6"
            syncEndpointId = .messagesSent
        default:
            throw ApiError(tag: "LibrusSynergiaGetMessages", code: .notImplemented)
        }

        let (html, _) = try await client.synergiaGet(tag: "LibrusSynergiaGetMessages", endpoint: endpoint)
        _ = try parseSynergiaMessagesHTML(html, type: type, session: session)

        if type == MessageRecord.typeReceived {
            session.setSyncNext(endpointId: syncEndpointId, syncInSeconds: EndpointTimerRecord.syncAlways)
        } else {
            session.setSyncNext(endpointId: syncEndpointId, syncInSeconds: LibrusConstants.daySeconds, forceFeatureType: .messagesSent)
        }
    }

    public static func fetchMessageDetail(
        session: LibrusSessionData,
        client: LibrusSynergiaClient,
        message: MessageFull
    ) async throws -> MessageFull {
        let endpoint = message.message.isSent
            ? "wiadomosci/1/6/\(message.id)/f0"
            : "wiadomosci/1/5/\(message.id)/f0"
        let (html, _) = try await client.synergiaGet(tag: "LibrusSynergiaGetMessage", endpoint: endpoint)
        let updated = try parseSynergiaMessageDetailHTML(html, message: message, session: session)

        if !message.seen {
            session.setSeenMetadataList.append(MetadataRecord(
                profileId: message.message.profileId,
                thingType: .message,
                thingId: message.id,
                seen: true,
                notified: true
            ))
        }
        session.messageRecipientList.append(contentsOf: updated.recipients)
        session.messageList.append(updated.message)
        session.messageListReplace = true
        return updated
    }

    public static func markAllAnnouncementsAsRead(
        session: LibrusSessionData,
        client: LibrusSynergiaClient,
        db: AppDatabase
    ) async throws {
        _ = try await client.synergiaGet(tag: "LibrusSynergiaMarkAllAnnouncementsAsRead", endpoint: "ogloszenia")
        try BadgeManager(db: db).markAllSeen(profileId: session.profileId, type: .announcement)
    }

    public static func downloadHomeworkAttachment(
        client: LibrusSynergiaClient,
        messagesClient: LibrusMessagesClient,
        attachmentId: Int64,
        destinationURL: URL
    ) async throws -> URL {
        let redirectURL = try await client.redirectUrlGet(
            tag: "LibrusSynergiaHomeworkGetAttachment",
            urlString: "\(LibrusConstants.synergiaHomeworkAttachmentURL)/\(attachmentId)"
        )
        return try await LibrusMessagesEndpoints.downloadFromSandboxLink(
            downloadLink: redirectURL,
            messagesClient: messagesClient,
            destinationURL: destinationURL
        )
    }

    public static func downloadMessageAttachment(
        client: LibrusSynergiaClient,
        messagesClient: LibrusMessagesClient,
        messageId: Int64,
        attachmentId: Int64,
        destinationURL: URL
    ) async throws -> URL {
        let redirectURL = try await client.redirectUrlGet(
            tag: "LibrusSynergiaGetAttachment",
            urlString: "\(LibrusConstants.synergiaMessagesAttachmentURL)/\(messageId)/\(attachmentId)"
        )
        return try await LibrusMessagesEndpoints.downloadFromSandboxLink(
            downloadLink: redirectURL,
            messagesClient: messagesClient,
            destinationURL: destinationURL
        )
    }

    // MARK: - Public Pure HTML Parsers

    public static func parseSynergiaInfoHTML(_ html: String) throws -> Int? {
        let doc = try SwiftSoup.parse(html)
        guard let tbody = try doc.select("table.form tbody").first() else { return nil }
        let rows = tbody.children()
        guard rows.size() > 2 else { return nil }
        let numText = try rows.get(2).select("td").text().trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = Int(numText) { return direct }
        return try rows.get(2).select("td").last()?.text()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .last
            .flatMap { Int($0) }
    }

    @discardableResult
    public static func parseSynergiaHomeworkHTML(
        _ html: String,
        session: LibrusSessionData,
        lessonsByDate: [Int: [LessonRecord]] = [:],
        referenceToday: SchoolDate = .today()
    ) throws -> [EventRecord] {
        let doc = try SwiftSoup.parse(html)
        var parsed: [EventRecord] = []

        if let tbody = try doc.select("table.myHomeworkTable > tbody").first() {
            for row in tbody.children() {
                let cols = row.children()
                guard cols.size() >= 10 else { continue }

                let subjectName = (try? cols.get(0).text().trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""
                let subjectId = session.subjectList.values.first(where: { $0.longName == subjectName })?.id ?? -1

                let teacherName = (try? cols.get(1).text().trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""
                let teacherId = session.teacherList.values.first(where: { $0.fullName == teacherName })?.id ?? -1

                let topic = (try? cols.get(2).text().trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""
                let addedDateStr = (try? cols.get(4).text().trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""
                let eventDateStr = (try? cols.get(6).text().trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""

                guard let eventDate = SchoolDate.fromYMD(eventDateStr) else { continue }
                let addedDate = SchoolDate.fromYMD(addedDateStr) ?? eventDate

                let onclick = (try? cols.get(9).select("input").attr("onclick")) ?? ""
                guard let id = extractFirstMatch(pattern: #"/podglad/([0-9]+)'"#, in: onclick).flatMap(Int64.init) else {
                    continue
                }

                let startTime = lessonsByDate[eventDate.value]?
                    .first(where: { $0.subjectId == subjectId })?
                    .displayStartTime

                let isSeen = (session.profile?.empty ?? false) || eventDate < referenceToday

                let event = EventRecord(
                    profileId: session.profileId,
                    id: id,
                    date: eventDate,
                    time: startTime,
                    topic: topic,
                    color: nil,
                    type: EventRecord.typeHomework,
                    teacherId: teacherId,
                    subjectId: subjectId,
                    teamId: session.teamClass?.id ?? -1,
                    addedDate: addedDate.millis,
                    isDownloaded: false
                )
                parsed.append(event)
                session.eventList.append(event)
                session.metadataList.append(MetadataRecord(
                    profileId: session.profileId,
                    thingType: .homework,
                    thingId: id,
                    seen: isSeen,
                    notified: isSeen
                ))
            }
        }

        session.toRemove.append(.events(type: EventRecord.typeHomework))
        return parsed
    }

    public static func parseSynergiaHomeworkDetailHTML(_ html: String, event: EventFull) throws -> EventFull {
        let doc = try SwiftSoup.parse(html)
        let rows = try doc.select("table.decorated tbody > tr")
        var updated = event

        if rows.size() > 1 {
            let topicCells = try rows.get(1).select("td")
            if topicCells.size() > 1 {
                updated.event.topic = try topicCells.get(1).text().trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        if rows.size() > 5 {
            let bodyCells = try rows.get(5).select("td")
            if bodyCells.size() > 1 {
                updated.event.homeworkBody = try bodyCells.get(1).html().trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        var attachments: [AttachmentInfo] = []
        if rows.size() > 6 {
            for link in try rows.get(6).select("a") {
                let href = try link.attr("href")
                if let lastPart = href.split(separator: "/").last, let attId = Int64(lastPart) {
                    let filename = try link.text().trimmingCharacters(in: .whitespacesAndNewlines)
                    attachments.append(AttachmentInfo(id: attId, name: filename, size: -1))
                }
            }
        }
        updated.event.attachments = attachments
        updated.event.isDownloaded = true
        return updated
    }

    @discardableResult
    public static func parseSynergiaMessagesHTML(
        _ html: String,
        type: Int,
        session: LibrusSessionData
    ) throws -> [MessageRecord] {
        let doc = try SwiftSoup.parse(html)
        let rows = try doc.select(".decorated.stretch tbody > tr")
        var parsed: [MessageRecord] = []

        for row in rows {
            let cols = row.children()
            guard cols.size() >= 5,
                  let href = try row.select("a").first()?.attr("href"),
                  let idStr = extractFirstMatch(pattern: #"/wiadomosci/[0-9]+/[0-9]+/([0-9]+)/"#, in: href),
                  let id = Int64(idStr) else {
                continue
            }

            let subject = try cols.get(3).text().trimmingCharacters(in: .whitespacesAndNewlines)
            let sentDate = SchoolDate.parseISOTimestampMillis(try cols.get(4).text().trimmingCharacters(in: .whitespacesAndNewlines))
            let rawPerson = try cols.get(2).text().split(separator: "(").first.map(String.init) ?? ""
            let personName = TextUtilities.fixName(rawPerson)
            let teacher = session.getOrCreateTeacherByLastFirst(personName)
            let isRead = (try cols.get(2).attr("style")).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let hasAttachments = !(try cols.get(1).select("img").isEmpty())

            let senderId: Int64? = (type == MessageRecord.typeReceived) ? teacher.id : nil
            let receiverId: Int64 = (type == MessageRecord.typeReceived) ? -1 : teacher.id
            let isSeenOrNotified: Bool = (type == MessageRecord.typeSent) ? true : (isRead || (session.profile?.empty ?? false))

            let msg = MessageRecord(
                profileId: session.profileId,
                id: id,
                type: type,
                subject: subject,
                body: nil,
                senderId: senderId,
                addedDate: sentDate,
                hasAttachments: hasAttachments
            )
            let rec = MessageRecipientRecord(
                profileId: session.profileId,
                id: receiverId,
                replyId: -1,
                readDate: isRead ? 1 : 0,
                messageId: id,
                fullName: teacher.fullName
            )

            parsed.append(msg)
            session.messageList.append(msg)
            session.messageRecipientList.append(rec)
            session.setSeenMetadataList.append(MetadataRecord(
                profileId: session.profileId,
                thingType: .message,
                thingId: id,
                seen: isSeenOrNotified,
                notified: isSeenOrNotified
            ))
        }

        return parsed
    }

    public static func parseSynergiaMessageDetailHTML(
        _ html: String,
        message: MessageFull,
        session: LibrusSessionData
    ) throws -> MessageFull {
        let doc = try SwiftSoup.parse(html)
        let containerRows = try doc.select(".container-message tr")
        guard !containerRows.isEmpty() else { return message }
        let firstRow = containerRows.get(0)
        guard firstRow.children().size() > 1 else { return message }

        let messageElement = firstRow.child(1)
        let children = messageElement.children()
        let detailsElement = children.size() > 1 ? children.get(1) : nil
        let readElement = children.size() > 0 ? children.last() : nil

        let body = try messageElement.select(".container-message-content").html()

        var updated = message
        updated.message.body = body
        updated.seen = true

        var attachments: [AttachmentInfo] = []
        if children.size() >= 5 {
            let attRows = try children.get(3).select("tr")
            for idx in 1..<attRows.size() {
                let row = attRows.get(idx)
                guard row.children().size() > 0 else { continue }
                let filename = try row.child(0).text().trimmingCharacters(in: .whitespacesAndNewlines)
                let onclick = try row.select("img").attr("onclick")
                if let attIdStr = extractFirstMatch(pattern: #"wiadomosci\\?/pobierz_zalacznik\\?/[0-9]+?\\?/([0-9]+)"#, in: onclick),
                   let attId = Int64(attIdStr) {
                    attachments.append(AttachmentInfo(id: attId, name: filename, size: -1))
                }
            }
        }
        updated.message.attachments = attachments

        var recipients: [MessageRecipientRecord] = []
        if updated.message.isReceived {
            if let detailsElement, detailsElement.children().size() > 0 {
                let senderFullName = try detailsElement.child(0).select(".left").text()
                if let groupName = extractFirstMatch(pattern: #"\[(.+?)\]"#, in: senderFullName),
                   let senderId = updated.message.senderId,
                   var teacher = session.teacherList[senderId] {
                    let (tType, desc) = mapSynergiaRole(groupName.trimmingCharacters(in: .whitespacesAndNewlines))
                    teacher.setTeacherType(tType)
                    if let desc { teacher.typeDescription = desc }
                    session.teacherList[senderId] = teacher
                }
            }

            let readDateText = (try? readElement?.select(".left").text().trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""
            let readDate = readDateText.isEmpty ? Int64(0) : SchoolDate.parseISOTimestampMillis(readDateText)
            let ownName = session.profile?.accountOwnerName
            recipients.append(MessageRecipientRecord(
                profileId: session.profileId,
                id: -1,
                readDate: readDate,
                messageId: updated.id,
                fullName: ownName
            ))
        } else if updated.message.isSent {
            if let readElement {
                let receiverRows = try readElement.select("tr")
                for idx in 1..<receiverRows.size() {
                    let row = receiverRows.get(idx)
                    guard row.children().size() >= 2 else { continue }
                    let receiverFull = try row.child(0).text()
                    let rawName = receiverFull.split(separator: "(").first.map(String.init) ?? ""
                    let receiverName = TextUtilities.swapFirstLastName(rawName)
                    let teacher = session.teacherList.values.first(where: { $0.fullName == receiverName })
                    let readText = try row.child(1).text().trimmingCharacters(in: .whitespacesAndNewlines)
                    let readDate: Int64 = (readText.uppercased() == "NIE" || readText.isEmpty)
                        ? 0
                        : SchoolDate.parseISOTimestampMillis(readText)

                    recipients.append(MessageRecipientRecord(
                        profileId: session.profileId,
                        id: teacher?.id ?? -1,
                        readDate: readDate,
                        messageId: updated.id,
                        fullName: receiverName
                    ))
                }
            }
        }

        updated.recipients = recipients
        return updated
    }

    private static func mapSynergiaRole(_ groupName: String) -> (Int, String?) {
        switch groupName {
        case "Pomoc techniczna Librus", "SuperAdministrator":
            return (TeacherRecord.typeSuperAdmin, nil)
        case "Administrator szkoły":
            return (TeacherRecord.typeSchoolAdmin, nil)
        case "Dyrektor Szkoły":
            return (TeacherRecord.typePrincipal, nil)
        case "Nauczyciel":
            return (TeacherRecord.typeTeacher, nil)
        case "Rodzic", "Opiekun":
            return (TeacherRecord.typeParent, nil)
        case "Sekretariat":
            return (TeacherRecord.typeSecretariat, nil)
        case "Uczeń":
            return (TeacherRecord.typeStudent, nil)
        case "Pedagog/Psycholog szkolny":
            return (TeacherRecord.typePedagogue, nil)
        case "Pracownik biblioteki":
            return (TeacherRecord.typeLibrarian, nil)
        case "Inny specjalista":
            return (TeacherRecord.typeSpecialist, nil)
        case "Jednostka Nadrzędna":
            return (TeacherRecord.typeOther, "Jednostka Nadrzędna")
        case "Jednostka Samorządu Terytorialnego":
            return (TeacherRecord.typeOther, "Jednostka Samorządu Terytorialnego")
        default:
            return (TeacherRecord.typeOther, nil)
        }
    }

    private static func extractFirstMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }
}
