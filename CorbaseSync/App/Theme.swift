import SwiftUI
import UIKit

enum CorbaseTheme {
    // Surface & border tokens matching Corbase docs/DESIGN_SYSTEM.md
    static let canvas = Color(light: 0xF3F5F8, dark: 0x060608)
    static let rail = Color(light: 0xEAEEF4, dark: 0x09090C)
    static let panel = Color(light: 0xF6F8FB, dark: 0x0B0B0F)
    static let card = Color(light: 0xFFFFFF, dark: 0x0E0E13)
    static let elevated = Color(light: 0xFFFFFF, dark: 0x14141C)
    static let border = Color(light: 0xDDE2EB, dark: 0x2A2A32)
    static let borderStrong = Color(light: 0xC5CDDB, dark: 0x3D3D47)

    // Text tokens
    static let textPrimary = Color(light: 0x10141C, dark: 0xF7F7FA)
    static let textSecondary = Color(light: 0x495264, dark: 0xA4A4B0)
    static let textMuted = Color(light: 0x626B7C, dark: 0x787886)

    // Brand & semantic tokens
    static let accent = Color(light: 0xF08800, dark: 0xFF9F0A)
    static let accentForeground = Color(light: 0xFFFFFF, dark: 0x060608)
    static let success = Color(light: 0x059669, dark: 0x34D399)
    static let error = Color(light: 0xDC2626, dark: 0xF87171)

    // Radii matching Corbase DESIGN_SYSTEM.md
    static let radiusCard: CGFloat = 16
    static let radiusPanel: CGFloat = 12
    static let radiusControl: CGFloat = 8
    static let radiusControlSmall: CGFloat = 6
    static let maxReadableWidth: CGFloat = 520
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(rgb: dark)
                    : UIColor(rgb: light)
            }
        )
    }
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
        let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
        let b = CGFloat(rgb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}
