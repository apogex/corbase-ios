import CorbaseSyncCore
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Bindable var store: AppStore
    let isEmbeddedInSplit: Bool

    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview

    private var l10n: L10n { store.l10n }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                autoExportSection
                storageSection
                appearanceSection
                automationSection
                permissionsSection
                historySection
                aboutSection
            }
            .frame(maxWidth: CorbaseTheme.maxReadableWidth, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .background(CorbaseTheme.canvas.ignoresSafeArea())
        .navigationTitle(l10n.settingsTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var autoExportSection: some View {
        section(l10n.secAuto) {
            VStack(spacing: 4) {
                autoModeRow(.off, label: l10n.autoOff, enabled: true)
                autoModeRow(.save, label: l10n.autoSave, enabled: store.hasSyncFolder)
                autoModeRow(.ask, label: l10n.autoAsk, enabled: true)
            }
            .padding(8)
        }
    }

    private func autoModeRow(_ mode: AutoExportMode, label: String, enabled: Bool) -> some View {
        let active = store.autoExportMode == mode
        return Button {
            guard enabled else { return }
            store.autoExportMode = mode
        } label: {
            HStack {
                Text(label)
                    .font(.footnote.weight(active ? .medium : .regular))
                    .foregroundStyle(
                        !enabled
                            ? CorbaseTheme.textMuted
                            : (active ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                    )
                Spacer()
                Circle()
                    .strokeBorder(active ? CorbaseTheme.accent : CorbaseTheme.border, lineWidth: 1.5)
                    .background(Circle().fill(active ? CorbaseTheme.accent : Color.clear))
                    .frame(width: 12, height: 12)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                active ? CorbaseTheme.canvas : Color.clear,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
            )
        }
        .disabled(!enabled)
    }

    private var storageSection: some View {
        section(l10n.secStorage) {
            VStack(alignment: .leading, spacing: 10) {
                Text(store.syncFolderDisplayName ?? l10n.statusDestManual)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Button {
                        store.showFolderPicker = true
                    } label: {
                        Text(store.hasSyncFolder ? l10n.folderChange : l10n.folderChoose)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(CorbaseTheme.canvas, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                                    .strokeBorder(CorbaseTheme.border, lineWidth: 1)
                            )
                    }

                    if store.hasSyncFolder {
                        Button {
                            store.unlinkSyncFolder()
                        } label: {
                            Text(l10n.folderClear)
                                .font(.caption)
                                .foregroundStyle(CorbaseTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .overlay(
                                    RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                                        .strokeBorder(CorbaseTheme.border, lineWidth: 1)
                                )
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var appearanceSection: some View {
        section(l10n.secAppearance) {
            VStack(alignment: .leading, spacing: 12) {
                // Language order strictly: System / EN / RU (EN before RU)
                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.langTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    segmentedTrack {
                        segButton(title: l10n.langSystem, active: store.languagePreference == .system) {
                            store.languagePreference = .system
                        }
                        segButton(title: "EN", active: store.languagePreference == .en) {
                            store.languagePreference = .en
                        }
                        segButton(title: "RU", active: store.languagePreference == .ru) {
                            store.languagePreference = .ru
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.displayTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    segmentedTrack {
                        segButton(title: l10n.displayAuto, active: store.displayMode == .auto) {
                            store.displayMode = .auto
                        }
                        segButton(title: l10n.displayDark, active: store.displayMode == .dark) {
                            store.displayMode = .dark
                        }
                        segButton(title: l10n.displayLight, active: store.displayMode == .light) {
                            store.displayMode = .light
                        }
                    }
                }
            }
            .padding(12)
        }
    }

    private var automationSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader(l10n.secAutomation)
            ShortcutsDashedCallout(
                title: l10n.shortcutsTitle,
                bodyText: l10n.shortcutsSteps,
                buttonTitle: l10n.shortcutsOpen,
                onOpenShortcuts: {
                    if let url = URL(string: "shortcuts://") {
                        openURL(url)
                    }
                }
            )
        }
    }

    private var permissionsSection: some View {
        section(l10n.secData) {
            Button {
                Task { await store.requestHealthKitPermissions(all: true) }
            } label: {
                Text(l10n.reAuthButton)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(CorbaseTheme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
            }
        }
    }

    private var historySection: some View {
        section(l10n.secHistory) {
            if store.exportHistory.isEmpty {
                Text(l10n.historyEmpty)
                    .font(.caption)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.exportHistory.enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(l10n.todayLabel(for: item.exportedAt)) · \(item.rangeLabel)")
                                    .font(.caption.weight(.medium).monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textPrimary)
                                Text("\(item.sampleCount) rows · \(item.workoutCount) w · \(item.destination)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textSecondary)
                            }
                            Spacer(minLength: 8)
                            Text(DateRangeValidator.formatByteSize(item.sizeBytes))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textMuted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)

                        if idx < store.exportHistory.count - 1 {
                            Divider()
                                .overlay(CorbaseTheme.border)
                                .padding(.leading, 12)
                        }
                    }
                }
            }
        }
    }

    // Strictly 3 rows: Privacy Policy, Rate on the App Store, corbase.app (no email support row, no donate links)
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            section(l10n.secAbout) {
                VStack(spacing: 0) {
                    aboutRow(l10n.privacyPolicy) {
                        openURL(l10n.privacyURL)
                    }
                    Divider().overlay(CorbaseTheme.border)
                    aboutRow(l10n.rateApp) {
                        requestReview()
                    }
                    Divider().overlay(CorbaseTheme.border)
                    aboutRow(l10n.websiteLabel) {
                        openURL(l10n.websiteURL)
                    }
                }
            }

            Text(l10n.aboutFooter(version: store.appVersionString))
                .font(.caption2)
                .foregroundStyle(CorbaseTheme.textMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
        }
    }

    private func aboutRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.footnote)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .tracking(0.8)
            .foregroundStyle(CorbaseTheme.textMuted)
            .padding(.horizontal, 4)
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader(title)
            content()
                .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                        .strokeBorder(CorbaseTheme.border, lineWidth: 1)
                )
        }
    }

    private func segmentedTrack<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 2) {
            content()
        }
        .padding(2)
        .background(CorbaseTheme.canvas, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                .strokeBorder(CorbaseTheme.border, lineWidth: 1)
        )
    }

    private func segButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(active ? CorbaseTheme.accentForeground : CorbaseTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    active ? CorbaseTheme.accent : Color.clear,
                    in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControlSmall, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }
}
