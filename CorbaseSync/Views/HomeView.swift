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
    @Environment(\.corbaseAccent) private var corbaseAccent

    private var l10n: L10n { store.l10n }
    private var accentColor: Color { CorbaseTheme.accent(for: corbaseAccent) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                syncStatusCard
                periodCard
                if store.period == .custom {
                    dateRangeCard
                }
                exportSetupCard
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
        .task {
            if store.period == .allTime && store.earliestHealthDate == nil {
                await store.loadEarliestHealthDateIfNeeded()
            }
        }
        .toolbar {
            leadingBrandToolbarItem
            trailingSettingsToolbarItem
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

    @ToolbarContentBuilder
    private var trailingSettingsToolbarItem: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    navigate(to: .settings)
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(l10n.settingsTitle)
            }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    navigate(to: .settings)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                        .frame(width: 36, height: 36)
                        .corbaseGlassActionSurface()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l10n.settingsTitle)
            }
        }
    }

    private var brandHeader: some View {
        HStack(spacing: 11) {
            CorbaseBrandIcon(assetName: store.activeBrandIconAssetName, size: 32)
            Text(l10n.appTitle)
                .font(.title2.weight(.bold))
                .tracking(-0.4)
                .foregroundStyle(CorbaseTheme.textPrimary)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func navigate(to destination: SidebarDestination) {
        if isSplitSidebar {
            store.sidebarDestination = destination
        } else {
            store.compactPath.append(destination)
        }
    }

    // MARK: - Always-visible SyncStatusCard

    @ViewBuilder
    private var syncStatusCard: some View {
        switch store.phase {
        case .running:
            CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.statusSyncing)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Text("\(l10n.periodLabel(store.period)) · \(l10n.selectedCountSummary(selected: store.selectedMetricIDs.count, total: MetricCatalog.totalCount))")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(CorbaseTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 66)
            }

        case let .done(samples, workouts, sizeBytes, destination, _):
            Button {
                navigate(to: .history)
            } label: {
                CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(CorbaseTheme.accentText(for: corbaseAccent))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.savedStatusSubtitle(destination: destination))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(l10n.archiveSummary(samples: samples, workouts: workouts, size: DateRangeValidator.formatByteSize(sizeBytes)))
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(minHeight: 66)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)

        case let .failed(message):
            Button {
                navigate(to: .history)
            } label: {
                CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(CorbaseTheme.error)
                            .accessibilityHidden(true)
                        Text(message)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(CorbaseTheme.error)
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CorbaseTheme.textMuted)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(minHeight: 66)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)

        case .idle:
            if let last = store.lastSuccessfulExportAt {
                let lastEntry = store.exportHistory.first(where: { $0.resolvedStatus == .succeeded })
                Button {
                    navigate(to: .history)
                } label: {
                    CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(accentColor)
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(l10n.syncedPrefix) · \(l10n.todayLabel(for: last))")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                if let lastEntry {
                                    Text(
                                        l10n.archiveSummary(
                                            samples: lastEntry.sampleCount,
                                            workouts: lastEntry.workoutCount,
                                            size: DateRangeValidator.formatByteSize(lastEntry.sizeBytes)
                                        )
                                    )
                                    .font(.footnote.monospacedDigit())
                                    .foregroundStyle(CorbaseTheme.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                } else {
                                    Text(l10n.statusReadySub)
                                        .font(.footnote)
                                        .foregroundStyle(CorbaseTheme.textSecondary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(minHeight: 66)
                        .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
            } else {
                CorbaseCard(cornerRadius: CorbaseTheme.radiusChoiceCard) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(CorbaseTheme.textMuted.opacity(0.6))
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.statusNoExportYet)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(l10n.statusNoExportSub)
                                .font(.footnote)
                                .foregroundStyle(CorbaseTheme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(minHeight: 66)
                }
            }
        }
    }

    // MARK: - RANGE Card

    private var periodCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(l10n.periodSection)
                .font(.footnote.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)

            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                VStack(spacing: 14) {
                    Button {
                        store.setPeriod(.custom)
                    } label: {
                        HStack(alignment: .center, spacing: 8) {
                            Image(systemName: "calendar")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)

                            switch store.resolvedWindowResult {
                            case let .success(window):
                                if store.period == .allTime && store.earliestHealthDate == nil {
                                    Text(l10n.allTimeRangePlaceholder)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(CorbaseTheme.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    durationCapsule(l10n.allTimeShort)
                                } else {
                                    let parts = rangeDisplayParts(window)
                                    HStack(spacing: 5) {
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
                                    .minimumScaleFactor(0.78)
                                    Spacer(minLength: 4)
                                    durationCapsule(durationBadgeText(for: window))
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

                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .overlay(CorbaseTheme.border)

                    // Neutral 2 x 3 period grid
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

    private func durationCapsule(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(CorbaseTheme.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(CorbaseTheme.secondaryButtonBg, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(CorbaseTheme.border, lineWidth: 0.5)
            )
            .lineLimit(1)
    }

    private func durationBadgeText(for window: ResolvedExportWindow) -> String {
        if store.period == .sinceLast {
            return DateRangeValidator.formatWindowDuration(
                start: window.start,
                end: window.end,
                isRussian: l10n.isRussian
            )
        }
        return "\(window.daysCount) \(l10n.daysShort)"
    }

    private func periodButton(_ period: ExportPeriod, systemImage: String? = nil) -> some View {
        let isDisabled = (period == .sinceLast && !store.hasPreviousExport)
        let active = !isDisabled && store.period == period
        return Button {
            store.setPeriod(period)
        } label: {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.callout.weight(.medium))
                }
                Text(l10n.periodLabel(period))
                    .font(.callout.weight(active ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .foregroundStyle(
                isDisabled
                    ? CorbaseTheme.textMuted.opacity(0.45)
                    : (active ? CorbaseTheme.textPrimary : CorbaseTheme.textSecondary)
            )
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .padding(.horizontal, 8)
            .background(
                active ? CorbaseTheme.segmentThumb : CorbaseTheme.canvas,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                    .strokeBorder(
                        isDisabled
                            ? CorbaseTheme.border.opacity(0.35)
                            : (active ? CorbaseTheme.borderStrong : CorbaseTheme.border.opacity(0.6)),
                        lineWidth: active ? 0.75 : 0.5
                    )
            )
            .shadow(
                color: CorbaseTheme.cardShadowBase.opacity(active && colorScheme == .light ? 0.08 : 0),
                radius: 2,
                y: 1
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var dateRangeCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(l10n.dateRangeSection)
                .font(.footnote.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)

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
                    .font(.body.weight(.medium).monospacedDigit())
                    .foregroundStyle(CorbaseTheme.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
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
                    .tint(accentColor)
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
                    .tint(accentColor)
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
                    .foregroundStyle(CorbaseTheme.accentText(for: corbaseAccent))
                }
            }
        }
        .presentationDetents([.height(440), .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(store.preferredColorScheme)
        .environment(\.locale, store.l10n.locale)
        .environment(\.corbaseAccent, store.accentTheme)
    }

    private func rangeDisplayParts(_ window: ResolvedExportWindow) -> (start: String, end: String) {
        switch store.period {
        case .sinceLast:
            return (l10n.shortDateTime(window.start), l10n.shortDateTime(window.end))
        case .sevenDays, .thirtyDays:
            return (l10n.shortDate(window.start), l10n.shortDate(window.end, includeYear: true))
        case .ninetyDays, .allTime, .custom:
            let cal = Calendar.current
            let sameYear = cal.component(.year, from: window.start) == cal.component(.year, from: window.end)
            return (l10n.shortDate(window.start, includeYear: !sameYear), l10n.shortDate(window.end, includeYear: true))
        }
    }

    // MARK: - Unified EXPORT SETUP Card

    private var exportSetupCard: some View {
        let allSelected = store.selectedMetricIDs.count == MetricCatalog.totalCount
        let gpxSuffix = store.includeGPX ? " · GPX" : ""
        let metricsSummary = allSelected
            ? "\(l10n.allCategories) (\(store.selectedMetricIDs.count))\(gpxSuffix)"
            : "\(store.selectedMetricIDs.count)/\(MetricCatalog.totalCount)\(gpxSuffix)"

        let destinationValue: String = {
            switch store.syncDestinationKind {
            case .iCloudContainer:
                return l10n.onb2ICloud
            case .customFolder:
                return store.syncFolderDisplayName ?? l10n.storageCustomFolder
            case .manual:
                return l10n.statusDestManual
            }
        }()
        let destTint = CorbaseTheme.destinationTint(for: store.syncDestinationKind)
        let destSymbol = CorbaseTheme.destinationSymbol(for: store.syncDestinationKind)

        return VStack(alignment: .leading, spacing: 6) {
            Text(l10n.setupSection)
                .font(.footnote.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)

            CorbaseCard(cornerRadius: CorbaseTheme.radiusCard) {
                VStack(spacing: 0) {
                    Button {
                        navigate(to: .metrics)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(accentColor)
                                .frame(width: 30, height: 30)
                                .background(
                                    accentColor.opacity(colorScheme == .dark ? 0.16 : 0.12),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .accessibilityHidden(true)
                            Text(l10n.metricsRow)
                                .font(.body.weight(.medium))
                                .foregroundStyle(CorbaseTheme.textPrimary)
                            Spacer(minLength: 8)
                            Text(metricsSummary)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textSecondary)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .overlay(CorbaseTheme.border)
                        .padding(.leading, 58)

                    Button {
                        store.showDestinationSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: destSymbol)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(destTint)
                                .frame(width: 30, height: 30)
                                .background(
                                    destTint.opacity(colorScheme == .dark ? 0.16 : 0.12),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .accessibilityHidden(true)
                            Text(l10n.destinationRow)
                                .font(.body.weight(.medium))
                                .foregroundStyle(CorbaseTheme.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer(minLength: 8)
                            Text(destinationValue)
                                .font(.subheadline)
                                .foregroundStyle(CorbaseTheme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.textMuted)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if store.showInlineGPXToggle {
                        Divider()
                            .overlay(CorbaseTheme.border)
                            .padding(.leading, 58)

                        HStack(spacing: 12) {
                            Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(CorbaseTheme.categoryTint(for: .biomech))
                                .frame(width: 30, height: 30)
                                .background(
                                    CorbaseTheme.categoryTint(for: .biomech).opacity(colorScheme == .dark ? 0.16 : 0.12),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.gpxLabel)
                                    .font(.body.weight(.medium))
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
                            .accessibilityLabel(l10n.gpxLabel)
                            .tint(CorbaseTheme.toggleTint(for: corbaseAccent))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(minHeight: 58)
                    }
                }
            }
        }
    }

    // MARK: - Morphing Export Button

    private var exportButton: some View {
        let mode: CorbaseButtonMode
        let buttonText: String

        switch store.phase {
        case let .running(_, progress):
            mode = .running(progress: progress, stepLabel: l10n.inProgressLabel)
            buttonText = l10n.inProgressLabel
        case .done:
            mode = .done
            buttonText = l10n.savedButton
        default:
            mode = .idle
            if !store.isCustomDateValid || (store.period == .allTime && store.earliestHealthDate == nil) {
                buttonText = l10n.exportButton
            } else if store.isSinceLastFresh {
                buttonText = "\(l10n.exportButton) (0 KB)"
            } else {
                buttonText = "\(l10n.exportButton) (~\(store.estimatedArchiveSizeLabel))"
            }
        }

        return CorbasePrimaryButton(
            title: buttonText,
            systemImage: "arrow.up.doc",
            isEnabled: store.canExport,
            mode: mode
        ) {
            exportTrigger += 1
            Task { await store.startExport(auto: false, force: true) }
        }
    }
}
