import AppIntents
import CorbaseSyncCore
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Bindable var store: AppStore

    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.corbaseAccent) private var corbaseAccent

    private var l10n: L10n { store.l10n }
    private var accentColor: Color { CorbaseTheme.accent(for: corbaseAccent) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                automationSection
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
        .sheet(isPresented: $store.showShortcutsSheet) {
            ShortcutsAutomationSheet(store: store)
        }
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

    // MARK: - AUTOMATION

    private var automationSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader(l10n.secAutomation)
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(CorbaseTheme.success)
                            .frame(width: 30, height: 30)
                            .background(
                                CorbaseTheme.success.opacity(colorScheme == .dark ? 0.16 : 0.12),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.autoExportToggleTitle)
                                .font(.body)
                                .foregroundStyle(CorbaseTheme.textPrimary)
                            Text(l10n.autoExportToggleSub)
                                .font(.caption)
                                .foregroundStyle(CorbaseTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Toggle(
                            "",
                            isOn: Binding(
                                get: { store.autoExportMode == .enabled },
                                set: { store.autoExportMode = $0 ? .enabled : .disabled }
                            )
                        )
                        .labelsHidden()
                        .accessibilityLabel(l10n.autoExportToggleTitle)
                        .tint(CorbaseTheme.toggleTint(for: corbaseAccent))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(minHeight: CorbaseTheme.minTouchTarget)

                    Divider().overlay(CorbaseTheme.border).padding(.leading, 58)

                    Button {
                        store.showShortcutsSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(accentColor)
                                .frame(width: 30, height: 30)
                                .background(
                                    accentColor.opacity(colorScheme == .dark ? 0.16 : 0.12),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(l10n.shortcutsTitle)
                                    .font(.body)
                                    .foregroundStyle(CorbaseTheme.textPrimary)
                                Text(l10n.shortcutsRowSub)
                                    .font(.caption)
                                    .foregroundStyle(CorbaseTheme.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .frame(minHeight: CorbaseTheme.minTouchTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - EXPORT DESTINATION

    private var storageSection: some View {
        let customSub = store.syncDestinationKind == .customFolder ? store.syncFolderDisplayName : nil
        return section(l10n.secStorage) {
            VStack(spacing: 0) {
                storageRow(
                    kind: .iCloudContainer,
                    title: l10n.onb2ICloud,
                    subtitle: nil,
                    active: store.syncDestinationKind == .iCloudContainer
                ) {
                    guard store.syncDestinationKind != .iCloudContainer else { return }
                    Task { _ = await store.selectICloudContainer() }
                }
                Divider().overlay(CorbaseTheme.border).padding(.leading, 58)
                storageRow(
                    kind: .customFolder,
                    title: l10n.storageCustomFolder,
                    subtitle: customSub,
                    active: store.syncDestinationKind == .customFolder
                ) {
                    store.showFolderPicker = true
                }
                Divider().overlay(CorbaseTheme.border).padding(.leading, 58)
                storageRow(
                    kind: .manual,
                    title: l10n.onb2Manual,
                    subtitle: nil,
                    active: store.syncDestinationKind == .manual
                ) {
                    guard store.syncDestinationKind != .manual else { return }
                    store.selectManualDelivery()
                }
            }
        }
    }

    private func storageRow(
        kind: SyncDestinationKind,
        title: String,
        subtitle: String?,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let tint = CorbaseTheme.destinationTint(for: kind)
        return Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: CorbaseTheme.destinationSymbol(for: kind))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 30, height: 30)
                    .background(
                        tint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(active ? .medium : .regular))
                        .foregroundStyle(active ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
                Spacer(minLength: 8)
                if active {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(accentColor)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, subtitle == nil ? 0 : 8)
            .frame(minHeight: CorbaseTheme.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: active)
    }

    // MARK: - APPEARANCE

    private var appearanceSection: some View {
        section(l10n.secAppearance) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(l10n.accentColorTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textSecondary)

                    CorbaseAccentPicker(
                        selected: store.accentTheme,
                        l10n: l10n
                    ) { theme in
                        store.setAccentTheme(theme)
                    }
                }
                .padding(16)

                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.matchAppIconTitle)
                            .font(.body)
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Text(l10n.matchAppIconSub)
                            .font(.caption)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                    }
                    Spacer(minLength: 8)
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { store.syncAppIconWithAccent },
                            set: { store.setSyncAppIconWithAccent($0) }
                        )
                    )
                    .labelsHidden()
                    .accessibilityLabel(l10n.matchAppIconTitle)
                    .tint(CorbaseTheme.toggleTint(for: corbaseAccent))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: CorbaseTheme.minTouchTarget)

                Divider().overlay(CorbaseTheme.border).padding(.leading, 16)

                // Language order strictly: System | EN | RU (EN before RU)
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(l10n.langTitle)
                            .font(.subheadline.weight(.medium))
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

                    VStack(alignment: .leading, spacing: 8) {
                        Text(l10n.displayTitle)
                            .font(.subheadline.weight(.medium))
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
    }

    // MARK: - DATA & PERMISSIONS

    private var permissionsSection: some View {
        section(l10n.secData) {
            VStack(spacing: 0) {
                Button {
                    Task { await store.handleSettingsPermissionsTap() }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "heart.text.square")
                            .font(.body)
                            .foregroundStyle(accentColor)
                            .accessibilityHidden(true)
                        Text(l10n.reAuthButton)
                            .font(.body.weight(.medium))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .accessibilityHidden(true)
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
                        .accessibilityHidden(true)
                    Text(l10n.lastExportRowTitle)
                        .font(.body)
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text(
                        store.lastSuccessfulExportAt.map { l10n.todayLabel(for: $0) }
                            ?? l10n.lastExportNever
                    )
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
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
                            .accessibilityHidden(true)
                        Text(l10n.historyRowTitle)
                            .font(.body)
                            .foregroundStyle(CorbaseTheme.textPrimary)
                        Spacer(minLength: 8)
                        if !store.exportHistory.isEmpty {
                            Text("\(store.exportHistory.count)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textMuted)
                        }
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: CorbaseTheme.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - ABOUT (strictly 3 rows: Privacy Policy, Rate on the App Store, corbase.app)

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
                .font(.footnote)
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
                    .font(.body)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textMuted)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: CorbaseTheme.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .tracking(0.8)
            .foregroundStyle(CorbaseTheme.textMuted)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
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

private struct ShortcutsAutomationSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.corbaseAccent) private var corbaseAccent
    @Environment(\.colorScheme) private var colorScheme

    private var l10n: L10n { store.l10n }
    private var accentTextColor: Color { CorbaseTheme.accentText(for: corbaseAccent) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(l10n.shortcutsSheetTitle)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(l10n.shortcutsSheetDesc)
                            .font(.subheadline)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(Array(l10n.shortcutsStepList.enumerated()), id: \.offset) { idx, text in
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(idx + 1)")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                        .foregroundStyle(accentTextColor)
                                        .frame(width: 24, height: 24)
                                        .background(
                                            CorbaseTheme.accent(for: corbaseAccent).opacity(colorScheme == .dark ? 0.12 : 0.10),
                                            in: Circle()
                                        )
                                    Text(text)
                                        .font(.subheadline)
                                        .foregroundStyle(CorbaseTheme.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(16)
                    }

                    ShortcutsLink()
                        .shortcutsLinkStyle(colorScheme == .dark ? .darkOutline : .lightOutline)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(CorbaseTheme.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(l10n.done) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(accentTextColor)
                }
            }
        }
        .presentationDetents([.height(450), .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(store.preferredColorScheme)
        .environment(\.locale, store.l10n.locale)
        .environment(\.corbaseAccent, store.accentTheme)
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
                        VStack(alignment: .leading, spacing: 6) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.title3)
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)
                            Text(l10n.historyEmpty)
                                .font(.body)
                                .foregroundStyle(CorbaseTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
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
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("\(l10n.todayLabel(for: item.exportedAt)) · \(l10n.historyRangeLabel(for: item))")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 8)
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(statusColor.opacity(isSuccess ? 0.10 : 0.14), in: Capsule())
                }

                if let start = item.rangeStart, let end = item.rangeEnd {
                    Text("\(l10n.shortDateTime(start)) \u{2013} \(l10n.shortDateTime(end))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textSecondary)
                }

                if isSuccess {
                    HStack {
                        Text(
                            l10n.historyMeta(
                                samples: item.sampleCount,
                                workouts: item.workoutCount,
                                destination: item.destination
                            )
                        )
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        Spacer(minLength: 8)
                        Text(DateRangeValidator.formatByteSize(item.sizeBytes))
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textPrimary)
                    }
                } else if let errorMessage = item.errorMessage, !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(CorbaseTheme.error)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
        }
    }
}
