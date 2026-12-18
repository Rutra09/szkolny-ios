// szkolny-ios/Sources/SzkolnyApp/Components/CommonComponents.swift

import SwiftUI
import UIKit
import SzkolnyCore

/// Original Szkolny.eu red unread indicator (`res/drawable/unread_red_circle.xml`).
public struct UnreadDotView: View {
    public let size: CGFloat

    public init(size: CGFloat = 10) {
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(Color(argbHex: 0xFFD32F2F))
            .frame(width: size, height: size)
            .accessibilityLabel("Nieprzeczytane")
    }
}

/// Circular Material 3 `primaryContainer` icon container used on every Szkolny.eu Home card
/// (`AppStyle.M3.Button.IconButton.Filled.Container`).
public struct SzkolnyCircleIcon: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let systemImage: String
    public let size: CGFloat

    public init(systemImage: String, size: CGFloat = 40) {
        self.systemImage = systemImage
        self.size = size
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        Circle()
            .fill(palette.primaryContainer)
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(palette.onPrimaryContainer)
            )
            .accessibilityHidden(true)
    }
}

/// Material 3 Floating Action Button (`primaryContainer`, 16pt corner radius).
public struct SzkolnyFAB: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let systemImage: String
    public let accessibilityLabel: String
    public let action: () -> Void

    public init(systemImage: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(palette.onPrimaryContainer)
                .frame(width: 56, height: 56)
                .background(
                    palette.primaryContainer,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.18), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Material 3 underline tab bar matching Szkolny.eu Android `TabLayout`.
public struct SzkolnyM3TabBar<Tab: Hashable & Identifiable>: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let tabs: [Tab]
    @Binding public var selection: Tab
    public let title: (Tab) -> String

    public init(tabs: [Tab], selection: Binding<Tab>, title: @escaping (Tab) -> String) {
        self.tabs = tabs
        self._selection = selection
        self.title = title
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(tabs) { tab in
                    let isSelected = tab == selection
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selection = tab
                        }
                    } label: {
                        VStack(spacing: 0) {
                            Text(title(tab))
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.primary : palette.onSurfaceVariant)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 6)
                                .frame(maxWidth: .infinity)

                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(isSelected ? palette.primary : Color.clear)
                                .frame(height: 3)
                                .padding(.horizontal, 12)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(palette.surfaceContainerHigh)

            Divider()
                .overlay(palette.outlineVariant.opacity(0.6))
        }
    }
}

/// Material 3 outlined button toggle group (`MaterialButtonToggleGroup` from `attendance_summary_fragment.xml`).
public struct SzkolnySegmentedToggle<Option: Hashable & Identifiable>: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let options: [Option]
    @Binding public var selection: Option
    public let title: (Option) -> String

    public init(options: [Option], selection: Binding<Option>, title: @escaping (Option) -> String) {
        self.options = options
        self._selection = selection
        self.title = title
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)

        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                let isSelected = option == selection
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 5) {
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.caption2.weight(.bold))
                        }
                        Text(title(option))
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? palette.onSecondaryContainer : palette.onSurface)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 8)
                    .background(isSelected ? palette.secondaryContainer : Color.clear)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if index < options.count - 1 {
                    Rectangle()
                        .fill(palette.outline.opacity(0.6))
                        .frame(width: 1)
                }
            }
        }
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(palette.outline.opacity(0.65), lineWidth: 1)
        )
    }
}

/// Exact SwiftUI port of `szkolny-android` `GradeView.kt`:
/// - `compact` mode: small 4pt-rounded chip (`bg_rounded_4dp` / `bg_rounded_4dp_outline`) used in collapsed subject rows and Home recent grades.
/// - `big` mode: 36x36 8pt-rounded square (`bg_rounded_8dp` / `bg_rounded_8dp_outline`) used in expanded grade rows (`grades_item_grade.xml`).
/// - Proposed grades use outlined style with grade-colored border and primary text.
public struct SzkolnyGradeChip: View {
    @Environment(\.colorScheme) private var colorScheme

