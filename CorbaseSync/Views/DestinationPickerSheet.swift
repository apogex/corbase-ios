import CorbaseSyncCore
import SwiftUI

struct DestinationPickerSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.corbaseAccent) private var corbaseAccent
    @Environment(\.colorScheme) private var colorScheme

    private var l10n: L10n { store.l10n }

    var body: some View {
        let customSub = store.syncDestinationKind == .customFolder ? store.syncFolderDisplayName : nil

        NavigationStack {
            ScrollView {
                CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                    VStack(spacing: 0) {
                        destinationRow(
                            kind: .iCloudContainer,
                            title: l10n.onb2ICloud,
                            subtitle: nil,
                            isSelected: store.syncDestinationKind == .iCloudContainer
                        ) {
                            guard store.syncDestinationKind != .iCloudContainer else {
                                dismiss()
                                return
                            }
                            Task {
                                let ok = await store.selectICloudContainer()
                                if ok {
                                    dismiss()
                                }
                            }
                        }

                        Divider().overlay(CorbaseTheme.border).padding(.leading, 62)

                        destinationRow(
                            kind: .customFolder,
                            title: l10n.storageCustomFolder,
                            subtitle: customSub,
                            isSelected: store.syncDestinationKind == .customFolder
                        ) {
                            dismiss()
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(250))
                                store.showFolderPicker = true
                            }
                        }

                        Divider().overlay(CorbaseTheme.border).padding(.leading, 62)

                        destinationRow(
                            kind: .manual,
                            title: l10n.onb2Manual,
                            subtitle: nil,
                            isSelected: store.syncDestinationKind == .manual
                        ) {
                            if store.syncDestinationKind != .manual {
                                store.selectManualDelivery()
                            }
                            dismiss()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(CorbaseTheme.canvas.ignoresSafeArea())
            .navigationTitle(l10n.destinationSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(l10n.done) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(CorbaseTheme.accentText(for: corbaseAccent))
                }
            }
        }
        .presentationDetents([.height(265), .medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(store.preferredColorScheme)
        .environment(\.locale, store.l10n.locale)
        .environment(\.corbaseAccent, store.accentTheme)
    }

    private func destinationRow(
        kind: SyncDestinationKind,
        title: String,
        subtitle: String?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let tint = CorbaseTheme.destinationTint(for: kind)
        let accentColor = CorbaseTheme.accent(for: corbaseAccent)

        return Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: CorbaseTheme.destinationSymbol(for: kind))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(
                        tint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .lineLimit(1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(accentColor)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}
