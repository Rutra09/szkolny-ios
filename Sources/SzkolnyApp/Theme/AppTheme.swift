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
    public static let cardCornerRadius: CGFloat = 16
    public static let badgeCornerRadius: CGFloat = 10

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

    public static var cardBackground: Color {
        Color(uiColor: .secondarySystemGroupedBackground)
    }

    public static var pageBackground: Color {
        Color(uiColor: .systemGroupedBackground)
    }

    public static var subtleBorder: Color {
        Color(uiColor: .separator).opacity(0.35)
    }
}
