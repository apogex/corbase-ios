import CorbaseSyncCore
import SwiftUI

struct MetricsPickerView: View {
    @Bindable var store: AppStore
    let isEmbeddedInSplit: Bool

    @State private var searchText = ""
    @State private var expandedCategories: Set<MetricCategoryID> = [.heart, .activity]

    private var l10n: L10n { store.l10n }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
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
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .background(CorbaseTheme.canvas.ignoresSafeArea())
        .navigationTitle(l10n.metricsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: l10n.searchPlaceholder)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(l10n.all) {
                    store.selectAllMetrics()
                }
                .foregroundStyle(CorbaseTheme.accent)
                Button(l10n.reset) {
                    store.resetMetrics()
                }
                .foregroundStyle(CorbaseTheme.textSecondary)
            }
        }
        .alert(l10n.requestMissingPermsTitle, isPresented: $store.shouldPromptPermissionRefresh) {
            Button(l10n.requestNow) {
                Task { await store.requestHealthKitPermissions(all: false) }
            }
            Button(l10n.cancel, role: .cancel) {}
        } message: {
            Text(l10n.requestMissingPermsMsg)
        }
    }

    private var gpxToggleCard: some View {
        let isShortRange = DateRangeValidator.shouldAutoEnableGPX(daysCount: max(1, store.estimatedDaysCount))
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(l10n.gpxLabel)
                    .font(.footnote.weight(.semibold))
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
            .tint(CorbaseTheme.accent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                .strokeBorder(CorbaseTheme.border, lineWidth: 1)
        )
    }

    private func categoryCard(_ category: MetricCategoryID, metrics: [MetricDefinition]) -> some View {
        let allCategoryMetrics = MetricCatalog.metrics(in: category)
        let selectedCount = allCategoryMetrics.filter { store.selectedMetricIDs.contains($0.id) }.count
        let allOn = selectedCount == allCategoryMetrics.count && !allCategoryMetrics.isEmpty
        let isOpen = expandedCategories.contains(category) || !searchText.trimmingCharacters(in: .whitespaces).isEmpty

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    if expandedCategories.contains(category) {
                        expandedCategories.remove(category)
                    } else {
                        expandedCategories.insert(category)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .rotationEffect(.degrees(isOpen ? 90 : 0))
                        Text(l10n.categoryName(category))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                            .lineLimit(1)
                        Text("\(selectedCount)/\(allCategoryMetrics.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textMuted)
                        Spacer(minLength: 4)
                    }
                }
                .buttonStyle(.plain)

                Toggle(
                    "",
                    isOn: Binding(
                        get: { allOn },
                        set: { _ in store.toggleCategory(category) }
                    )
                )
                .labelsHidden()
                .tint(CorbaseTheme.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if isOpen {
                Divider().overlay(CorbaseTheme.border)

                VStack(spacing: 0) {
                    ForEach(Array(metrics.enumerated()), id: \.element.id) { idx, metric in
                        let isSelected = store.selectedMetricIDs.contains(metric.id)
                        Button {
                            store.toggleMetric(metric.id)
                        } label: {
                            HStack(spacing: 10) {
                                Text(metric.title(isRussian: l10n.isRussian))
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                                    .font(.body)
                                    .foregroundStyle(isSelected ? CorbaseTheme.accent : CorbaseTheme.borderStrong)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if idx < metrics.count - 1 {
                            Divider()
                                .overlay(CorbaseTheme.border)
                                .padding(.leading, 14)
                        }
                    }
                }
                .background(CorbaseTheme.canvas)
            }
        }
        .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                .strokeBorder(CorbaseTheme.border, lineWidth: 1)
        )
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
