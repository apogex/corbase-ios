import SwiftUI
import UIKit

enum CorbaseTheme {
    // Surfaces (aligned with Corbase docs/DESIGN_SYSTEM.md & frontend/src/index.css)
    static let canvas = Color(light: 0xF3F5F8, dark: 0x060608)
    static let rail = Color(light: 0xEAEEF4, dark: 0x09090C)
    static let panel = Color(light: 0xF6F8FB, dark: 0x0B0B0F)
    static let card = Color(light: 0xFFFFFF, dark: 0x0E0E13)
    static let elevated = Color(light: 0xFFFFFF, dark: 0x14141C)

    // Controls & tracks
    static let segmentTrack = Color(light: 0xE6EBF2, dark: 0x09090D)
    static let segmentThumb = Color(light: 0xFFFFFF, dark: 0x23232C)
    static let secondaryButtonBg = Color(light: 0xF1F4F9, dark: 0x1A1A22)

    // Hairline borders
    static let border = Color(light: 0xDDE2EB, dark: 0x2A2A32)
    static let borderStrong = Color(light: 0xC5CDDB, dark: 0x3D3D47)

    // Text
    static let textPrimary = Color(light: 0x10141C, dark: 0xF7F7FA)
    static let textSecondary = Color(light: 0x495264, dark: 0xA4A4B0)
    static let textMuted = Color(light: 0x626B7C, dark: 0x787886)

    // Brand & semantic (WCAG AAA contrast on accent CTA in both Light 7.6:1 and Dark 9.5:1)
    static let accent = Color(light: 0xF08800, dark: 0xFF9F0A)
    static let accentForeground = Color(light: 0x10141C, dark: 0x060608)
    static let success = Color(light: 0x059669, dark: 0x34D399)
    static let caution = Color(light: 0xB45309, dark: 0xFBBF24)
    static let error = Color(light: 0xDC2626, dark: 0xF87171)

    // Concentric radii (always RoundedRectangle(..., style: .continuous))
    static let radiusCard: CGFloat = 20
    static let radiusChoiceCard: CGFloat = 16
    static let radiusCallout: CGFloat = 14
    static let radiusControl: CGFloat = 12
    static let radiusSegmentTrack: CGFloat = 10
    static let radiusSegmentThumb: CGFloat = 7
    static let radiusButtonSmall: CGFloat = 8

    // Layout
    static let maxReadableWidth: CGFloat = 520
    static let minTouchTarget: CGFloat = 48
    static let primaryButtonHeight: CGFloat = 54
    static let cardShadowBase = Color(light: 0x0F172A, dark: 0x000000)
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
