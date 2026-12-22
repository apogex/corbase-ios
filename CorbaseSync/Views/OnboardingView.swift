import CorbaseSyncCore
import SwiftUI

private enum HealthSetupOption {
    case all
    case manual
}

private enum FolderSetupOption {
    case syncFolder
    case manual
}

struct OnboardingView: View {
    @Bindable var store: AppStore
    @State private var step = 0
    @State private var showManualMetrics = false
    @State private var healthOption: HealthSetupOption = .all
    @State private var folderOption: FolderSetupOption = .syncFolder
    @State private var isBusy = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var l10n: L10n { store.l10n }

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
        .tint(CorbaseTheme.accent)
        .onAppear {
            if store.syncDestinationKind == .manual && store.hasCompletedOnboarding {
                folderOption = .manual
            }
        }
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

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? CorbaseTheme.accent : CorbaseTheme.borderStrong.opacity(0.6))
                        .frame(width: index == step ? 24 : 6, height: 5)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.85), value: step)

            Spacer()

            Button {
                store.hasCompletedOnboarding = true
            } label: {
                Text(l10n.skip)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .disabled(isBusy)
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
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n.onb1Title)
                    .font(.title.weight(.bold))
                    .tracking(-0.3)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Text(l10n.onb1Desc)
                    .font(.subheadline)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                CorbaseChoiceCard(
                    title: l10n.onb1All,
                    subtitle: l10n.onb1AllSub,
                    isSelected: healthOption == .all
                ) {
                    healthOption = .all
                }

                CorbaseChoiceCard(
                    title: l10n.onb1Custom,
                    subtitle: l10n.onb1CustomSub,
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
        let isCustomPicked = store.syncDestinationKind == .customFolder && store.syncFolderDisplayName != nil
        let folderTitle = isCustomPicked ? (store.syncFolderDisplayName ?? l10n.onb2ICloud) : l10n.onb2ICloud
        let folderSub = isCustomPicked ? l10n.onb2CustomSub : l10n.onb2ICloudSub

        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n.onb2Title)
                    .font(.title.weight(.bold))
                    .tracking(-0.3)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Text(l10n.onb2Desc)
                    .font(.subheadline)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                CorbaseChoiceCard(
                    title: folderTitle,
                    subtitle: folderSub,
                    isSelected: folderOption == .syncFolder
                ) {
                    folderOption = .syncFolder
                }

                CorbaseChoiceCard(
                    title: l10n.onb2Manual,
                    subtitle: l10n.onb2ManualSub,
                    isSelected: folderOption == .manual
                ) {
                    folderOption = .manual
                }
            }

            Button {
                folderOption = .syncFolder
                store.showFolderPicker = true
            } label: {
                Text(l10n.onb2ChooseOther)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 4)
        }
    }

    private var stepThreeAutoExport: some View {
        let canAutoSave = folderOption == .syncFolder && store.hasSyncFolder
        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n.onb3Title)
                    .font(.title.weight(.bold))
                    .tracking(-0.3)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Text(l10n.onb3Desc)
                    .font(.subheadline)
                    .foregroundStyle(CorbaseTheme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                CorbaseChoiceCard(
                    title: l10n.autoOffTitle,
                    subtitle: l10n.autoOffSub,
                    isSelected: store.autoExportMode == .off
                ) {
                    store.autoExportMode = .off
                }

                CorbaseChoiceCard(
                    title: l10n.autoSaveTitle,
                    subtitle: canAutoSave ? l10n.autoSaveSub : l10n.autoSaveDisabledSub,
                    isSelected: store.autoExportMode == .save && canAutoSave,
                    isEnabled: canAutoSave
                ) {
                    store.autoExportMode = .save
                }

                CorbaseChoiceCard(
                    title: l10n.autoAskTitle,
                    subtitle: l10n.autoAskSub,
                    isSelected: store.autoExportMode == .ask
                ) {
                    store.autoExportMode = .ask
                }
            }

            CorbaseQuietTip(
                title: l10n.shortcutTipTitle,
                bodyText: l10n.shortcutTipBody
            )
            .padding(.top, 4)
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
            if folderOption == .manual {
                store.selectManualDelivery()
                advanceToStep(2)
            } else if store.syncDestinationKind == .customFolder && store.hasSyncFolder {
                advanceToStep(2)
            } else {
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
