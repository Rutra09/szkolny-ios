// szkolny-ios/Sources/SzkolnyApp/Components/CommonComponents.swift

import SwiftUI
import UIKit
import SzkolnyCore

public struct UnreadDotView: View {
    public init() {}

    public var body: some View {
        Circle()
            .fill(Color.accentColor)
            .frame(width: 9, height: 9)
            .overlay(
                Circle()
                    .stroke(Color(uiColor: .systemBackground), lineWidth: 1.5)
            )
            .accessibilityLabel("Nieprzeczytane")
    }
}

public struct GradeBadgeView: View {
    public let name: String
    public let colorHex: Int
    public let isUnseen: Bool
    public let isImproved: Bool
    public let size: CGFloat

    public init(
        name: String,
        colorHex: Int,
        isUnseen: Bool = false,
        isImproved: Bool = false,
        size: CGFloat = 38
    ) {
        self.name = name
        self.colorHex = colorHex
        self.isUnseen = isUnseen
        self.isImproved = isImproved
        self.size = size
    }

    private var badgeColor: Color {
        Color(argbHex: colorHex)
    }

    private var displayFontSize: CGFloat {
        let len = name.count
        if len <= 2 {
            return size * 0.45
        } else if len <= 4 {
            return size * 0.34
        } else {
            return size * 0.26
        }
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(badgeColor.opacity(isImproved ? 0.52 : 1.0))
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .stroke(isImproved ? badgeColor : Color.white.opacity(0.18), lineWidth: isImproved ? 1.5 : 1)
                )
                .overlay(
                    Text(name.isEmpty ? "?" : name)
                        .font(.system(size: displayFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .strikethrough(isImproved, color: .white.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .padding(.horizontal, 3)
                )

            if isUnseen {
                UnreadDotView()
                    .offset(x: 3, y: -3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ocena \(name)\(isUnseen ? ", nowa" : "")\(isImproved ? ", poprawiona" : "")")
    }
}

public struct EmptyStateView: View {
    public let systemImage: String
    public let title: String
    public let subtitle: String

    public init(systemImage: String, title: String, subtitle: String) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(subtitle)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

public struct SyncProgressBanner: View {
    public let progress: SyncProgress

    public init(progress: SyncProgress) {
        self.progress = progress
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(progress.stepMessage)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("\(Int((max(0, min(1, progress.progress)) * 100).rounded()))%")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: max(0, min(1, progress.progress)), total: 1.0)
                .progressViewStyle(.linear)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.subtleBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
    }
}

public struct ProfileAvatarView: View {
    public let name: String
    public let size: CGFloat

    public init(name: String, size: CGFloat = 36) {
        self.name = name
        self.size = size
    }

    private var initials: String {
        let parts = name
            .split(whereSeparator: { $0.isWhitespace })
            .prefix(2)
        let letters = parts.compactMap { $0.first }.map { String($0).uppercased() }.joined()
        return letters.isEmpty ? "?" : letters
    }

    private var avatarColor: Color {
        let palette: [Int] = [
            0xFF1976D2, 0xFF00897B, 0xFF2E7D32, 0xFF6A1B9A,
            0xFFD84315, 0xFF0277BD, 0xFF5D4037, 0xFF455A64
        ]
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return Color(argbHex: palette[abs(hash) % palette.count])
    }

    public var body: some View {
        Circle()
            .fill(avatarColor.gradient)
            .frame(width: size, height: size)
            .overlay(
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            )
            .accessibilityHidden(true)
    }
}

public struct CardSectionView<Content: View>: View {
    public let title: String
    public let systemImage: String
    private let content: () -> Content

    public init(
        title: String,
        systemImage: String,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            AppTheme.cardBackground,
            in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(AppTheme.subtleBorder, lineWidth: 0.5)
        )
    }
}

public struct HTMLTextView: View {
    public let html: String
    @State private var renderedText: AttributedString?

    public init(html: String) {
        self.html = html
    }

    public var body: some View {
        Group {
            if let renderedText {
                Text(renderedText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(TextUtilities.htmlToPlainText(html))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.body)
        .tint(.accentColor)
        .task(id: html) {
            renderedText = Self.buildAttributedString(from: html)
        }
    }

    private static func buildAttributedString(from rawHTML: String) -> AttributedString? {
        let trimmed = rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return AttributedString("") }

        let wrapped = """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <style>
        body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; font-size: 16px; line-height: 1.45; }
        p { margin: 0 0 8px 0; }
        </style>
        </head>
        <body>\(trimmed)</body>
        </html>
        """

        if let data = wrapped.data(using: .utf8),
           let nsAttr = try? NSAttributedString(
               data: data,
               options: [
                   .documentType: NSAttributedString.DocumentType.html,
                   .characterEncoding: String.Encoding.utf8.rawValue
               ],
               documentAttributes: nil
           ) {
            let mutable = NSMutableAttributedString(attributedString: nsAttr)
            let fullRange = NSRange(location: 0, length: mutable.length)
            // Remove hardcoded black foreground color so system dark/light mode colors work cleanly
            mutable.removeAttribute(.foregroundColor, range: fullRange)
            mutable.removeAttribute(.backgroundColor, range: fullRange)

            // Detect plain-text URLs that were not wrapped in <a>
            if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
                let text = mutable.string
                let matches = detector.matches(in: text, options: [], range: fullRange)
                for match in matches {
                    if let url = match.url,
                       mutable.attribute(.link, at: match.range.location, effectiveRange: nil) == nil {
                        mutable.addAttribute(.link, value: url, range: match.range)
                    }
                }
            }

            if var converted = try? AttributedString(mutable, including: \.uiKit) {
                converted.foregroundColor = nil
                return converted
            }
        }

        let plain = TextUtilities.htmlToPlainText(rawHTML)
        return AttributedString(plain)
    }
}
