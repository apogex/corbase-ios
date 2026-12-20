import CorbaseSyncCore
import SwiftUI

struct OnboardingView: View {
    @Bindable var store: AppStore
    @State private var step = 0
    @State private var showManualMetrics = false

    private var l10n: L10n { store.l10n }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { index in
                            Capsule()
                                .fill(index == step ? CorbaseTheme.accent : CorbaseTheme.border)
                                .frame(width: index == step ? 24 : 6, height: 6)
                                .animation(.easeInOut(duration: 0.2), value: step)
                        }
                    }
                    Spacer()
                    Button(l10n.skip) {
                        store.hasCompletedOnboarding = true
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(CorbaseTheme.textSecondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch step {
                        case 0:
                            stepOneHealthAccess
                        case 1:
                            stepTwoSyncFolder
                        default:
                            stepThreeAutoExport
                        }
                    }
                    .frame(maxWidth: CorbaseTheme.maxReadableWidth, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                }

                VStack(spacing: 0) {
                    Button {
                        if step < 2 {
                            step += 1
                        } else {
                            store.hasCompletedOnboarding = true
                        }
                    } label: {
                        Text(step < 2 ? l10n.next : l10n.getStarted)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.accentForeground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                CorbaseTheme.accent,
                                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                            )
                    }
                    .frame(maxWidth: CorbaseTheme.maxReadableWidth)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .background(CorbaseTheme.canvas.ignoresSafeArea())
            .navigationDestination(isPresented: $showManualMetrics) {
                MetricsPickerView(store: store, isEmbeddedInSplit: false)
            }
        }
    }

    private var stepOneHealthAccess: some View {
        VStack(alignment: .leading, spacing: 18) {
            iconBadge("heart.text.square")

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.onb1Title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Text(l10n.onb1Desc)
                    .font(.footnote)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 10) {
                Button {
                    Task {
                        await store.requestHealthKitPermissions(all: true)
                        step = 1
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.onb1All)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.accent)
                        Text(l10n.onb1AllSub)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                            .strokeBorder(CorbaseTheme.accent, lineWidth: 1)
                    )
                }

                Button {
                    showManualMetrics = true
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.onb1Custom)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Text(l10n.onb1CustomSub)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                            .strokeBorder(CorbaseTheme.border, lineWidth: 1)
                    )
                }
            }

            Text(l10n.onb1Note)
                .font(.caption)
                .foregroundStyle(CorbaseTheme.textSecondary)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                        .strokeBorder(CorbaseTheme.border, lineWidth: 1)
                )
        }
    }

    private var stepTwoSyncFolder: some View {
        VStack(alignment: .leading, spacing: 18) {
            iconBadge("folder")

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.onb2Title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Text(l10n.onb2Desc)
                    .font(.footnote)
                    .foregroundStyle(CorbaseTheme.textSecondary)
            }

            VStack(spacing: 10) {
                Button {
                    store.showFolderPicker = true
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.syncFolderDisplayName ?? l10n.onb2Icloud)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Text(l10n.onb2IcloudSub)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                            .strokeBorder(store.hasSyncFolder ? CorbaseTheme.accent : CorbaseTheme.border, lineWidth: 1)
                    )
                }

                Button {
                    store.unlinkSyncFolder()
                    step = 2
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.onb2Manual)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Text(l10n.onb2ManualSub)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                            .strokeBorder(!store.hasSyncFolder ? CorbaseTheme.accent : CorbaseTheme.border, lineWidth: 1)
                    )
                }
            }
        }
    }

    private var stepThreeAutoExport: some View {
        VStack(alignment: .leading, spacing: 18) {
            iconBadge("bolt")

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.onb3Title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Text(l10n.onb3Desc)
                    .font(.footnote)
                    .foregroundStyle(CorbaseTheme.textSecondary)
            }

            VStack(spacing: 8) {
                autoOptionRow(.off, label: l10n.autoOff, enabled: true)
                autoOptionRow(.save, label: l10n.autoSave, enabled: store.hasSyncFolder)
                autoOptionRow(.ask, label: l10n.autoAsk, enabled: true)
            }

            ShortcutsDashedCallout(
                title: l10n.shortcutTipTitle,
                bodyText: l10n.shortcutTipBody,
                buttonTitle: nil,
                onOpenShortcuts: nil
            )
        }
    }

    private func autoOptionRow(_ mode: AutoExportMode, label: String, enabled: Bool) -> some View {
        let selected = store.autoExportMode == mode
        return Button {
            guard enabled else { return }
            store.autoExportMode = mode
        } label: {
            HStack {
                Text(label)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(enabled ? CorbaseTheme.textPrimary : CorbaseTheme.textMuted)
                Spacer()
                Circle()
                    .strokeBorder(selected ? CorbaseTheme.accent : CorbaseTheme.border, lineWidth: 1.5)
                    .background(Circle().fill(selected ? CorbaseTheme.accent : Color.clear))
                    .frame(width: 16, height: 16)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(selected ? CorbaseTheme.accent : CorbaseTheme.border, lineWidth: 1)
            )
        }
        .disabled(!enabled)
    }

    private func iconBadge(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.title2.weight(.semibold))
            .foregroundStyle(CorbaseTheme.accent)
            .frame(width: 48, height: 48)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 1)
            )
    }
}

struct ShortcutsDashedCallout: View {
    let title: String
    let bodyText: String
    let buttonTitle: String?
    let onOpenShortcuts: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.accent)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.accent)
            }
            Text(bodyText)
                .font(.caption)
                .foregroundStyle(CorbaseTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let buttonTitle, let onOpenShortcuts {
                Button(action: onOpenShortcuts) {
                    HStack(spacing: 4) {
                        Text(buttonTitle)
                        Image(systemName: "arrow.up.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(CorbaseTheme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                            .strokeBorder(CorbaseTheme.accent, lineWidth: 1)
                    )
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(CorbaseTheme.canvas, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                .strokeBorder(
                    CorbaseTheme.accent,
                    style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                )
        )
    }
}
