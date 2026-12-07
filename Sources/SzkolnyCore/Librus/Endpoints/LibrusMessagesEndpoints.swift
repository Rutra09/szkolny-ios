// szkolny-ios/Sources/SzkolnyCore/Librus/Endpoints/LibrusMessagesEndpoints.swift

import Foundation
import SwiftSoup

public enum LibrusMessagesEndpoints {
    // MARK: - Sync & Action Fetchers

    public static func fetchList(
        session: LibrusSessionData,
        client: LibrusMessagesClient,
        type: Int,
        archived: Bool = false
    ) async throws {
        let module: String
        let endpointId: LibrusEndpointID
        switch type {
        case MessageRecord.typeReceived:
            module = "Inbox/action/GetList"
            endpointId = .messagesReceived
        case MessageRecord.typeSent:
            module = "Outbox/action/GetList"
            endpointId = .messagesSent
        default:
            throw ApiError(tag: "LibrusMessagesGetList", code: .notImplemented)
        }

        let (xml, _, _) = try await client.messagesRequest(
            tag: "LibrusMessagesGetList",
            module: module,
            parameters: [("archive", archived ? "1" : "0")],
            sessionId: session.messagesSessionId
        )

        _ = try parseMessagesListXML(xml, type: type, session: session)

        if type == MessageRecord.typeReceived {
            session.setSyncNext(endpointId: endpointId, syncInSeconds: EndpointTimerRecord.syncAlways)
        } else {
            session.setSyncNext(endpointId: endpointId, syncInSeconds: LibrusConstants.daySeconds, forceFeatureType: .messagesSent)
        }
    }

