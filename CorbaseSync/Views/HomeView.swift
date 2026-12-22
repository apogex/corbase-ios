import CorbaseSyncCore
import SwiftUI

private enum ActiveDateField: String, Identifiable {
    case from
    case to

    var id: String { rawValue }
}

struct HomeView: View {
    @Bindable var store: AppStore
    let isSplitSidebar: Bool

    @State private var exportTrigger = 0
    @State private var activeDateField: ActiveDateField? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var l10n: L10n { store.l10n }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                statusStrip
                periodCard
                if store.period == .custom {
                    dateRangeCard
                }
                metricsRow
                if store.showInlineGPXToggle {
                    inlineGPXRow
                }
            }
            .frame(maxWidth: CorbaseTheme.maxReadableWidth, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .background(CorbaseTheme.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            CorbaseBottomActionBar {
                exportButton
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            leadingBrandToolbarItem
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if isSplitSidebar {
                        store.sidebarDestination = .settings
                    } else {
                        store.compactPath.append(.settings)
                    }
                } label: {
                    Image(systemName: "gearshape")
                        .font(.body.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textSecondary)
                }
                .accessibilityLabel(l10n.settingsTitle)
            }
        }
        .sensoryFeedback(.selection, trigger: store.period)
        .sensoryFeedback(.impact(weight: .medium), trigger: exportTrigger)
        .sheet(item: $activeDateField) { field in
            datePickerSheet(for: field)
        }
    }

    @ToolbarContentBuilder
    private var leadingBrandToolbarItem: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarLeading) {
                brandHeader
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) {
                brandHeader
            }
        }
    }

    private var brandHeader: some View {
        HStack(spacing: 11) {
            CorbaseBrandIcon(size: 32)
            Text(l10n.appTitle)
                .font(.system(size: 24, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(CorbaseTheme.textPrimary)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    @ViewBuilder
    private var statusStrip: some View {
        switch store.phase {
        case let .running(stepIndex, progress):
            let clamped = min(1.0, max(0.0, progress))
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(l10n.statusSyncing)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.accent)
                        Spacer()
                        Text("\(Int((clamped * 100).rounded()))%")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textPrimary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(CorbaseTheme.segmentTrack)
                            Capsule()
                                .fill(CorbaseTheme.accent)
                                .frame(width: max(10, geo.size.width * clamped))
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: clamped)
                        }
                    }
                    .frame(height: 10)
                    HStack {
                        ForEach(Array(l10n.syncSteps.enumerated()), id: \.offset) { idx, label in
                            Text(label)
                                .font(.footnote.weight(idx <= stepIndex ? .semibold : .regular))
                                .foregroundStyle(idx <= stepIndex ? CorbaseTheme.textPrimary : CorbaseTheme.textMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            if idx < l10n.syncSteps.count - 1 {
                                Spacer()
                            }
                        }
                    }
                }
                .padding(16)
            }

        case .fresh:
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCallout) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(CorbaseTheme.success)
                        .frame(width: 8, height: 8)
                    Text(l10n.statusFresh)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(CorbaseTheme.success)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Button(l10n.retry) {
                        Task { await store.startExport(auto: false, force: true) }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

        case let .done(sizeBytes, fileURL):
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCallout) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(CorbaseTheme.success)
                        .frame(width: 8, height: 8)
                    Text("\(l10n.done) · \(DateRangeValidator.formatByteSize(sizeBytes))")
                        .font(.footnote.weight(.medium).monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    if fileURL != nil {
                        Button(l10n.share) {
                            store.showShareSheet = true
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.accent)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

        case let .failed(message):
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCallout) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(CorbaseTheme.error)
                        .frame(width: 8, height: 8)
                    Text(message)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(CorbaseTheme.error)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

        case .idle:
            let destShort = shortDestinationLabel
            CorbaseCard(cornerRadius: CorbaseTheme.radiusCallout) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(store.lastSuccessfulExportAt != nil ? CorbaseTheme.success : CorbaseTheme.textMuted)
                        .frame(width: 8, height: 8)
                    if let last = store.lastSuccessfulExportAt {
                        Text("\(l10n.todayLabel(for: last)) · \(destShort)")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .lineLimit(1)
                    } else {
                        Text("\(l10n.statusNoExportYet) · \(destShort)")
                            .font(.footnote)
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
    }

    private var shortDestinationLabel: String {
        switch store.syncDestinationKind {
        case .iCloudContainer:
            return "iCloud Drive"
        case .customFolder:
            guard let name = store.syncFolderDisplayName else { return l10n.statusDestManual }
            return name.hasPrefix("iCloud Drive") ? "iCloud Drive" : name
        case .manual:
            return l10n.statusDestManual
        }
    }

    private var periodCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(l10n.periodSection)
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.horizontal, 4)

            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                VStack(spacing: 14) {
                    Button {
                        store.setPeriod(.custom)
                    } label: {
                        HStack(alignment: .center, spacing: 8) {
                            switch store.resolvedWindowResult {
                            case let .success(window):
                                if store.period == .allTime && store.earliestHealthDate == nil {
                                    Text(l10n.allTimeRangePlaceholder)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(CorbaseTheme.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text(l10n.allTimeShort)
                                        .font(.caption)
                                        .foregroundStyle(CorbaseTheme.textMuted)
                                } else {
                                    let parts = rangeDisplayParts(window)
                                    HStack(spacing: 6) {
                                        Text(parts.start)
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(CorbaseTheme.textPrimary)
                                        Text("\u{2013}")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(CorbaseTheme.textMuted)
                                        Text(parts.end)
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(CorbaseTheme.textPrimary)
                                    }
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    Spacer(minLength: 4)
                                    Text(window.isOverlap ? l10n.overlapShort : "\(window.daysCount) \(l10n.daysShort)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(CorbaseTheme.textMuted)
                                }
                            case let .failure(error):
                                HStack(spacing: 6) {
                                    Image(systemName: "exclamationmark.circle.fill")
                                        .font(.footnote)
                                        .foregroundStyle(CorbaseTheme.error)
                                    Text(l10n.validationError(error))
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(CorbaseTheme.error)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .overlay(CorbaseTheme.border)

                    // Neutral 2 x 3 period grid (Quiet Precision: no orange fill here)
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                        ],
                        spacing: 10
                    ) {
                        periodButton(.sinceLast)
                        periodButton(.sevenDays)
                        periodButton(.thirtyDays)
                        periodButton(.ninetyDays)
                        periodButton(.allTime)
                        periodButton(.custom, systemImage: "calendar")
                    }
                }
                .padding(16)
            }
        }
    }

    private func periodButton(_ period: ExportPeriod, systemImage: String? = nil) -> some View {
        let active = store.period == period
        return Button {
            store.setPeriod(period)
        } label: {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption.weight(.medium))
                }
                Text(l10n.periodLabel(period))
                    .font(.footnote.weight(active ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(active ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.horizontal, 8)
            .background(
                active ? CorbaseTheme.segmentThumb : CorbaseTheme.canvas,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                    .strokeBorder(active ? CorbaseTheme.borderStrong : CorbaseTheme.border.opacity(0.6), lineWidth: active ? 0.75 : 0.5)
            )
            .shadow(
                color: CorbaseTheme.cardShadowBase.opacity(active && colorScheme == .light ? 0.08 : 0),
                radius: 2,
                y: 1
            )
        }
        .buttonStyle(.plain)
    }

    private var dateRangeCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(l10n.dateRangeSection)
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.horizontal, 4)

            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                VStack(spacing: 0) {
                    dateRangeRow(
                        label: l10n.dateFrom,
                        dateText: l10n.pickerDate(store.customStartDate)
                    ) {
                        activeDateField = .from
                    }

                    Divider()
                        .overlay(CorbaseTheme.border)
                        .padding(.leading, 16)

                    dateRangeRow(
                        label: l10n.dateTo,
                        dateText: l10n.pickerDate(store.customEndDate)
                    ) {
                        activeDateField = .to
                    }
                }
            }

            if case let .failure(error) = store.resolvedWindowResult {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(CorbaseTheme.error)
                    Text(l10n.validationError(error))
                        .font(.caption)
                        .foregroundStyle(CorbaseTheme.error)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func dateRangeRow(
        label: String,
        dateText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(label)
                    .font(.body)
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Spacer()
                Text(dateText)
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(CorbaseTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(CorbaseTheme.secondaryButtonBg, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
                    )
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func datePickerSheet(for field: ActiveDateField) -> some View {
        let now = Date()
        let maxStart = min(store.customEndDate, now)
        let minEnd = min(store.customStartDate, now)

        return NavigationStack {
            VStack(spacing: 0) {
                switch field {
                case .from:
                    DatePicker(
                        l10n.dateFrom,
                        selection: Binding(
                            get: { store.customStartDate },
                            set: { store.updateCustomDates(start: $0, end: store.customEndDate) }
                        ),
                        in: ...maxStart,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(CorbaseTheme.accent)
                case .to:
                    DatePicker(
                        l10n.dateTo,
                        selection: Binding(
                            get: { store.customEndDate },
                            set: { store.updateCustomDates(start: store.customStartDate, end: $0) }
                        ),
                        in: minEnd...now,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(CorbaseTheme.accent)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .background(CorbaseTheme.canvas.ignoresSafeArea())
            .navigationTitle(field == .from ? l10n.dateFrom : l10n.dateTo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(l10n.done) {
                        activeDateField = nil
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(CorbaseTheme.accent)
                }
            }
        }
        .presentationDetents([.height(440)])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(store.preferredColorScheme)
        .environment(\.locale, store.l10n.locale)
    }

    private func rangeDisplayParts(_ window: ResolvedExportWindow) -> (start: String, end: String) {
        switch store.period {
        case .sinceLast:
            return (l10n.shortDateTime(window.start), l10n.shortDateTime(window.end))
        case .sevenDays, .thirtyDays:
            return (l10n.shortDate(window.start), l10n.shortDate(window.end, includeYear: true))
        case .ninetyDays, .allTime, .custom:
            return (l10n.shortDate(window.start, includeYear: true), l10n.shortDate(window.end, includeYear: true))
        }
    }

    private var metricsRow: some View {
        let allSelected = store.selectedMetricIDs.count == MetricCatalog.totalCount
        let gpxSuffix = store.includeGPX ? " · GPX" : ""
        let summary = allSelected
            ? "\(l10n.allCategories) (\(store.selectedMetricIDs.count))\(gpxSuffix)"
            : "\(store.selectedMetricIDs.count)/\(MetricCatalog.totalCount)\(gpxSuffix)"

        return Button {
            if isSplitSidebar {
                store.sidebarDestination = .metrics
            } else {
                store.compactPath.append(.metrics)
            }
        } label: {
            CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
                HStack {
                    Text(l10n.metricsRow)
                        .font(.body.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    Spacer(minLength: 8)
                    HStack(spacing: 6) {
                        Text(summary)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textMuted)
                    }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 54)
            }
        }
        .buttonStyle(.plain)
    }

    private var inlineGPXRow: some View {
        CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.gpxLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                    Text(store.includeGPX ? l10n.gpxInlineSubOn : l10n.gpxInlineSubOff)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 54)
        }
    }

    private var exportButton: some View {
        let isPacking: Bool
        if case .running = store.phase {
            isPacking = true
        } else {
            isPacking = false
        }

        let buttonText: String
        if isPacking {
            buttonText = l10n.packingButton
        } else if !store.isCustomDateValid || (store.period == .allTime && store.earliestHealthDate == nil) {
            buttonText = l10n.exportButton
        } else if store.isSinceLastFresh {
            buttonText = "\(l10n.exportButton) (0 KB)"
        } else {
            buttonText = "\(l10n.exportButton) (~\(store.estimatedArchiveSizeLabel))"
        }

        return CorbasePrimaryButton(
            title: buttonText,
            systemImage: "arrow.up.doc",
            isEnabled: store.canExport
        ) {
            exportTrigger += 1
            Task { await store.startExport(auto: false, force: true) }
        }
    }
}
