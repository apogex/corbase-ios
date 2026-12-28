import CorbaseSyncCore
import SwiftUI
import UIKit

private struct CorbaseAccentKey: EnvironmentKey {
    static let defaultValue: AccentTheme = .orange
}

extension EnvironmentValues {
    var corbaseAccent: AccentTheme {
        get { self[CorbaseAccentKey.self] }
        set { self[CorbaseAccentKey.self] = newValue }
    }
}

enum CorbaseTheme {
    // Surfaces (Quiet Precision 90/8/2)
    static let canvas = Color(light: 0xF3F5F8, dark: 0x060608)
    static let rail = Color(light: 0xEAEEF4, dark: 0x09090C)
    static let panel = Color(light: 0xF6F8FB, dark: 0x0B0B0F)
    static let card = Color(light: 0xFFFFFF, dark: 0x0E0E13)
    static let elevated = Color(light: 0xFFFFFF, dark: 0x16161F)

    // Controls & tracks
    static let segmentTrack = Color(light: 0xE6EBF2, dark: 0x09090D)
    static let segmentThumb = Color(light: 0xFFFFFF, dark: 0x23232C)
    static let secondaryButtonBg = Color(light: 0xF1F4F9, dark: 0x1A1A22)

    // Hairline borders
    static let border = Color(light: 0xDDE2EB, dark: 0x26262F)
    static let borderStrong = Color(light: 0xC5CDDB, dark: 0x3D3D47)

    // Text
    static let textPrimary = Color(light: 0x10141C, dark: 0xF7F7FA)
    static let textSecondary = Color(light: 0x495264, dark: 0xA4A4B0)
    static let textMuted = Color(light: 0x626B7C, dark: 0x787886)

    // Semantic (fixed, independent of user accent choice)
    static let accent = accent(for: .orange)
    static let accentForeground = accentForeground(for: .orange)
    static let success = Color(light: 0x059669, dark: 0x34D399)
    static let caution = Color(light: 0xB45309, dark: 0xFBBF24)
    static let error = Color(light: 0xDC2626, dark: 0xF87171)

    // Dynamic WCAG-verified accent presets
    static func accent(for theme: AccentTheme) -> Color {
        switch theme {
        case .orange: return Color(light: 0xF08800, dark: 0xFF9F0A)
        case .coral: return Color(light: 0xE11D48, dark: 0xFF375F)
        case .cobalt: return Color(light: 0x0070F3, dark: 0x0A84FF)
        case .emerald: return Color(light: 0x059669, dark: 0x30D158)
        case .graphite: return Color(light: 0x10141C, dark: 0xF7F7FA)
        }
    }

    static func accentForeground(for theme: AccentTheme) -> Color {
        switch theme {
        case .orange: return Color(light: 0x10141C, dark: 0x060608)
        case .coral: return Color(light: 0xFFFFFF, dark: 0xFFFFFF)
        case .cobalt: return Color(light: 0xFFFFFF, dark: 0xFFFFFF)
        case .emerald: return Color(light: 0xFFFFFF, dark: 0x060608)
        case .graphite: return Color(light: 0xF7F7FA, dark: 0x060608)
        }
    }

    static func toggleTint(for theme: AccentTheme) -> Color {
        switch theme {
        case .graphite: return Color(light: 0x10141C, dark: 0x636370)
        default: return accent(for: theme)
        }
    }

    static func accentGlow(for theme: AccentTheme) -> Color {
        switch theme {
        case .orange: return Color(red: 1.0, green: 0.624, blue: 0.039).opacity(0.32)
        case .coral: return Color(red: 1.0, green: 0.216, blue: 0.373).opacity(0.34)
        case .cobalt: return Color(red: 0.039, green: 0.518, blue: 1.0).opacity(0.36)
        case .emerald: return Color(red: 0.188, green: 0.820, blue: 0.345).opacity(0.32)
        case .graphite: return Color.white.opacity(0.22)
        }
    }

    // Swatch gradient preview for accent picker
    static func accentSwatchColor(for theme: AccentTheme, colorScheme: ColorScheme) -> Color {
        switch theme {
        case .orange: return colorScheme == .dark ? Color(hex: 0xFF9F0A) : Color(hex: 0xF08800)
        case .coral: return colorScheme == .dark ? Color(hex: 0xFF375F) : Color(hex: 0xE11D48)
        case .cobalt: return colorScheme == .dark ? Color(hex: 0x0A84FF) : Color(hex: 0x0070F3)
        case .emerald: return colorScheme == .dark ? Color(hex: 0x30D158) : Color(hex: 0x059669)
        case .graphite: return colorScheme == .dark ? Color(hex: 0xE5E7EB) : Color(hex: 0x1F2430)
        }
    }

    // Semantic category SF Symbols & tints
    static func categoryTint(for category: MetricCategoryID) -> Color {
        switch category {
        case .heart: return Color(light: 0xE11D48, dark: 0xFB7185)
        case .sleep: return Color(light: 0x4F46E5, dark: 0x818CF8)
        case .vitals: return Color(light: 0x0D9488, dark: 0x2DD4BF)
        case .activity: return Color(light: 0x059669, dark: 0x34D399)
        case .biomech: return Color(light: 0x0284C7, dark: 0x38BDF8)
        case .body: return Color(light: 0x7C3AED, dark: 0xA78BFA)
        }
    }

    static func categorySymbol(for category: MetricCategoryID) -> String {
        switch category {
        case .heart: return "heart.fill"
        case .sleep: return "bed.double.fill"
        case .vitals: return "waveform.path.ecg"
        case .activity: return "figure.run"
        case .biomech: return "shoeprints.fill"
        case .body: return "figure.stand"
        }
    }

    // Destination icon helpers
    static func destinationSymbol(for kind: SyncDestinationKind) -> String {
        switch kind {
        case .iCloudContainer: return "icloud.fill"
        case .customFolder: return "folder.fill"
        case .manual: return "square.and.arrow.up"
        }
    }

    static func destinationTint(for kind: SyncDestinationKind) -> Color {
        switch kind {
        case .iCloudContainer: return Color(light: 0x0284C7, dark: 0x38BDF8)
        case .customFolder: return Color(light: 0xB45309, dark: 0xFBBF24)
        case .manual: return Color(light: 0x6366F1, dark: 0x818CF8)
        }
    }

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
    static let minTouchTarget: CGFloat = 54
    static let primaryButtonHeight: CGFloat = 56
    static let cardShadowBase = Color(light: 0x0F172A, dark: 0x000000)
}

extension View {
    @ViewBuilder
    func corbaseGlassActionSurface(cornerRadius: CGFloat? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let cornerRadius {
                self.glassEffect(
                    .regular.interactive(),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
            } else {
                self.glassEffect(.regular.interactive(), in: Circle())
            }
        } else {
            if let cornerRadius {
                self
                    .background(
                        .ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                    )
                    .shadow(color: CorbaseTheme.cardShadowBase.opacity(0.14), radius: 6, y: 2)
            } else {
                self
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                    )
                    .shadow(color: CorbaseTheme.cardShadowBase.opacity(0.14), radius: 6, y: 2)
            }
        }
    }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }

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
