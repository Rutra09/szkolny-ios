// szkolny-ios/Sources/SzkolnyCore/Managers/TextUtilities.swift

import Foundation
import SwiftSoup

public enum TextUtilities {
    public static func fixName(_ input: String?) -> String {
        guard let input else { return "" }
        return input
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func buildFullName(first: String?, last: String?) -> String {
        let f = fixName(first)
        let l = fixName(last)
        return [f, l].filter { !$0.isEmpty }.joined(separator: " ")
    }

    public static func shortName(from fullName: String) -> String {
        let parts = fixName(fullName).split(separator: " ")
        guard let first = parts.first else { return "" }
        if parts.count == 1 { return String(first) }
        let rest = parts.dropFirst().joined(separator: " ")
        return "\(first.prefix(1)). \(rest)"
    }

    public static func splitLastFirst(_ fullNameLastFirst: String) -> (surname: String, name: String) {
        let cleaned = fixName(fullNameLastFirst)
        let parts = cleaned.split(separator: " ", maxSplits: 1).map(String.init)
        if parts.count == 2 {
            return (parts[0], parts[1])
        }
        return ("", cleaned)
    }

    public static func swapFirstLastName(_ text: String) -> String {
        let cleaned = fixName(text)
        let parts = cleaned.split(separator: " ").map(String.init)
        guard parts.count >= 2 else { return cleaned }
        let last = parts.first ?? ""
        let rest = parts.dropFirst().joined(separator: " ")
        return "\(rest) \(last)"
    }

    public static func firstLetters(_ text: String) -> String {
        text
            .split(whereSeparator: { $0.isWhitespace || $0 == "-" })
            .compactMap { $0.first }
            .map { String($0).lowercased() }
            .joined()
    }

    public static func crc32(_ string: String) -> Int64 {
        let bytes = Array(string.utf8)
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                let mask = (crc & 1) != 0 ? UInt32(0xEDB8_8320) : 0
                crc = (crc >> 1) ^ mask
            }
        }
        return Int64(crc ^ 0xFFFF_FFFF)
    }

    public static func crc16(_ string: String) -> Int64 {
        let bytes = Array(string.utf8)
        var crc: UInt16 = 0xFFFF
        for byte in bytes {
            crc ^= UInt16(byte)
            for _ in 0..<8 {
                if (crc & 0x0001) != 0 {
                    crc = (crc >> 1) ^ 0xA001
                } else {
                    crc >>= 1
                }
            }
        }
        return Int64(crc)
    }

    public static func htmlToPlainText(_ html: String?) -> String {
        guard let html, !html.isEmpty else { return "" }
        let withNewlines = html
            .replacingOccurrences(of: #"<br\s*/?>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"</p>"#, with: "\n\n", options: [.caseInsensitive])
            .replacingOccurrences(of: #"</div>"#, with: "\n", options: [.caseInsensitive])
        if let doc = try? SwiftSoup.parseBodyFragment(withNewlines),
           let text = try? doc.text() {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return withNewlines
            .replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func decodeBase64UTF8(_ raw: String) -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")
        var padded = cleaned
        let rem = padded.count % 4
        if rem > 0 {
            padded += String(repeating: "=", count: 4 - rem)
        }
        guard let data = Data(base64Encoded: padded, options: .ignoreUnknownCharacters) else {
            return raw
        }
        return String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? raw
    }

    public static func escapeXML(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
