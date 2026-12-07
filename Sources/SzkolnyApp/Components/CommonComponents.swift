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

public struct IconBadgeView: View {
    public let systemImage: String
    public let color: Color
    public let size: CGFloat

    public init(systemImage: String, color: Color, size: CGFloat = 30) {
        self.systemImage = systemImage
        self.color = color
        self.size = size
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(color.gradient)
            .frame(width: size, height: size)
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .stroke(Color.white.opacity(0.22), lineWidth: 0.75)
            )
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.48, weight: .semibold))
                    .foregroundStyle(.white)
            )
            .accessibilityHidden(true)
    }
}

public struct CircularGaugeView: View {
    public let progress: Double
    public let ringColor: Color
    public let lineWidth: CGFloat
    public let size: CGFloat
    public let primaryText: String
    public let secondaryText: String

    public init(
        progress: Double,
        ringColor: Color,
        lineWidth: CGFloat = 10,
        size: CGFloat = 86,
        primaryText: String,
        secondaryText: String
    ) {
        self.progress = progress
        self.ringColor = ringColor
        self.lineWidth = lineWidth
        self.size = size
        self.primaryText = primaryText
        self.secondaryText = secondaryText
    }

    public var body: some View {
        let clamped = min(max(progress, 0), 1)
        ZStack {
            Circle()
                .stroke(ringColor.opacity(0.16), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    ringColor.gradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: clamped)

            VStack(spacing: 1) {
                Text(primaryText)
                    .font(.system(size: size * 0.22, weight: .bold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(.primary)
                Text(secondaryText)
                    .font(.system(size: max(9, size * 0.115), weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: size, height: size)
    }
}

public struct GradeBadgeView: View {
    public let name: String
    public let colorHex: Int
    public let isUnseen: Bool
    public let isImproved: Bool
    public let isImprovement: Bool
    public let weight: Float?
    public let size: CGFloat

    public init(
        name: String,
        colorHex: Int,
        isUnseen: Bool = false,
        isImproved: Bool = false,
        isImprovement: Bool = false,
        weight: Float? = nil,
        size: CGFloat = 40
    ) {
        self.name = name
        self.colorHex = colorHex
        self.isUnseen = isUnseen
        self.isImproved = isImproved
        self.isImprovement = isImprovement
        self.weight = weight
        self.size = size
    }

    private var badgeColor: Color {
        Color(argbHex: colorHex)
    }

    private var displayFontSize: CGFloat {
        let len = name.count
        if len <= 2 {
            return size * 0.44
        } else if len <= 4 {
            return size * 0.33
        } else {
            return size * 0.25
        }
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(badgeColor.gradient.opacity(isImproved ? 0.50 : 1.0))
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                        .stroke(
                            isImproved
                                ? badgeColor
                                : Color.white.opacity(0.28),
                            lineWidth: isImproved ? 1.5 : 0.8
                        )
                )
                .shadow(color: badgeColor.opacity(isImproved ? 0.08 : 0.22), radius: 4, y: 2)
                .overlay(
                    Text(name.isEmpty ? "?" : name)
                        .font(.system(size: displayFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .strikethrough(isImproved, color: .white.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .padding(.horizontal, 4)
                )

            if isUnseen {
                UnreadDotView()
                    .offset(x: 3, y: -3)
            } else if isImprovement || isImproved {
                Circle()
                    .fill(Color.purple)
                    .frame(width: 14, height: 14)
                    .overlay(
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                    )
                    .overlay(
                        Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 1.5)
                    )
                    .offset(x: 4, y: -4)
            }

            if let weight, weight > 0 {
                Text(String(format: "%.0f", weight))
                    .font(.system(size: max(8, size * 0.21), weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().stroke(AppTheme.subtleBorder, lineWidth: 0.5))
                    .frame(maxWidth: size + 8, maxHeight: size + 6, alignment: .bottomTrailing)
                    .offset(x: 4, y: 4)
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
    public let accentColor: Color?
    public let trailingLabel: String?
    public let onTapHeader: (() -> Void)?
    private let content: () -> Content

    public init(
        title: String,
        systemImage: String,
        accentColor: Color? = nil,
        trailingLabel: String? = nil,
        onTapHeader: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.accentColor = accentColor
        self.trailingLabel = trailingLabel
        self.onTapHeader = onTapHeader
        self.content = content
    }

    public var body: some View {
        let iconTint = accentColor ?? Color.accentColor
        VStack(alignment: .leading, spacing: 12) {
            if let onTapHeader {
                Button(action: onTapHeader) {
                    headerRow(iconTint: iconTint, showChevron: true)
                }
                .buttonStyle(.plain)
            } else {
                headerRow(iconTint: iconTint, showChevron: false)
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .higCard()
    }

    private func headerRow(iconTint: Color, showChevron: Bool) -> some View {
        HStack(spacing: 8) {
            IconBadgeView(systemImage: systemImage, color: iconTint, size: 26)
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer(minLength: 4)
            if let trailingLabel, !trailingLabel.isEmpty {
                Text(trailingLabel)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(iconTint)
            }
            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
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
