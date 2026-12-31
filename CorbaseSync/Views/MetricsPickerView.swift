import CorbaseSyncCore
import SwiftUI

struct MetricsPickerView: View {
    @Bindable var store: AppStore
    var isOnboarding: Bool = false
    var onOnboardingComplete: (() -> Void)? = nil

    @State private var searchText = ""
    @State private var expandedCategories: Set<MetricCategoryID> = []
    @State private var isRequestingPermissions = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.corbaseAccent) private var corbaseAccent

    private var l10n: L10n { store.l10n }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                utilityRow

                gpxToggleCard

                ForEach(MetricCategoryID.allCases) { category in
                    let filtered = filteredMetrics(in: category)
                    if !filtered.isEmpty {
                        categoryCard(category, metrics: filtered)
                    }
                }
            }
            .frame(maxWidth: CorbaseTheme.maxReadableWidth)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .background(CorbaseTheme.canvas.ignoresSafeArea())
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: l10n.searchPlaceholder
        )
        .safeAreaInset(edge: .bottom) {
            if isOnboarding {
                CorbaseBottomActionBar {
                    CorbasePrimaryButton(
                        title: l10n.saveAndAllow,
                        isEnabled: !isRequestingPermissions && !store.selectedMetricIDs.isEmpty
                    ) {
                        Task { await handleOnboardingSaveTap() }
                    }
                }
            }
        }
        .navigationTitle(l10n.metricsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .alert(l10n.requestMissingPermsTitle, isPresented: $store.shouldPromptPermissionRefresh) {
            Button(l10n.requestNow) {
                Task { await store.requestHealthKitPermissions(all: false) }
            }
            Button(l10n.cancel, role: .cancel) {}
        } message: {
            Text(l10n.requestMissingPermsMsg)
        }
    }

    private var utilityRow: some View {
        HStack(spacing: 8) {
            Text(l10n.selectedCountSummary(selected: store.selectedMetricIDs.count, total: MetricCatalog.totalCount))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(CorbaseTheme.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            EqualWidthHStackLayout(spacing: 8, minItemWidth: 76) {
                utilityButton(title: l10n.all) {
                    store.selectAllMetrics()
                }
                utilityButton(title: l10n.reset) {
                    store.resetMetrics()
                }
            }
        }
        .frame(minHeight: 40)
        .padding(.horizontal, 2)
    }

    private func utilityButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(CorbaseTheme.textPrimary)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 36)
                .background(
                    CorbaseTheme.secondaryButtonBg,
                    in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusButtonSmall, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: CorbaseTheme.radiusButtonSmall, style: .continuous)
                        .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
                )
                .frame(minHeight: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var gpxToggleCard: some View {
        let isShortRange = DateRangeValidator.shouldAutoEnableGPX(daysCount: max(1, store.estimatedDaysCount))
        let tint = CorbaseTheme.categoryTint(for: .biomech)

        return CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
            HStack(spacing: 12) {
                Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 32, height: 32)
                    .background(
                        tint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.gpxLabel)
                        .font(.body.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    Text(isShortRange ? l10n.gpxHintOn : l10n.gpxHintOff)
                        .font(.caption)
                        .foregroundStyle(CorbaseTheme.textSecondary)
                }
                Spacer(minLength: 8)
                Toggle(
                    "",
                    isOn: Binding(
                        get: { store.includeGPX },
                        set: { store.setIncludeGPXManually($0) }
                    )
                )
                .labelsHidden()
                .accessibilityLabel(l10n.gpxLabel)
                .tint(CorbaseTheme.toggleTint(for: corbaseAccent))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
        }
    }

    private func categoryCard(_ category: MetricCategoryID, metrics: [MetricDefinition]) -> some View {
        let allCategoryMetrics = MetricCatalog.metrics(in: category)
        let selectedCount = allCategoryMetrics.filter { store.selectedMetricIDs.contains($0.id) }.count
        let triState: SelectionTriState
        if selectedCount == 0 {
            triState = .none
        } else if selectedCount == allCategoryMetrics.count {
            triState = .all
        } else {
            triState = .partial
        }
        let isOpen = expandedCategories.contains(category) || !searchText.trimmingCharacters(in: .whitespaces).isEmpty
        let tint = CorbaseTheme.categoryTint(for: category)

        return CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button {
                        if expandedCategories.contains(category) {
                            expandedCategories.remove(category)
                        } else {
                            expandedCategories.insert(category)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: CorbaseTheme.categorySymbol(for: category))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(tint)
                                .frame(width: 30, height: 30)
                                .background(
                                    tint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(l10n.categoryName(category))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(CorbaseTheme.textPrimary)
                                    .lineLimit(1)
                                Text("\(selectedCount)/\(allCategoryMetrics.count)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textMuted)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .rotationEffect(.degrees(isOpen ? 90 : 0))
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(isOpen ? l10n.accessibilityExpanded : l10n.accessibilityCollapsed)

                    Button {
                        store.toggleCategory(category)
                    } label: {
                        CorbaseTriStateIndicator(state: triState, size: 22)
                            .frame(width: 38, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: triState)
                    .accessibilityLabel(l10n.accessibilityToggleCategory(name: l10n.categoryName(category)))
                    .accessibilityValue(l10n.selectedCountSummary(selected: selectedCount, total: allCategoryMetrics.count))
                    .accessibilityAddTraits(triState == .all ? .isSelected : [])
                }
                .padding(.leading, 14)
                .padding(.trailing, 8)
                .frame(minHeight: 56)

                if isOpen {
                    Divider().overlay(CorbaseTheme.border)

                    VStack(spacing: 0) {
                        ForEach(Array(metrics.enumerated()), id: \.element.id) { idx, metric in
                            let isSelected = store.selectedMetricIDs.contains(metric.id)
                            Button {
                                store.toggleMetric(metric.id)
                            } label: {
                                HStack(spacing: 12) {
                                    Text(metric.title(isRussian: l10n.isRussian))
                                        .font(.body)
                                        .foregroundStyle(isSelected ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 8)
                                    CorbaseTriStateIndicator(state: isSelected ? .all : .none, size: 22)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .frame(minHeight: CorbaseTheme.minTouchTarget)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                            .sensoryFeedback(.selection, trigger: isSelected)

                            if idx < metrics.count - 1 {
                                Divider()
                                    .overlay(CorbaseTheme.border)
                                    .padding(.leading, 16)
                            }
                        }
                    }
                    .background(CorbaseTheme.canvas.opacity(0.6))
                }
            }
        }
    }

    private func handleOnboardingSaveTap() async {
        isRequestingPermissions = true
        defer { isRequestingPermissions = false }
        await store.requestHealthKitPermissions(all: false, showConfirmationToast: false)
        dismiss()
        onOnboardingComplete?()
    }

    private func filteredMetrics(in category: MetricCategoryID) -> [MetricDefinition] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let items = MetricCatalog.metrics(in: category)
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.titleEN.lowercased().contains(q) || $0.titleRU.lowercased().contains(q)
        }
    }
}

private struct EqualWidthHStackLayout: Layout {
    var spacing: CGFloat = 8
    var minItemWidth: CGFloat = 72

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let itemWidth = max(minItemWidth, sizes.map(\.width).max() ?? 0)
        let maxHeight = sizes.map(\.height).max() ?? 0
        let totalWidth = itemWidth * CGFloat(subviews.count) + spacing * CGFloat(max(0, subviews.count - 1))
        return CGSize(width: totalWidth, height: maxHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let itemWidth = max(minItemWidth, sizes.map(\.width).max() ?? 0)
        var x = bounds.minX
        for subview in subviews {
            subview.place(
                at: CGPoint(x: x, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(width: itemWidth, height: bounds.height)
            )
            x += itemWidth + spacing
        }
    }
}
