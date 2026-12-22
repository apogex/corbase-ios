import SwiftUI

struct CorbaseBrandIcon: View {
    var size: CGFloat = 32
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image("BrandIcon")
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? CorbaseTheme.accent.opacity(0.28) : Color.black.opacity(0.08),
                        lineWidth: 0.75
                    )
            )
            .shadow(
                color: colorScheme == .dark ? CorbaseTheme.accent.opacity(0.22) : .clear,
                radius: 6,
                y: 0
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

struct CorbasePrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.headline.weight(.semibold))
                }
                Text(title)
                    .font(.headline.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
            }
            .foregroundStyle(CorbaseTheme.accentForeground)
            .frame(maxWidth: .infinity)
            .frame(height: CorbaseTheme.primaryButtonHeight)
            .background(
                CorbaseTheme.accent,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
            )
            .opacity(isEnabled ? 1.0 : 0.42)
        }
        .buttonStyle(CorbasePrimaryButtonStyle())
        .disabled(!isEnabled)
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
    var trailingMeta: String? = nil
    let isSelected: Bool
    var isEnabled: Bool = true
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                        if let trailingMeta {
                            Text(trailingMeta)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textMuted)
                        }
                    }
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(CorbaseTheme.textSecondary)
                        .lineSpacing(1.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Group {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(CorbaseTheme.accent)
                    } else {
                        Circle()
                            .strokeBorder(CorbaseTheme.borderStrong, lineWidth: 1.5)
                            .frame(width: 22, height: 22)
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                isSelected ? CorbaseTheme.elevated : CorbaseTheme.card,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                    .strokeBorder(
                        isSelected ? CorbaseTheme.accent.opacity(0.85) : CorbaseTheme.border,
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
                        .font(.footnote.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 32)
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
        .padding(3)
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
                .font(.system(size: 15))
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.top, 1)
            Text(text)
                .font(.footnote)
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
                    .foregroundStyle(CorbaseTheme.accent)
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

struct CorbaseSearchField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(CorbaseTheme.textMuted)
            TextField(placeholder, text: $text)
                .font(.subheadline)
                .foregroundStyle(CorbaseTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(CorbaseTheme.textMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(
            CorbaseTheme.segmentTrack,
            in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
        )
    }
}
