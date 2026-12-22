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
        .confirmationDialog(
            store.pendingResult.map { "\(store.l10n.sheetTitle): \($0.archive.filename)" } ?? store.l10n.sheetTitle,
            isPresented: $store.showDestinationActionSheet,
            titleVisibility: .visible
        ) {
            Button(store.l10n.sheetSave) {
                Task { await store.savePendingToSyncFolder() }
            }
            Button(store.l10n.sheetShare) {
                store.openShareForPending()
            }
            Button(store.l10n.cancel, role: .cancel) {
                store.cancelPendingArchive()
            }
        } message: {
            if let res = store.pendingResult {
                let c = res.archive.manifest.counts
                let size = DateRangeValidator.formatByteSize(res.archive.sizeBytes)
                Text("\(c.samples) samples · \(c.workouts) workouts · \(size)")
            }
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