    public static func fetchMessageDetail(
        session: LibrusSessionData,
        client: LibrusMessagesClient,
        message: MessageFull
    ) async throws -> MessageFull {
        let (xml, _, _) = try await client.messagesRequest(
            tag: "LibrusMessagesGetMessage",
            module: "GetMessage",
            parameters: [
                ("messageId", String(message.id)),
                ("archive", "0")
            ],
            sessionId: session.messagesSessionId
        )
        let updated = try parseMessageDetailXML(xml, message: message, session: session)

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

    public static func fetchRecipientList(
        session: LibrusSessionData,
        client: LibrusMessagesClient
    ) async throws -> [TeacherRecord] {
        let (typesXML, _, _) = try await client.messagesRequest(
            tag: "LibrusMessagesGetRecipientList",
            module: "Receivers/action/GetTypes",
            parameters: [("includeClass", "1")],
            sessionId: session.messagesSessionId
        )
        let types = try parseRecipientTypesXML(typesXML)

        for entry in types where entry.id != "contactsGroups" {
            let (listXML, _, _) = try await client.messagesRequest(
                tag: "LibrusMessagesGetRecipientList",
                module: "Receivers/action/GetListForType",
                parameters: [("receiverType", entry.id)],
                sessionId: session.messagesSessionId
            )
            _ = try parseRecipientListXML(listXML, typeId: entry.id, typeName: entry.name, session: session)
        }

        session.replaceTeachers = true
        if var profile = session.profile {
            profile.lastReceiversSync = Int64(Date().timeIntervalSince1970 * 1000)
            session.profile = profile
        }

        return session.teacherList.values
            .filter { !($0.loginId ?? "").isEmpty }
            .sorted { $0.fullNameLastFirst.localizedCaseInsensitiveCompare($1.fullNameLastFirst) == .orderedAscending }
    }

    public static func sendMessage(
        session: LibrusSessionData,
        client: LibrusMessagesClient,
        recipients: [TeacherRecord],
        subject: String,
        text: String
    ) async throws -> MessageFull? {
        let receiverIDs = recipients.compactMap(\.loginId).filter { !$0.isEmpty }.joined(separator: ",")
        let subjectB64 = Data(subject.utf8).base64EncodedString()
        let textB64 = Data(text.utf8).base64EncodedString()
        let actionsB64 = Data("<Actions/>".utf8).base64EncodedString()

        let (xml, _, _) = try await client.messagesRequest(
            tag: "LibrusMessagesSendMessage",
            module: "SendMessage",
            parameters: [
                ("topic", subjectB64),
                ("message", textB64),
                ("receivers", receiverIDs),
                ("actions", actionsB64)
            ],
            sessionId: session.messagesSessionId
        )

        guard let sentId = try parseSendMessageResponseXML(xml) else {
            throw ApiError(tag: "LibrusMessagesSendMessage", code: .librusMessagesError, responseSnippet: xml)
        }

        try await fetchList(session: session, client: client, type: MessageRecord.typeSent)
        if let sentRecord = session.messageList.first(where: { $0.isSent && $0.id == sentId }) {
            let recs = session.messageRecipientList.filter { $0.messageId == sentId }
            return MessageFull(message: sentRecord, senderName: "Ja", recipients: recs, seen: true)
        }
        return nil
    }

    public static func downloadAttachment(
        session: LibrusSessionData,
        client: LibrusMessagesClient,
        messageId: Int64,
        attachmentId: Int64,
        destinationURL: URL
    ) async throws -> URL {
        let (xml, _, _) = try await client.messagesRequest(
            tag: "LibrusMessagesGetAttachment",
            module: "GetFileDownloadLink",
            parameters: [
                ("fileId", String(attachmentId)),
                ("msgId", String(messageId)),
                ("archive", "0")
            ],
            sessionId: session.messagesSessionId
        )
        guard let downloadLink = try parseAttachmentDownloadLinkXML(xml), !downloadLink.isEmpty else {
            throw ApiError(tag: "LibrusMessagesGetAttachment", code: .librusMessagesAttachmentNotFound, responseSnippet: xml)
        }

        return try await downloadFromSandboxLink(
            downloadLink: downloadLink,
            messagesClient: client,
            destinationURL: destinationURL
        )
    }

    public static func downloadFromSandboxLink(
        downloadLink: String,
        messagesClient: LibrusMessagesClient,
        destinationURL: URL
    ) async throws -> URL {
        if downloadLink.contains("CSDownloadFailed") {
            throw ApiError(tag: "LibrusSandboxDownload", code: .librusMessagesAttachmentNotFound, responseSnippet: downloadLink)
        }

        if let key = extractSandboxKey(from: downloadLink) {
            for attempt in 0..<6 {
                let json = try await messagesClient.sandboxPost(
                    tag: "LibrusSandboxDownload",
                    action: "CSCheckKey",
                    parameters: [("singleUseKey", key)]
                )
                let status = json["status"] as? String
                if status == "ready" {
                    guard let dlURL = URL(string: "\(LibrusConstants.sandboxBaseURL)CSDownload&singleUseKey=\(key)") else {
                        throw ApiError(tag: "LibrusSandboxDownload", code: .fileDownload)
                    }
                    return try await messagesClient.sandboxDownload(url: dlURL, method: .post, destinationURL: destinationURL)
                } else if status == "not_downloaded_yet" {
                    if attempt == 5 {
                        throw ApiError(tag: "LibrusSandboxDownload", code: .fileDownload)
                    }
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                } else {
                    throw ApiError(tag: "LibrusSandboxDownload", code: .librusMessagesOther)
                }
            }
            throw ApiError(tag: "LibrusSandboxDownload", code: .fileDownload)
        } else {
            let directString = downloadLink.hasSuffix("/get") ? downloadLink : "\(downloadLink)/get"
            guard let dlURL = URL(string: directString) else {
                throw ApiError(tag: "LibrusSandboxDownload", code: .fileDownload)
            }
            return try await messagesClient.sandboxDownload(url: dlURL, method: .get, destinationURL: destinationURL)
        }
    }

    // MARK: - Public Pure XML Parsers

    @discardableResult
    public static func parseMessagesListXML(
        _ xml: String,
        type: Int,
        session: LibrusSessionData
    ) throws -> [MessageRecord] {
        let doc = try SwiftSoup.parse(xml, "", Parser.xmlParser())
        guard let dataNode = try doc.select("GetList data").first() else {
            return []
        }

        var parsed: [MessageRecord] = []
        for element in dataNode.children() {
            let idText = try element.select("messageId").text().trimmingCharacters(in: .whitespacesAndNewlines)
            guard let id = Int64(idText) else { continue }

            let subject = try element.select("topic").text().trimmingCharacters(in: .whitespacesAndNewlines)
            let readDateText = try element.select("readDate").text().trimmingCharacters(in: .whitespacesAndNewlines)
            let readDate: Int64 = readDateText.isEmpty ? 0 : SchoolDate.parseISOTimestampMillis(readDateText)
            let sendDate = SchoolDate.parseISOTimestampMillis(try element.select("sendDate").text().trimmingCharacters(in: .whitespacesAndNewlines))

            let firstTag = (type == MessageRecord.typeReceived) ? "senderFirstName" : "receiverFirstName"
            let lastTag = (type == MessageRecord.typeReceived) ? "senderLastName" : "receiverLastName"
            let firstName = TextUtilities.fixName(try element.select(firstTag).text())
            let lastName = TextUtilities.fixName(try element.select(lastTag).text())

            let teacher = session.getOrCreateTeacher(firstName: firstName, lastName: lastName)
            let senderId: Int64? = (type == MessageRecord.typeReceived) ? teacher.id : nil
            let receiverId: Int64 = (type == MessageRecord.typeReceived) ? -1 : teacher.id
            let hasAttachments = (try element.select("isAnyFileAttached").text().trimmingCharacters(in: .whitespacesAndNewlines)) == "1"
            let isSeenOrNotified = (type == MessageRecord.typeSent) ? true : (readDate > 0 || (session.profile?.empty ?? false))

            let msg = MessageRecord(
                profileId: session.profileId,
                id: id,
                type: type,
                subject: subject,
                body: nil,
                senderId: senderId,
                addedDate: sendDate,
                hasAttachments: hasAttachments
            )
            let rec = MessageRecipientRecord(
                profileId: session.profileId,
                id: receiverId,
                replyId: -1,
                readDate: readDate,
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

    public static func parseMessageDetailXML(
        _ xml: String,
        message: MessageFull,
        session: LibrusSessionData
    ) throws -> MessageFull {
        let doc = try SwiftSoup.parse(xml, "", Parser.xmlParser())
        guard let msgNode = try doc.select("response GetMessage data").first() else {
            return message
        }

        let rawBase64 = try msgNode.select("Message").text()
        let decodedBody = TextUtilities.decodeBase64UTF8(rawBase64)
            .replacingOccurrences(of: "\n", with: "<br>")
            .replacingOccurrences(of: "<![CDATA[", with: "")
            .replacingOccurrences(of: "]]>", with: "")

        var updated = message
        updated.message.body = decodedBody
        updated.seen = true

        var attachments: [AttachmentInfo] = []
        for attItem in try msgNode.select("attachments ArrayItem") {
            let attIdStr = try attItem.select("id").text().trimmingCharacters(in: .whitespacesAndNewlines)
            guard let attId = Int64(attIdStr) else { continue }
            let filename = try attItem.select("filename").text().trimmingCharacters(in: .whitespacesAndNewlines)
            attachments.append(AttachmentInfo(id: attId, name: filename, size: -1))
        }
        updated.message.attachments = attachments

        var recipients: [MessageRecipientRecord] = []
        if updated.message.isReceived {
            let senderLoginId = try msgNode.select("senderId").text().trimmingCharacters(in: .whitespacesAndNewlines)
            let senderGroupId = Int(try msgNode.select("senderGroupId").text().trimmingCharacters(in: .whitespacesAndNewlines))
            let userClass = try msgNode.select("userClass").text().trimmingCharacters(in: .whitespacesAndNewlines)

            if let senderId = updated.message.senderId, var teacher = session.teacherList[senderId] {
                if !senderLoginId.isEmpty { teacher.loginId = senderLoginId }
                let (tType, desc) = mapXMLSenderGroup(senderGroupId, userClass: userClass.isEmpty ? nil : userClass)
                teacher.setTeacherType(tType)
                if (teacher.typeDescription ?? "").isEmpty, let desc {
                    teacher.typeDescription = desc
                }
                session.teacherList[senderId] = teacher
            }

            let readDateText = try msgNode.select("readDate").text().trimmingCharacters(in: .whitespacesAndNewlines)
            let readDate: Int64 = readDateText.isEmpty ? 0 : SchoolDate.parseISOTimestampMillis(readDateText)
            recipients.append(MessageRecipientRecord(
                profileId: session.profileId,
                id: -1,
                messageId: updated.id,
                readDate: readDate,
                fullName: session.profile?.accountOwnerName
            ))
        } else if updated.message.isSent {
            for receiver in try msgNode.select("receivers ArrayItem") {
                let firstName = TextUtilities.fixName(try receiver.select("firstName").text())
                let lastName = TextUtilities.fixName(try receiver.select("lastName").text())
                let loginId = try receiver.select("receiverId").text().trimmingCharacters(in: .whitespacesAndNewlines)
                let readText = try receiver.select("readed").text().trimmingCharacters(in: .whitespacesAndNewlines)
                let readDate: Int64 = readText.isEmpty ? 0 : SchoolDate.parseISOTimestampMillis(readText)

                var teacherId: Int64 = -1
                if let match = session.teacherList.values.first(where: { $0.name == firstName && $0.surname == lastName }) {
                    teacherId = match.id
                    if !loginId.isEmpty {
                        var copy = match
                        copy.loginId = loginId
                        session.teacherList[copy.id] = copy
                    }
                }

                recipients.append(MessageRecipientRecord(
                    profileId: session.profileId,
                    id: teacherId,
                    messageId: updated.id,
                    readDate: readDate,
                    fullName: TextUtilities.buildFullName(first: firstName, last: lastName)
                ))
            }
        }

        updated.recipients = recipients
        return updated
    }

    public static func parseRecipientTypesXML(_ xml: String) throws -> [(id: String, name: String)] {
        let doc = try SwiftSoup.parse(xml, "", Parser.xmlParser())
        var result: [(id: String, name: String)] = []
        for item in try doc.select("response GetTypes data list ArrayItem") {
            let id = try item.select("> id").first()?.text().trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = try item.select("> name").first()?.text().trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !id.isEmpty && !name.isEmpty {
                result.append((id, name))
            }
        }
        return result
    }

    @discardableResult
    public static func parseRecipientListXML(
        _ xml: String,
        typeId: String,
        typeName: String,
        session: LibrusSessionData
    ) throws -> [TeacherRecord] {
        let doc = try SwiftSoup.parse(xml, "", Parser.xmlParser())
        guard let dataNode = try doc.select("response GetListForType data").first() else {
            return []
        }

        var collected: [TeacherRecord] = []
        for child in dataNode.children() where child.tagName() == "ArrayItem" {
            try processRecipientElement(child, typeId: typeId, typeName: typeName, listName: nil, session: session, collected: &collected)
        }
        return collected
    }

    private static func processRecipientElement(
        _ element: Element,
        typeId: String,
        typeName: String,
        listName: String?,
        session: LibrusSessionData,
        collected: inout [TeacherRecord]
    ) throws {
        if let listEl = element.children().first(where: { $0.tagName() == "list" }) {
            let groupLabel = try element.children().first(where: { $0.tagName() == "label" })?.text() ?? ""
            for nested in listEl.children() where nested.tagName() == "ArrayItem" {
                try processRecipientElement(nested, typeId: typeId, typeName: typeName, listName: groupLabel, session: session, collected: &collected)
            }
            return
        }

        guard let idStr = try element.children().first(where: { $0.tagName() == "id" })?.text().trimmingCharacters(in: .whitespacesAndNewlines),
              let id = Int64(idStr),
              let label = try element.children().first(where: { $0.tagName() == "label" })?.text() else {
            return
        }

        let fullNameLastFirst: String
        let description: String?
        if (typeId == "parentsCouncil" || typeId == "schoolParentsCouncil"),
           let range = label.range(of: " - ", options: .backwards) {
            fullNameLastFirst = TextUtilities.fixName(String(label[..<range.lowerBound]))
            description = String(label[range.upperBound...])
        } else {
            fullNameLastFirst = TextUtilities.fixName(label)
            description = nil
        }

        var typeDescription: String?
        let tType: Int
        switch typeId {
        case "tutors": tType = TeacherRecord.typeEducator
        case "teachers": tType = TeacherRecord.typeTeacher
        case "classParents", "guardians": tType = TeacherRecord.typeParent
        case "parentsCouncil":
            typeDescription = [listName, description].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ": ")
            tType = TeacherRecord.typeParentsCouncil
        case "schoolParentsCouncil":
            typeDescription = [listName, description].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ": ")
            tType = TeacherRecord.typeSchoolParentsCouncil
        case "pedagogue": tType = TeacherRecord.typePedagogue
        case "librarian": tType = TeacherRecord.typeLibrarian
        case "admin": tType = TeacherRecord.typeSchoolAdmin
        case "secretary": tType = TeacherRecord.typeSecretariat
        case "sadmin": tType = TeacherRecord.typeSuperAdmin
        default:
            typeDescription = typeName
            tType = TeacherRecord.typeOther
        }

        var teacher = session.teacherList.values.first { candidate in
            candidate.fullNameLastFirst == fullNameLastFirst
                && ((tType != TeacherRecord.typeSchoolAdmin && tType != TeacherRecord.typePedagogue) || candidate.isType(tType))
        }

        if teacher == nil {
            var firstName = fullNameLastFirst
            var surname = ""
            if typeId == "sadmin" && id == 2 {
                firstName = "Pomoc"
                surname = "Techniczna LIBRUS"
            } else {
                let split = TextUtilities.splitLastFirst(fullNameLastFirst)
                if !split.surname.isEmpty {
                    surname = split.surname
                    firstName = split.name
                }
            }
            teacher = TeacherRecord(profileId: session.profileId, id: id, name: firstName, surname: surname)
        }

        if var resolved = teacher {
            resolved.loginId = String(id)
            resolved.setTeacherType(tType)
            if (resolved.typeDescription ?? "").isEmpty, let typeDescription, !typeDescription.isEmpty {
                resolved.typeDescription = typeDescription
            }
            session.teacherList[resolved.id] = resolved
            collected.append(resolved)
        }
    }

    public static func parseSendMessageResponseXML(_ xml: String) throws -> Int64? {
        let doc = try SwiftSoup.parse(xml, "", Parser.xmlParser())
        guard let sendNode = try doc.select("response SendMessage").first() else { return nil }
        let status = try sendNode.select("status").text().trimmingCharacters(in: .whitespacesAndNewlines)
        guard status == "ok" else { return nil }
        let dataStr = try sendNode.select("data").text().trimmingCharacters(in: .whitespacesAndNewlines)
        return Int64(dataStr)
    }

    public static func parseAttachmentDownloadLinkXML(_ xml: String) throws -> String? {
        let doc = try SwiftSoup.parse(xml, "", Parser.xmlParser())
        let link = try doc.select("response GetFileDownloadLink downloadLink").text().trimmingCharacters(in: .whitespacesAndNewlines)
        return link.isEmpty ? nil : link
    }

    private static func mapXMLSenderGroup(_ groupId: Int?, userClass: String?) -> (Int, String?) {
        switch groupId {
        case 0, 1, 99: return (TeacherRecord.typeSuperAdmin, nil)
        case 2: return (TeacherRecord.typeSchoolAdmin, nil)
        case 3: return (TeacherRecord.typePrincipal, nil)
        case 4: return (TeacherRecord.typeTeacher, nil)
        case 5, 9: return (TeacherRecord.typeParent, userClass)
        case 7: return (TeacherRecord.typeSecretariat, nil)
        case 8: return (TeacherRecord.typeStudent, userClass)
        case 10: return (TeacherRecord.typePedagogue, nil)
        case 11: return (TeacherRecord.typeLibrarian, nil)
        case 12: return (TeacherRecord.typeSpecialist, nil)
        case 21: return (TeacherRecord.typeOther, "Jednostka Nadrzędna")
        case 50: return (TeacherRecord.typeOther, "Jednostka Samorządu Terytorialnego")
        default: return (TeacherRecord.typeOther, nil)
        }
    }

    private static func extractSandboxKey(from downloadLink: String) -> String? {
        let pattern = #"singleUseKey=([0-9A-Za-z_]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: downloadLink, range: NSRange(downloadLink.startIndex..., in: downloadLink)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: downloadLink) else {
            return nil
        }
        return String(downloadLink[range])
    }
}
