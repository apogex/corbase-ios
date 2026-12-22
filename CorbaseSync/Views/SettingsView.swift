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
        .alert(l10n.healthPermsAlreadyRequestedTitle, isPresented: $store.showHealthAlreadyRequestedAlert) {
            Button(l10n.openHealthApp) {
                if let url = URL(string: "x-apple-health://") {
                    openURL(url)
                }
            }
            Button(l10n.cancel, role: .cancel) {}
        } message: {
            Text(l10n.healthPermsAlreadyRequestedMsg)
        }
    }

    private var autoExportSection: some View {
        section(l10n.secAuto) {
            VStack(spacing: 0) {
                autoModeRow(.off, label: l10n.autoOffTitle, enabled: true)
                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                autoModeRow(.save, label: l10n.autoSaveTitle, enabled: store.hasSyncFolder)
                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                autoModeRow(.ask, label: l10n.autoAskTitle, enabled: true)
            }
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
                    .font(.subheadline.weight(active ? .medium : .regular))
                    .foregroundStyle(
                        !enabled
                            ? CorbaseTheme.textMuted
                            : (active ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                    )
                Spacer()
                if active {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(CorbaseTheme.accent)
                } else {
                    Circle()
                        .strokeBorder(CorbaseTheme.borderStrong, lineWidth: 1.5)
                        .frame(width: 20, height: 20)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: CorbaseTheme.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .sensoryFeedback(.selection, trigger: active)
    }

    private var storageSection: some View {
        let customSub = store.syncDestinationKind == .customFolder ? store.syncFolderDisplayName : nil
        return section(l10n.secStorage) {
            VStack(spacing: 0) {
                storageRow(
                    title: l10n.onb2ICloud,
                    subtitle: nil,
                    active: store.syncDestinationKind == .iCloudContainer
                ) {
                    guard store.syncDestinationKind != .iCloudContainer else { return }
                    Task { _ = await store.selectICloudContainer() }
                }
                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                storageRow(
                    title: l10n.storageCustomFolder,
                    subtitle: customSub,
                    active: store.syncDestinationKind == .customFolder
                ) {
                    store.showFolderPicker = true
                }
                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                storageRow(
                    title: l10n.onb2Manual,
                    subtitle: nil,
                    active: store.syncDestinationKind == .manual
                ) {
                    guard store.syncDestinationKind != .manual else { return }
                    store.unlinkSyncFolder()
                }
            }
        }
    }

    private func storageRow(
        title: String,
        subtitle: String?,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(active ? .medium : .regular))
                        .foregroundStyle(active ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                if active {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(CorbaseTheme.accent)
                } else {
                    Circle()
                        .strokeBorder(CorbaseTheme.borderStrong, lineWidth: 1.5)
                        .frame(width: 20, height: 20)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, subtitle == nil ? 0 : 8)
            .frame(minHeight: CorbaseTheme.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: active)
    }

    private var appearanceSection: some View {
        section(l10n.secAppearance) {
            VStack(alignment: .leading, spacing: 14) {
                // Language order strictly: System | EN | RU (EN before RU)
                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.langTitle)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textSecondary)
                    CorbaseSegmentedControl(
                        options: [
                            CorbaseSegmentedOption(value: .system, title: l10n.langSystem),
                            CorbaseSegmentedOption(value: .en, title: "EN"),
                            CorbaseSegmentedOption(value: .ru, title: "RU"),
                        ],
                        selection: $store.languagePreference
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.displayTitle)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textSecondary)
                    CorbaseSegmentedControl(
                        options: [
                            CorbaseSegmentedOption(value: .auto, title: l10n.displayAuto),
                            CorbaseSegmentedOption(value: .dark, title: l10n.displayDark),
                            CorbaseSegmentedOption(value: .light, title: l10n.displayLight),
                        ],
                        selection: $store.displayMode
                    )
                }
            }
            .padding(16)
        }
    }

    private var permissionsSection: some View {
        section(l10n.secData) {
            Button {
                Task { await store.handleSettingsPermissionsTap() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "heart.text.square")
                        .font(.body)
                        .foregroundStyle(CorbaseTheme.accent)
                    Text(l10n.reAuthButton)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.textMuted)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: CorbaseTheme.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var historySection: some View {
        section(l10n.secHistory) {
            if store.exportHistory.isEmpty {
                Text(l10n.historyEmpty)
                    .font(.footnote)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.exportHistory.enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(l10n.todayLabel(for: item.exportedAt)) · \(l10n.historyRangeLabel(for: item))")
                                    .font(.footnote.weight(.medium).monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textPrimary)
                                Text(l10n.historyMeta(samples: item.sampleCount, workouts: item.workoutCount, destination: item.destination))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textSecondary)
                            }
                            Spacer(minLength: 8)
                            Text(DateRangeValidator.formatByteSize(item.sizeBytes))
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textMuted)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                        if idx < store.exportHistory.count - 1 {
                            Divider()
                                .overlay(CorbaseTheme.border)
                                .padding(.leading, 16)
                        }
                    }
                }
            }
        }
    }

    // Strictly 3 rows: Privacy Policy, Rate on the App Store, corbase.app (no email support, no donate links)
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            section(l10n.secAbout) {
                VStack(spacing: 0) {
                    aboutRow(l10n.privacyPolicy) {
                        openURL(l10n.privacyURL)
                    }
                    Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                    aboutRow(l10n.rateApp) {
                        requestReview()
                    }
                    Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                    aboutRow(l10n.websiteLabel) {
                        openURL(l10n.websiteURL)
                    }
                }
            }

            Text(l10n.aboutFooter(version: store.appVersionString))
                .font(.caption)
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
                    .font(.subheadline)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textMuted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: CorbaseTheme.minTouchTarget)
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
        let built = content()
        return VStack(alignment: .leading, spacing: 6) {
            sectionHeader(title)
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                built
            }
        }
    }
}
