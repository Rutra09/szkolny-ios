// szkolny-ios/Sources/SzkolnyApp/Theme/AppTheme.swift

import SwiftUI
import UIKit
import SzkolnyCore

public extension Color {
    /// Initializes a `Color` from a signed 32-bit ARGB integer (Android format: `0xAARRGGBB`).
    init(argbHex: Int) {
        let unsigned = UInt32(truncatingIfNeeded: argbHex)
        let alphaByte = (unsigned >> 24) & 0xFF
        let redByte = (unsigned >> 16) & 0xFF
        let greenByte = (unsigned >> 8) & 0xFF
        let blueByte = unsigned & 0xFF

        let alpha = (alphaByte == 0 && unsigned != 0) ? 1.0 : Double(alphaByte) / 255.0
        let red = Double(redByte) / 255.0
        let green = Double(greenByte) / 255.0
        let blue = Double(blueByte) / 255.0

        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    /// Initializes a `Color` from a 64-bit ARGB integer (`0xAARRGGBB`).
    init(argbHex64: Int64) {
        self.init(argbHex: Int(truncatingIfNeeded: argbHex64))
    }
}

public enum AppTheme {
    public static let cardCornerRadius: CGFloat = 18
    public static let badgeCornerRadius: CGFloat = 12

    public static func accentColor(for theme: AppColorTheme) -> Color {
        switch theme {
        case .blue:
            return Color(argbHex: 0xFF1976D2)
        case .teal:
            return Color(argbHex: 0xFF00897B)
        case .green:
            return Color(argbHex: 0xFF2E7D32)
        case .purple:
            return Color(argbHex: 0xFF6A1B9A)
        case .red:
            return Color(argbHex: 0xFFC62828)
        case .orange:
            return Color(argbHex: 0xFFEF6C00)
        }
    }

    public static func secondaryAccentColor(for theme: AppColorTheme) -> Color {
        switch theme {
        case .blue: return Color(argbHex: 0xFF0288D1)
        case .teal: return Color(argbHex: 0xFF00ACC1)
        case .green: return Color(argbHex: 0xFF43A047)
        case .purple: return Color(argbHex: 0xFF8E24AA)
        case .red: return Color(argbHex: 0xFFE53935)
        case .orange: return Color(argbHex: 0xFFFB8C00)
        }
    }

    public static func heroGradient(for theme: AppColorTheme) -> LinearGradient {
        LinearGradient(
            colors: [accentColor(for: theme), secondaryAccentColor(for: theme)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static func gradeColor(forAverage value: Float) -> Color {
        if value >= 4.75 { return .green }
        if value >= 3.75 { return Color(argbHex: 0xFF1976D2) }
        if value >= 2.75 { return .orange }
        return .red
    }

    public static var cardBackground: Color {
        Color(uiColor: .secondarySystemGroupedBackground)
    }

    public static var elevatedBackground: Color {
        Color(uiColor: .tertiarySystemGroupedBackground)
    }

    public static var pageBackground: Color {
        Color(uiColor: .systemGroupedBackground)
    }

    public static var subtleBorder: Color {
        Color(uiColor: .separator).opacity(0.35)
    }
}

public struct HIGCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    public let cornerRadius: CGFloat
    public let padding: CGFloat?

    public init(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat? = nil) {
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        let base = content
            .modifier(OptionalPaddingModifier(padding: padding))
            .background(
                AppTheme.cardBackground,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        Color(uiColor: .separator).opacity(colorScheme == .dark ? 0.38 : 0.16),
                        lineWidth: 0.75
                    )
            )
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0 : 0.045),
                radius: 10,
                x: 0,
                y: 4
            )
        return base
    }
}

private struct OptionalPaddingModifier: ViewModifier {
    let padding: CGFloat?

    func body(content: Content) -> some View {
        if let padding {
            content.padding(padding)
        } else {
            content
        }
    }
}

public extension View {
    func higCard(cornerRadius: CGFloat = AppTheme.cardCornerRadius, padding: CGFloat? = nil) -> some View {
        modifier(HIGCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
