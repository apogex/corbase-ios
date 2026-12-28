import CorbaseSyncCore
import SwiftUI
import UIKit

struct RootView: View {
    @Bindable var store: AppStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let accentColor = CorbaseTheme.accent(for: store.accentTheme)

        ZStack(alignment: .bottom) {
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
                            MetricsPickerView(store: store)
                        case .settings:
                            SettingsView(store: store)
                        case .history:
                            ExportHistoryView(store: store)
                        }
                    }
                    .tint(accentColor)
                } else {
                    NavigationStack(path: $store.compactPath) {
                        HomeView(store: store, isSplitSidebar: false)
                            .navigationDestination(for: SidebarDestination.self) { dest in
                                switch dest {
                                case .metrics:
                                    MetricsPickerView(store: store)
                                case .settings:
                                    SettingsView(store: store)
                                case .history:
                                    ExportHistoryView(store: store)
                                }
                            }
                    }
                    .tint(accentColor)
                }
            }
            .background(CorbaseTheme.canvas.ignoresSafeArea())

            if let toast = store.toastMessage {
                ToastBanner(message: toast, isError: store.toastIsError)
                    .padding(.bottom, 88)
                    .padding(.horizontal, 16)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .accessibilityElement(children: .combine)
                    .zIndex(10)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: store.toastMessage)
        .onChange(of: store.toastMessage) { _, newValue in
            if let newValue {
                UIAccessibility.post(notification: .announcement, argument: newValue)
            }
        }
        .preferredColorScheme(store.preferredColorScheme)
        .environment(\.locale, store.l10n.locale)
        .environment(\.corbaseAccent, store.accentTheme)
        .sheet(isPresented: $store.showDestinationSheet) {
            DestinationPickerSheet(store: store)
        }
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
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(color)
                .font(.body)
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(CorbaseTheme.textPrimary)
                .lineLimit(3)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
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
