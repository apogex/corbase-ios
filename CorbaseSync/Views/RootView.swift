import CorbaseSyncCore
import SwiftUI

struct RootView: View {
    @Bindable var store: AppStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if !store.hasCompletedOnboarding {
                    OnboardingView(store: store)
                } else if horizontalSizeClass == .regular {
                    NavigationSplitView {
                        HomeView(store: store, isSplitSidebar: true)
                            .navigationSplitViewColumnWidth(min: 340, ideal: 400, max: 440)
                    } detail: {
                        switch store.sidebarDestination ?? .settings {
                        case .metrics:
                            MetricsPickerView(store: store, isEmbeddedInSplit: true)
                        case .settings:
                            SettingsView(store: store, isEmbeddedInSplit: true)
                        }
                    }
                    .tint(CorbaseTheme.accent)
                } else {
                    NavigationStack(path: $store.compactPath) {
                        HomeView(store: store, isSplitSidebar: false)
                            .navigationDestination(for: SidebarDestination.self) { dest in
                                switch dest {
                                case .metrics:
                                    MetricsPickerView(store: store, isEmbeddedInSplit: false)
                                case .settings:
                                    SettingsView(store: store, isEmbeddedInSplit: false)
                                }
                            }
                    }
                    .tint(CorbaseTheme.accent)
                }
            }
            .background(CorbaseTheme.canvas.ignoresSafeArea())

            if let toast = store.toastMessage {
                ToastBanner(message: toast, isError: store.toastIsError)
                    .padding(.top, 10)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .preferredColorScheme(store.preferredColorScheme)
        .environment(\.locale, store.l10n.locale)
        .sheet(isPresented: $store.showFolderPicker) {
            DocumentPicker(
                onPick: { url in
                    store.showFolderPicker = false
                    store.selectSyncFolder(url: url)
                },
                onCancel: {
                    store.showFolderPicker = false
                }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $store.showShareSheet) {
            if let fileURL = store.pendingResult?.archive.fileURL {
                ActivityShareSheet(fileURL: fileURL) { completed, activityName in
                    store.completeShare(completed: completed, activityName: activityName)
                }
                .ignoresSafeArea()
            }
        }
        .sheet(
            isPresented: $store.showDestinationActionSheet,
            onDismiss: { store.handleDestinationSheetDismissed() }
        ) {
            ArchiveReadySheet(store: store)
                .presentationDetents([.height(270)])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(store.preferredColorScheme)
                .environment(\.locale, store.l10n.locale)
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                store.handleSceneBecameActive()
            case .background:
                store.handleSceneEnteredBackground()
            default:
                break
            }
        }
    }
}

private struct ToastBanner: View {
    let message: String
    let isError: Bool

    var body: some View {
        let color = isError ? CorbaseTheme.error : CorbaseTheme.success
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(color)
                .font(.subheadline)
            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(CorbaseTheme.textPrimary)
                .lineLimit(3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            CorbaseTheme.elevated,
            in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusCallout, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusCallout, style: .continuous)
                .strokeBorder(color.opacity(0.65), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
    }
}

private struct ArchiveReadySheet: View {
    @Bindable var store: AppStore
    private var l10n: L10n { store.l10n }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.sheetTitle)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                if let res = store.pendingResult {
                    let c = res.archive.manifest.counts
                    let size = DateRangeValidator.formatByteSize(res.archive.sizeBytes)
                    Text(res.archive.filename)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textSecondary)
                        .lineLimit(1)
                    Text(l10n.archiveSummary(samples: c.samples, workouts: c.workouts, size: size))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textMuted)
                }
            }

            VStack(spacing: 10) {
                CorbasePrimaryButton(
                    title: l10n.sheetSave,
                    systemImage: "folder.badge.plus"
                ) {
                    Task { await store.savePendingToSyncFolder() }
                }

                Button {
                    store.openShareForPending()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                        Text(l10n.sheetShare)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(CorbaseTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        CorbaseTheme.secondaryButtonBg,
                        in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusChoiceCard, style: .continuous)
                            .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CorbaseTheme.canvas.ignoresSafeArea())
    }
}
