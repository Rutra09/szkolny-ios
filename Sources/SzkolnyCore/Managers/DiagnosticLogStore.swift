// szkolny-ios/Sources/SzkolnyCore/Managers/DiagnosticLogStore.swift

import Foundation

public enum DiagnosticLogLevel: String, Sendable, Codable, CaseIterable, Hashable {
    case info = "INFO"
    case warning = "WARN"
    case error = "ERR"
    case network = "HTTP"
}

public struct DiagnosticLogEntry: Identifiable, Sendable, Codable, Hashable {
    public let id: UUID
    public let timestamp: Date
    public let level: DiagnosticLogLevel
    public let tag: String
    public let message: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        level: DiagnosticLogLevel,
        tag: String,
        message: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.level = level
        self.tag = tag
        self.message = message
    }

    public func formattedLine(with formatter: DateFormatter? = nil) -> String {
        let df = formatter ?? Self.defaultDateFormatter()
        return "[\(df.string(from: timestamp))] [\(level.rawValue)] [\(tag)] \(message)"
    }

    public static func defaultDateFormatter() -> DateFormatter {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return df
    }
}

public final class DiagnosticLogStore: @unchecked Sendable {
    public static let shared = DiagnosticLogStore()

    private let maxEntries: Int
    private let lock = NSLock()
    private var buffer: [DiagnosticLogEntry] = []
    private let fileURL: URL?

    private static let redactionRegexes: [(NSRegularExpression, String)] = {
        let definitions: [(String, String, NSRegularExpression.Options)] = [
            // Bearer / Basic authorization headers or standalone bearer tokens
            (#"(?i)(Bearer\s+)[A-Za-z0-9._~+/=-]+"#, "$1[REDACTED]", []),
            (#"(?i)(Basic\s+)[A-Za-z0-9+/=]+"#, "$1[REDACTED]", []),
            // Librus DZIENNIKSID cookie or key-value
            (#"(?i)(DZIENNIKSID\s*[=:]\s*)[^\s;,\r\n"']+"#, "$1[REDACTED]", []),
            // Query parameters carrying sensitive values
            (#"(?i)([?&](?:access_token|refresh_token|code|pin|password|passwd|token|g-recaptcha-response)=)[^&\s]+"#, "$1[REDACTED]", []),
            // JSON string fields carrying secrets
            (#"(?i)("(?:access_token|refresh_token|accessToken|refreshToken|token|password|passwd|pin|code|username|email|g-recaptcha-response|csrfToken|csrf_token|_token)"\s*:\s*")[^"]*(")"#, "$1[REDACTED]$2", []),
            // Form key=value pairs in logs (excluding benign grant_type etc.)
            (#"(?i)\b(password|passwd|pin|refresh_token|access_token|g-recaptcha-response)=[^\s&\r\n]+"#, "$1=[REDACTED]", []),
            // Autologin token path segment /LogowaniePoTokenie/<token>/
            (#"(?i)(LogowaniePoTokenie/)[A-Za-z0-9._~+/=-]+"#, "$1[REDACTED]", []),
            // Standalone JWT tokens
            (#"\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{6,}\b"#, "[REDACTED_JWT]", []),
            // Email addresses
            (#"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b"#, "[REDACTED_EMAIL]", [])
        ]
        return definitions.compactMap { pattern, template, options in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
                return nil
            }
            return (regex, template)
        }
    }()

    public init(maxEntries: Int = 500, persistToFile: Bool = true, fileURL: URL? = nil) {
        self.maxEntries = max(1, maxEntries)
        if let fileURL {
            self.fileURL = fileURL
        } else if persistToFile {
            self.fileURL = Self.defaultLogFileURL()
        } else {
            self.fileURL = nil
        }
        loadPersistedTail()
    }

    public func log(_ level: DiagnosticLogLevel, tag: String, _ message: String) {
        let scrubbedTag = Self.redactSecrets(tag)
        let scrubbedMessage = Self.redactSecrets(message)
        let entry = DiagnosticLogEntry(
            level: level,
            tag: scrubbedTag,
            message: scrubbedMessage
        )

        lock.lock()
        buffer.append(entry)
        if buffer.count > maxEntries {
            buffer.removeFirst(buffer.count - maxEntries)
        }
        let snapshot = buffer
        let targetURL = fileURL
        lock.unlock()

        if let targetURL {
            persist(snapshot, to: targetURL)
        }
    }

    public func info(_ tag: String, _ message: String) {
        log(.info, tag: tag, message)
    }

    public func warning(_ tag: String, _ message: String) {
        log(.warning, tag: tag, message)
    }

    public func error(_ tag: String, _ message: String) {
        log(.error, tag: tag, message)
    }

    public func network(_ tag: String, _ message: String) {
        log(.network, tag: tag, message)
    }

    public func entries(levelFilter: Set<DiagnosticLogLevel>? = nil) -> [DiagnosticLogEntry] {
        lock.lock()
        let copy = buffer
        lock.unlock()

        guard let levelFilter else { return copy }
        return copy.filter { levelFilter.contains($0.level) }
    }

    public func clear() {
        lock.lock()
        buffer.removeAll(keepingCapacity: true)
        let targetURL = fileURL
        lock.unlock()

        if let targetURL {
            try? FileManager.default.removeItem(at: targetURL)
        }
    }

    public func exportText(header: String? = nil, levelFilter: Set<DiagnosticLogLevel>? = nil) -> String {
        let items = entries(levelFilter: levelFilter)
        let df = DiagnosticLogEntry.defaultDateFormatter()
        var lines: [String] = []
        if let header, !header.isEmpty {
            lines.append(Self.redactSecrets(header, collapseNewlines: false))
            lines.append("---")
        }
        if items.isEmpty {
            lines.append("(brak wpisów w logach)")
        } else {
            lines.reserveCapacity(items.count + 2)
            for item in items {
                lines.append(item.formattedLine(with: df))
            }
        }
        return lines.joined(separator: "\n")
    }

    public static func redactSecrets(_ text: String, collapseNewlines: Bool = true) -> String {
        var result = text
        for (regex, replacement) in redactionRegexes {
            let range = NSRange(result.startIndex..., in: result)
            result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: replacement)
        }
        let formatted = collapseNewlines
            ? result
                .replacingOccurrences(of: "\r\n", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
            : result
        if formatted.count > 1200 {
            return String(formatted.prefix(1200)) + "…"
        }
        return formatted
    }

    private func loadPersistedTail() {
        guard let fileURL,
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([DiagnosticLogEntry].self, from: data) else {
            return
        }
        if decoded.count > maxEntries {
            buffer = Array(decoded.suffix(maxEntries))
        } else {
            buffer = decoded
        }
    }

    private func persist(_ entries: [DiagnosticLogEntry], to url: URL) {
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func defaultLogFileURL() -> URL? {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fm.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("Szkolny", isDirectory: true)
            .appendingPathComponent("diagnostic_logs.json")
    }
}
