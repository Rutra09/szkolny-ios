// szkolny-ios/Sources/SzkolnyCore/Managers/NoteAttachmentStorage.swift

import Foundation

public enum NoteAttachmentStorage {
    public static func defaultRootURL() -> URL {
        let fm = FileManager.default
        let appSupport = (try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? fm.temporaryDirectory
        return appSupport
            .appendingPathComponent("Szkolny", isDirectory: true)
            .appendingPathComponent("NoteAttachments", isDirectory: true)
    }

    public static func importFile(
        from sourceURL: URL,
        profileId: Int,
        noteId: Int64,
        rootURL: URL? = nil
    ) throws -> NoteAttachment {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }
        let data = try Data(contentsOf: sourceURL)
        let rawName = sourceURL.lastPathComponent
        let fileName = rawName.isEmpty ? "zalacznik" : rawName
        let mime = mimeType(forFileName: fileName)
        return try importData(
            data,
            fileName: fileName,
            mimeType: mime,
            profileId: profileId,
            noteId: noteId,
            rootURL: rootURL
        )
    }

    public static func importData(
        _ data: Data,
        fileName: String,
        mimeType: String,
        profileId: Int,
        noteId: Int64,
        rootURL: URL? = nil
    ) throws -> NoteAttachment {
        let id = UUID().uuidString
        let sanitized = sanitizeFileName(fileName)
        let relativePath = "profile_\(profileId)/note_\(noteId)/\(id)_\(sanitized)"
        let root = rootURL ?? defaultRootURL()
        let destURL = root.appendingPathComponent(relativePath)
        let dir = destURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try data.write(to: destURL, options: .atomic)
        return NoteAttachment(
            id: id,
            fileName: fileName.isEmpty ? sanitized : fileName,
            relativePath: relativePath,
            mimeType: mimeType,
            fileSizeBytes: Int64(data.count)
        )
    }

    public static func fileURL(for attachment: NoteAttachment, rootURL: URL? = nil) -> URL {
        (rootURL ?? defaultRootURL()).appendingPathComponent(attachment.relativePath)
    }

    public static func deleteAttachment(_ attachment: NoteAttachment, rootURL: URL? = nil) {
        let url = fileURL(for: attachment, rootURL: rootURL)
        try? FileManager.default.removeItem(at: url)
    }

    public static func deleteAttachments(_ attachments: [NoteAttachment], rootURL: URL? = nil) {
        for item in attachments {
            deleteAttachment(item, rootURL: rootURL)
        }
    }

    public static func formattedByteSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }

    public static func mimeType(forFileName fileName: String) -> String {
        let ext = URL(fileURLWithPath: fileName).pathExtension.lowercased()
        switch ext {
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "heic", "heif": return "image/heic"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "pdf": return "application/pdf"
        case "txt", "md", "csv", "log": return "text/plain"
        case "doc", "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case "xls", "xlsx": return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        case "ppt", "pptx": return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        case "zip": return "application/zip"
        default: return "application/octet-stream"
        }
    }

    private static func sanitizeFileName(_ name: String) -> String {
        let base = URL(fileURLWithPath: name).lastPathComponent
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let cleaned = base.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let str = String(cleaned)
        return str.isEmpty ? "plik" : str
    }
}
