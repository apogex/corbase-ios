import CorbaseSyncCore
import SwiftUI

struct CorbaseBrandIcon: View {
    var assetName: String? = nil
    var size: CGFloat = 32
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.corbaseAccent) private var corbaseAccent

    var body: some View {
        let resolvedAsset = assetName ?? corbaseAccent.brandIconAssetName
        Image(resolvedAsset)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.06), lineWidth: 0.5)
            )
            .shadow(
                color: colorScheme == .dark
                    ? CorbaseTheme.accentGlow(for: corbaseAccent)
                    : CorbaseTheme.cardShadowBase.opacity(0.14),
                radius: 6,
                y: 2
            )
    }
}

struct CorbasePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

enum CorbaseButtonMode: Equatable {
    case idle
    case running(progress: Double, stepLabel: String)
    case done
}

struct CorbasePrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var isEnabled: Bool = true
    var mode: CorbaseButtonMode = .idle
    let action: () -> Void

    @Environment(\.corbaseAccent) private var corbaseAccent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let accentColor = CorbaseTheme.accent(for: corbaseAccent)
        let fgColor = CorbaseTheme.accentForeground(for: corbaseAccent)

        Button(action: action) {
            ZStack {
                switch mode {
                case .idle:
                    HStack(spacing: 8) {
                        if let systemImage {
                            Image(systemName: systemImage)
                                .font(.headline.weight(.semibold))
                        }
                        Text(title)
                            .font(.headline.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                    }
                    .foregroundStyle(fgColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: CorbaseTheme.primaryButtonHeight)
                    .background(
                        accentColor,
                        in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                    )
                    .opacity(isEnabled ? 1.0 : 0.42)

                case let .running(progress, stepLabel):
                    let clamped = min(1.0, max(0.0, progress))
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                                .fill(CorbaseTheme.elevated)
                            RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                                .fill(accentColor.opacity(0.24))
                                .frame(width: max(12, geo.size.width * clamped))
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: clamped)
                            HStack(spacing: 10) {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(accentColor)
                                Text(stepLabel)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(CorbaseTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text("\(Int((clamped * 100).rounded()))%")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(accentColor)
                            }
                            .padding(.horizontal, 18)
                        }
                    }
                    .frame(height: CorbaseTheme.primaryButtonHeight)
                    .clipShape(RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                            .strokeBorder(accentColor.opacity(0.55), lineWidth: 1)
                    )

                case .done:
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.headline.weight(.semibold))
                        Text(title)
                            .font(.headline.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                    }
                    .foregroundStyle(CorbaseTheme.success)
                    .frame(maxWidth: .infinity)
                    .frame(height: CorbaseTheme.primaryButtonHeight)
                    .background(
                        CorbaseTheme.success.opacity(0.14),
                        in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                            .strokeBorder(CorbaseTheme.success.opacity(0.5), lineWidth: 1)
                    )
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: mode)
        }
        .buttonStyle(CorbasePrimaryButtonStyle())
        .disabled(!isEnabled || isRunning)
    }

    private var isRunning: Bool {
        if case .running = mode { return true }
        return false
    }
}

struct CorbaseBottomActionBar<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [CorbaseTheme.canvas.opacity(0), CorbaseTheme.canvas],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 20)
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                content()
                    .frame(maxWidth: CorbaseTheme.maxReadableWidth)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity)
            .background(CorbaseTheme.canvas)
        }
    }
}

struct CorbaseCard<Content: View>: View {
    var cornerRadius: CGFloat = CorbaseTheme.radiusCard
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background(
                CorbaseTheme.card,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
            )
            .shadow(
                color: CorbaseTheme.cardShadowBase.opacity(colorScheme == .light ? 0.05 : 0),
                radius: 3,
                y: 1
            )
    }
}