    public enum Style {
        case compact
        case big(CGFloat = 36)
    }

    public let text: String
    public let colorHex: Int
    public let isProposed: Bool
    public let isImproved: Bool
    public let style: Style

    public init(
        text: String,
        colorHex: Int,
        isProposed: Bool = false,
        isImproved: Bool = false,
        style: Style = .compact
    ) {
        self.text = text
        self.colorHex = colorHex
        self.isProposed = isProposed
        self.isImproved = isImproved
        self.style = style
    }

    private var fillColor: Color {
        Color(argbHex: colorHex)
    }

    private var foregroundColor: Color {
        if isProposed {
            return colorScheme == .dark ? Color(argbHex: 0xFFE0E2EA) : Color(argbHex: 0xFF181C21)
        }
        return Color.gradeTextColor(onBackgroundHex: colorHex)
    }

    public var body: some View {
        let displayText = text.trimmingCharacters(in: .whitespaces).isEmpty ? " " : text
        switch style {
        case .compact:
            Text(displayText)
                .font(.system(size: 13.5, weight: .semibold))
                .strikethrough(isImproved, color: foregroundColor)
                .foregroundStyle(foregroundColor)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .frame(minWidth: 22, minHeight: 22)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isProposed ? Color.clear : fillColor.opacity(isImproved ? 0.55 : 1.0))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(isProposed ? fillColor : Color.clear, lineWidth: 1.5)
                )

        case .big(let size):
            let fontSize: CGFloat = displayText.count <= 2 ? size * 0.52 : (displayText.count <= 4 ? size * 0.36 : size * 0.28)
            Text(displayText)
                .font(.system(size: fontSize, weight: .semibold))
                .strikethrough(isImproved, color: foregroundColor)
                .foregroundStyle(foregroundColor)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.horizontal, 3)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isProposed ? Color.clear : fillColor.opacity(isImproved ? 0.55 : 1.0))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(isProposed ? fillColor : Color.clear, lineWidth: 2)
                )
        }
    }
}

/// Exact SwiftUI port of `szkolny-android` `AttendanceView` (`bg_rounded_8dp` / `bg_rounded_4dp`).
public struct SzkolnyAttendanceBadge: View {
    public let symbol: String
    public let colorHex: Int
    public let compact: Bool

    public init(symbol: String, colorHex: Int, compact: Bool = false) {
        self.symbol = symbol
        self.colorHex = colorHex
        self.compact = compact
    }

    public var body: some View {
        let fg = Color.gradeTextColor(onBackgroundHex: colorHex)
        if compact {
            Text(symbol.isEmpty ? "?" : symbol)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(fg)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Color(argbHex: colorHex),
                    in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                )
        } else {
            Text(symbol.isEmpty ? "?" : symbol)
                .font(.system(size: symbol.count <= 2 ? 17 : 13, weight: .semibold))
                .foregroundStyle(fg)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 36, height: 36)
                .background(
                    Color(argbHex: colorHex),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
        }
    }
}

