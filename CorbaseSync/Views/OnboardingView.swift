import CorbaseSyncCore
import SwiftUI

private enum HealthSetupOption {
    case all
    case manual
}

private enum FolderSetupOption {
    case iCloud
    case customFolder
    case manual
}

struct OnboardingView: View {
    @Bindable var store: AppStore
    @State private var step = 0
    @State private var showManualMetrics = false
    @State private var healthOption: HealthSetupOption = .all
    @State private var folderOption: FolderSetupOption = .iCloud
    @State private var isBusy = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.corbaseAccent) private var corbaseAccent

    private var l10n: L10n { store.l10n }
    private var accentColor: Color { CorbaseTheme.accent(for: corbaseAccent) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar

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
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
            }
            .background(CorbaseTheme.canvas.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                CorbaseBottomActionBar {
                    CorbasePrimaryButton(
                        title: step < 2 ? l10n.next : l10n.getStarted,
                        isEnabled: !isBusy
                    ) {
                        Task { await handlePrimaryTap() }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showManualMetrics) {
                MetricsPickerView(
                    store: store,
                    isEmbeddedInSplit: false,
                    isOnboarding: true,
                    onOnboardingComplete: {
                        advanceToStep(1)
                    }
                )
            }
        }
        .tint(accentColor)
        .onAppear {
            switch store.syncDestinationKind {
            case .iCloudContainer:
                folderOption = .iCloud
            case .customFolder:
                folderOption = .customFolder
            case .manual:
                folderOption = store.hasCompletedOnboarding ? .manual : .iCloud
            }
        }
        .onChange(of: store.lastFolderPickToken) { _, _ in
            folderOption = .customFolder
        }
    }

    private func heroBadge(_ systemImage: String, tint: Color) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 44, height: 44)
            .background(
                tint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(tint.opacity(0.22), lineWidth: 0.75)
            )
            .accessibilityHidden(true)
    }

    private var topBar: some View {
        HStack {
            Button {
                goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .frame(width: 44, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .opacity(step > 0 ? 1 : 0)
            .disabled(step == 0 || isBusy)
            .accessibilityLabel(l10n.back)

            Spacer()

            Button {
                store.hasCompletedOnboarding = true
            } label: {
                Text(l10n.skip)
                    .font(.body)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .disabled(isBusy)
        }
        .overlay(alignment: .center) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? accentColor : CorbaseTheme.borderStrong.opacity(0.6))
                        .frame(width: index == step ? 24 : 6, height: 5)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.85), value: step)
        }
        .padding(.horizontal, 20)
        .frame(height: 44)
        .frame(maxWidth: CorbaseTheme.maxReadableWidth)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private var stepOneHealthAccess: some View {
        let showCount = store.hasCustomizedMetricsInOnboarding || store.selectedMetricIDs.count < MetricCatalog.totalCount
        let countMeta = showCount ? "\(store.selectedMetricIDs.count)/\(MetricCatalog.totalCount)" : nil

        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    heroBadge("heart.text.square.fill", tint: CorbaseTheme.categoryTint(for: .heart))
                    Text(l10n.onb1Title)
                        .font(.title2.weight(.bold))
                        .tracking(-0.3)
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(l10n.onb1Desc)
                    .font(.body)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                CorbaseChoiceCard(
                    title: l10n.onb1All,
                    subtitle: l10n.onb1AllSub,
                    systemImage: "checkmark.seal.fill",
                    iconTint: CorbaseTheme.success,
                    isSelected: healthOption == .all
                ) {
                    healthOption = .all
                }

                CorbaseChoiceCard(
                    title: l10n.onb1Custom,
                    subtitle: l10n.onb1CustomSub,
                    systemImage: "slider.horizontal.3",
                    iconTint: accentColor,
                    trailingMeta: countMeta,
                    isSelected: healthOption == .manual
                ) {
                    healthOption = .manual
                    showManualMetrics = true
                }
            }

            CorbaseQuietNote(text: l10n.onb1Note)
                .padding(.top, 4)
        }
    }

    private var stepTwoSyncFolder: some View {
        let customSub = (store.syncDestinationKind == .customFolder ? store.syncFolderDisplayName : nil)
            ?? l10n.onb2CustomPlaceholderSub

        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    heroBadge("icloud.and.arrow.up.fill", tint: CorbaseTheme.destinationTint(for: .iCloudContainer))
                    Text(l10n.onb2Title)
                        .font(.title2.weight(.bold))
                        .tracking(-0.3)
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(l10n.onb2Desc)
                    .font(.body)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                CorbaseChoiceCard(
                    title: l10n.onb2ICloud,
                    subtitle: l10n.onb2ICloudSub,
                    systemImage: CorbaseTheme.destinationSymbol(for: .iCloudContainer),
                    iconTint: CorbaseTheme.destinationTint(for: .iCloudContainer),
                    isSelected: folderOption == .iCloud
                ) {
                    folderOption = .iCloud
                }

                CorbaseChoiceCard(
                    title: l10n.storageCustomFolder,
                    subtitle: customSub,
                    systemImage: CorbaseTheme.destinationSymbol(for: .customFolder),
                    iconTint: CorbaseTheme.destinationTint(for: .customFolder),
                    isSelected: folderOption == .customFolder
                ) {
                    store.showFolderPicker = true
                }

                CorbaseChoiceCard(
                    title: l10n.onb2Manual,
                    subtitle: l10n.onb2ManualSub,
                    systemImage: CorbaseTheme.destinationSymbol(for: .manual),
                    iconTint: CorbaseTheme.destinationTint(for: .manual),
                    isSelected: folderOption == .manual
                ) {
                    folderOption = .manual
                }
            }
        }
    }

    private var stepThreeAutoExport: some View {
        let hasFolder = folderOption != .manual && store.hasSyncFolder
        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    heroBadge("bolt.badge.automatic.fill", tint: accentColor)
                    Text(l10n.onb3Title)
                        .font(.title2.weight(.bold))
                        .tracking(-0.3)
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(l10n.onb3Desc)
                    .font(.body)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                CorbaseChoiceCard(
                    title: l10n.autoEnabledTitle,
                    subtitle: hasFolder ? l10n.autoEnabledSubFolder : l10n.autoEnabledSubManual,
                    systemImage: "arrow.triangle.2.circlepath",
                    iconTint: CorbaseTheme.success,
                    isSelected: store.autoExportMode == .enabled
                ) {
                    store.autoExportMode = .enabled
                }

                CorbaseChoiceCard(
                    title: l10n.autoDisabledTitle,
                    subtitle: l10n.autoDisabledSub,
                    systemImage: "hand.tap.fill",
                    iconTint: CorbaseTheme.textSecondary,
                    isSelected: store.autoExportMode == .disabled
                ) {
                    store.autoExportMode = .disabled
                }
            }
        }
    }

    private func handlePrimaryTap() async {
        isBusy = true
        defer { isBusy = false }

        switch step {
        case 0:
            // Always trigger the HealthKit dialog on Step 1 Continue (both all and custom selections)
            await store.requestHealthKitPermissions(all: healthOption == .all, showConfirmationToast: false)
            advanceToStep(1)

        case 1:
            switch folderOption {
            case .manual:
                store.selectManualDelivery()
                advanceToStep(2)
            case .customFolder:
                if store.syncDestinationKind == .customFolder && store.hasSyncFolder {
                    advanceToStep(2)
                } else {
                    store.showFolderPicker = true
                }
            case .iCloud:
                let connected = await store.selectICloudContainer()
                if connected {
                    advanceToStep(2)
                }
            }

        default:
            store.hasCompletedOnboarding = true
        }
    }

    private func advanceToStep(_ nextStep: Int) {
        if reduceMotion {
            step = nextStep
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                step = nextStep
            }
        }
    }

    private func goBack() {
        guard step > 0 else { return }
        advanceToStep(step - 1)
    }
}