struct CorbaseChoiceCard: View {
    let title: String
    let subtitle: String
    var systemImage: String? = nil
    var iconTint: Color? = nil
    var trailingMeta: String? = nil
    let isSelected: Bool
    var isEnabled: Bool = true
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.corbaseAccent) private var corbaseAccent

    var body: some View {
        let accentColor = CorbaseTheme.accent(for: corbaseAccent)
        Button(action: action) {
            HStack(spacing: 14) {
                if let systemImage {
                    let tint = iconTint ?? accentColor
                    Image(systemName: systemImage)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 36, height: 36)
                        .background(
                            tint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(CorbaseTheme.textSecondary)
                        .lineSpacing(1.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                HStack(spacing: 10) {
                    if let trailingMeta {
                        Text(trailingMeta)
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(CorbaseTheme.secondaryButtonBg, in: Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
                            )
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    Group {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(accentColor)
                        } else {
                            Circle()
                                .strokeBorder(CorbaseTheme.borderStrong, lineWidth: 1.5)
                                .frame(width: 22, height: 22)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
            .background(
                isSelected ? CorbaseTheme.elevated : CorbaseTheme.card,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                    .strokeBorder(
                        isSelected ? accentColor.opacity(0.85) : CorbaseTheme.border,
                        lineWidth: isSelected ? 1.5 : 0.75
                    )
            )
            .shadow(
                color: CorbaseTheme.cardShadowBase.opacity(colorScheme == .light ? 0.05 : 0),
                radius: 3,
                y: 1
            )
            .opacity(isEnabled ? 1.0 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

enum SelectionTriState: Equatable {
    case none
    case partial
    case all
}

struct CorbaseTriStateIndicator: View {
    let state: SelectionTriState
    var size: CGFloat = 22
    @Environment(\.corbaseAccent) private var corbaseAccent

    var body: some View {
        let accentColor = CorbaseTheme.accent(for: corbaseAccent)
        let fgColor = CorbaseTheme.accentForeground(for: corbaseAccent)
        Group {
            switch state {
            case .all:
                ZStack {
                    Circle()
                        .fill(accentColor)
                        .frame(width: size, height: size)
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.50, weight: .bold))
                        .foregroundStyle(fgColor)
                }
            case .partial:
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.18))
                        .frame(width: size, height: size)
                    Circle()
                        .strokeBorder(accentColor, lineWidth: 1.5)
                        .frame(width: size, height: size)
                    Image(systemName: "minus")
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(accentColor)
                }
            case .none:
                Circle()
                    .strokeBorder(CorbaseTheme.borderStrong, lineWidth: 1.5)
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

struct CorbaseAccentPicker: View {
    let selected: AccentTheme
    let l10n: L10n
    let onSelect: (AccentTheme) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AccentTheme.allCases) { theme in
                let isSelected = selected == theme
                let swatch = CorbaseTheme.accentSwatchColor(for: theme, colorScheme: colorScheme)
                Button {
                    onSelect(theme)
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(swatch)
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.28), lineWidth: 0.5)
                                )
                            if isSelected {
                                Circle()
                                    .strokeBorder(swatch, lineWidth: 2)
                                    .frame(width: 36, height: 36)
                            }
                        }
                        .frame(width: 38, height: 38)

                        Text(l10n.accentName(theme))
                            .font(.caption2.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? CorbaseTheme.textPrimary : CorbaseTheme.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l10n.accentName(theme))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

struct CorbaseSegmentedOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var id: Value { value }
}

struct CorbaseSegmentedControl<Value: Hashable>: View {
    let options: [CorbaseSegmentedOption<Value>]
    @Binding var selection: Value

    @Namespace private var thumbNamespace
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    if reduceMotion {
                        selection = option.value
                    } else {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            selection = option.value
                        }
                    }
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 38)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: CorbaseTheme.radiusSegmentThumb, style: .continuous)
                                    .fill(CorbaseTheme.segmentThumb)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusSegmentThumb, style: .continuous)
                                            .strokeBorder(
                                                colorScheme == .dark ? Color.white.opacity(0.08) : CorbaseTheme.border.opacity(0.7),
                                                lineWidth: 0.5
                                            )
                                    )
                                    .shadow(
                                        color: CorbaseTheme.cardShadowBase.opacity(colorScheme == .light ? 0.10 : 0),
                                        radius: 2,
                                        y: 1
                                    )
                                    .matchedGeometryEffect(id: "corbaseSegmentThumb", in: thumbNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            CorbaseTheme.segmentTrack,
            in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusSegmentTrack, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusSegmentTrack, style: .continuous)
                .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
        )
        .sensoryFeedback(.selection, trigger: selection)
    }
}

struct CorbaseSecondaryButton: View {
    let title: String
    var trailingSystemImage: String? = nil
    var height: CGFloat = 36
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
                if let trailingSystemImage {
                    Image(systemName: trailingSystemImage)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.textSecondary)
                }
            }
            .foregroundStyle(CorbaseTheme.textPrimary)
            .padding(.horizontal, 12)
            .frame(height: height)
            .background(
                CorbaseTheme.secondaryButtonBg,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusButtonSmall, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusButtonSmall, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Quiet non-interactive footnote rendered directly on the canvas (no card, no border).
struct CorbaseQuietNote: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .font(.system(size: 16))
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.top, 2)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(CorbaseTheme.textSecondary)
                .lineSpacing(2.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Quiet tip section rendered directly on the canvas (no card, no border).
struct CorbaseQuietTip: View {
    let title: String
    let bodyText: String
    var showTopDivider: Bool = true
    var buttonTitle: String? = nil
    var onButtonTap: (() -> Void)? = nil

    @Environment(\.corbaseAccent) private var corbaseAccent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showTopDivider {
                Divider()
                    .overlay(CorbaseTheme.border.opacity(0.6))
                    .padding(.bottom, 4)
            }
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(CorbaseTheme.accent(for: corbaseAccent))
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textPrimary)
            }
            Text(bodyText)
                .font(.footnote)
                .foregroundStyle(CorbaseTheme.textSecondary)
                .lineSpacing(2.5)
                .fixedSize(horizontal: false, vertical: true)

            if let buttonTitle, let onButtonTap {
                CorbaseSecondaryButton(
                    title: buttonTitle,
                    trailingSystemImage: "arrow.up.right",
                    height: 36,
                    action: onButtonTap
                )
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