/// Exact SwiftUI port of `szkolny-android` `AttendanceBar` (20pt tall horizontal stacked proportional bar).
public struct SzkolnyAttendanceBar: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let buckets: [AttendanceStatBucket]
    public let height: CGFloat

    public init(buckets: [AttendanceStatBucket], height: CGFloat = 18) {
        self.buckets = buckets
        self.height = height
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        let total = max(1, buckets.reduce(0) { $0 + $1.count })

        GeometryReader { geo in
            HStack(spacing: 1) {
                if buckets.isEmpty {
                    Rectangle().fill(palette.surfaceVariant)
                } else {
                    ForEach(buckets) { bucket in
                        let fraction = CGFloat(bucket.count) / CGFloat(total)
                        Rectangle()
                            .fill(Color(argbHex: bucket.colorHex))
                            .frame(width: max(2, geo.size.width * fraction))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .frame(height: height)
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
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.46, weight: .semibold))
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
        lineWidth: CGFloat = 9,
        size: CGFloat = 80,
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
                .stroke(ringColor.opacity(0.20), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.35), value: clamped)

            if !primaryText.isEmpty || !secondaryText.isEmpty {
                VStack(spacing: 1) {
                    if !primaryText.isEmpty {
                        Text(primaryText)
                            .font(.system(size: size * 0.22, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.primary)
                    }
                    if !secondaryText.isEmpty {
                        Text(secondaryText)
                            .font(.system(size: max(9, size * 0.115), weight: .regular))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .frame(width: size, height: size)
    }
}

/// Backward-compatible GradeBadgeView updated to Szkolny.eu `GradeView` flat Material 3 appearance.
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
        size: CGFloat = 36
    ) {
        self.name = name
        self.colorHex = colorHex
        self.isUnseen = isUnseen
        self.isImproved = isImproved
        self.isImprovement = isImprovement
        self.weight = weight
        self.size = size
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            SzkolnyGradeChip(
                text: name,
                colorHex: colorHex,
                isProposed: false,
                isImproved: isImproved,
                style: .big(size)
            )

            if isUnseen {
                UnreadDotView(size: 10)
                    .offset(x: 3, y: -3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ocena \(name)\(isUnseen ? ", nowa" : "")\(isImproved ? ", poprawiona" : "")")
    }
}

public struct EmptyStateView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let systemImage: String
    public let title: String
    public let subtitle: String

    public init(systemImage: String, title: String, subtitle: String) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(palette.primary.opacity(0.75))

            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.primary)
                .multilineTextAlignment(.center)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(palette.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 32)
    }
}

public struct SyncProgressBanner: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    public let progress: SyncProgress

    public init(progress: SyncProgress) {
        self.progress = progress
    }

    public var body: some View {
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                    .tint(palette.primary)
                Text(progress.stepMessage)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.onSurface)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("\(Int((max(0, min(1, progress.progress)) * 100).rounded()))%")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(palette.onSurfaceVariant)
            }
            ProgressView(value: max(0, min(1, progress.progress)), total: 1.0)
                .progressViewStyle(.linear)
                .tint(palette.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            palette.surfaceContainerHighest,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(palette.outlineVariant, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.14), radius: 8, y: 4)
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
            .fill(avatarColor)
            .frame(width: size, height: size)
            .overlay(
                Text(initials)
                    .font(.system(size: size * 0.40, weight: .medium))
                    .foregroundStyle(.white)
            )
            .accessibilityHidden(true)
    }
}

/// Szkolny.eu Material 3 Filled Card with circular `primaryContainer` header icon
/// (`card_home.xml` + `IconicsMaterialButton`).
public struct CardSectionView<Content: View>: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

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
        let palette = AppTheme.palette(for: appState.settings.colorTheme, colorScheme: colorScheme)
        VStack(alignment: .leading, spacing: 12) {
            if let onTapHeader {
                Button(action: onTapHeader) {
                    headerRow(palette: palette)
                }
                .buttonStyle(.plain)
            } else {
                headerRow(palette: palette)
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .szkolnyCard(cornerRadius: AppTheme.homeCardCornerRadius, useHighestContainer: true)
    }

    private func headerRow(palette: SzkolnyPalette) -> some View {
        HStack(spacing: 12) {
            SzkolnyCircleIcon(systemImage: systemImage, size: 40)
            Text(title)
                .font(.headline)
                .foregroundStyle(palette.primary)
            Spacer(minLength: 4)
            if let trailingLabel, !trailingLabel.isEmpty {
                Text(trailingLabel)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.primary)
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
            mutable.removeAttribute(.foregroundColor, range: fullRange)
            mutable.removeAttribute(.backgroundColor, range: fullRange)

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
