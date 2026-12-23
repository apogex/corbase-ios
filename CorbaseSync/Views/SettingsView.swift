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
                autoModeRow(.enabled, label: l10n.autoEnabledTitle, enabled: true)
                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)
                autoModeRow(.disabled, label: l10n.autoDisabledTitle, enabled: true)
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
            VStack(spacing: 0) {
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

                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)

                HStack(spacing: 12) {
                    Image(systemName: "clock")
                        .font(.body)
                        .foregroundStyle(CorbaseTheme.textSecondary)
                    Text(l10n.lastExportRowTitle)
                        .font(.subheadline)
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text(
                        store.lastSuccessfulExportAt.map { l10n.todayLabel(for: $0) }
                            ?? l10n.lastExportNever
                    )
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineLimit(1)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: CorbaseTheme.minTouchTarget)

                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)

                NavigationLink {
                    ExportHistoryView(store: store)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.body)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                        Text(l10n.historyRowTitle)
                            .font(.subheadline)
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Spacer(minLength: 8)
                        if !store.exportHistory.isEmpty {
                            Text("\(store.exportHistory.count)")
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textMuted)
                        }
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

struct ExportHistoryView: View {
    @Bindable var store: AppStore
    private var l10n: L10n { store.l10n }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.exportHistory.isEmpty {
                    CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                        Text(l10n.historyEmpty)
                            .font(.subheadline)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                    }
                } else {
                    ForEach(store.exportHistory) { item in
                        historyCard(item)
                    }
                }
            }
            .frame(maxWidth: CorbaseTheme.maxReadableWidth, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .background(CorbaseTheme.canvas.ignoresSafeArea())
        .navigationTitle(l10n.historyRowTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func historyCard(_ item: ExportHistoryEntry) -> some View {
        let isSuccess = item.resolvedStatus == .succeeded
        let statusColor = isSuccess ? CorbaseTheme.success : CorbaseTheme.error
        let statusText = isSuccess ? l10n.historyStatusSuccess : l10n.historyStatusFailed

        return CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text("\(l10n.todayLabel(for: item.exportedAt)) · \(l10n.historyRangeLabel(for: item))")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(statusText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(statusColor.opacity(0.14), in: Capsule())
                }

                if let start = item.rangeStart, let end = item.rangeEnd {
                    Text("\(l10n.shortDateTime(start)) \u{2013} \(l10n.shortDateTime(end))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textSecondary)
                }

                if isSuccess {
                    HStack {
                        Text(l10n.historyMeta(samples: item.sampleCount, workouts: item.workoutCount, destination: item.destination))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textSecondary)
                        Spacer(minLength: 8)
                        Text(DateRangeValidator.formatByteSize(item.sizeBytes))
                            .font(.footnote.weight(.medium).monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textMuted)
                    }
                } else if let errorMessage = item.errorMessage, !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(CorbaseTheme.error)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
        }
    }
}
