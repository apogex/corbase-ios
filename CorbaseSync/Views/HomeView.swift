import CorbaseSyncCore
import SwiftUI

struct HomeView: View {
    @Bindable var store: AppStore
    let isSplitSidebar: Bool

    private var l10n: L10n { store.l10n }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                statusStrip
                periodCard
                metricsRow
            }
            .frame(maxWidth: CorbaseTheme.maxReadableWidth, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .background(CorbaseTheme.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                exportButton
                    .frame(maxWidth: CorbaseTheme.maxReadableWidth)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity)
            .background(CorbaseTheme.canvas.opacity(0.95))
        }
        .navigationTitle(l10n.appTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(CorbaseTheme.accent)
                        .frame(width: 26, height: 26)
                        .overlay(
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(CorbaseTheme.accentForeground)
                        )
                    Text(l10n.appTitle)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.textPrimary)
                }
            }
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
    }

    @ViewBuilder
    private var statusStrip: some View {
        switch store.phase {
        case let .running(stepIndex, progress):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(l10n.statusSyncing)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.accent)
                    Spacer()
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textSecondary)
                }
                ProgressView(value: progress, total: 1.0)
                    .tint(CorbaseTheme.accent)
                HStack {
                    ForEach(Array(l10n.syncSteps.enumerated()), id: \.offset) { idx, label in
                        Text(label)
                            .font(.caption2.weight(idx <= stepIndex ? .semibold : .regular))
                            .foregroundStyle(idx <= stepIndex ? CorbaseTheme.textPrimary : CorbaseTheme.textMuted)
                        if idx < l10n.syncSteps.count - 1 {
                            Spacer()
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(CorbaseTheme.accent, lineWidth: 1)
            )

        case .fresh:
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
                .foregroundStyle(CorbaseTheme.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(CorbaseTheme.success.opacity(0.6), lineWidth: 1)
            )

        case let .done(sizeBytes, fileURL):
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
            .padding(.vertical, 11)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 1)
            )

        case let .failed(message):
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
            .padding(.vertical, 11)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(CorbaseTheme.error.opacity(0.6), lineWidth: 1)
            )

        case .idle:
            let destShort = store.hasSyncFolder ? (shortDestinationLabel) : l10n.statusDestManual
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
            .padding(.vertical, 11)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 1)
            )
        }
    }

    private var shortDestinationLabel: String {
        guard let name = store.syncFolderDisplayName else { return l10n.statusDestManual }
        if name.hasPrefix("iCloud Drive") {
            return "iCloud Drive"
        }
        return name
    }

    private var periodCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(l10n.periodSection)
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(CorbaseTheme.textMuted)
                .padding(.horizontal, 4)

            VStack(spacing: 14) {
                Button {
                    store.setPeriod(.custom)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        switch store.resolvedWindowResult {
                        case let .success(window):
                            Text(rangeDisplayText(window))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textPrimary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 4)
                            Text(window.isOverlap ? l10n.overlapShort : "\(window.daysCount) \(l10n.daysShort)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(CorbaseTheme.textMuted)
                        case let .failure(error):
                            Text(l10n.validationError(error))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CorbaseTheme.error)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)

                Divider()
                    .overlay(CorbaseTheme.border)

                // Symmetric 2 x 2 period grid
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
                    periodButton(.custom, systemImage: "calendar")
                }

                if store.period == .custom {
                    customDatePickers
                }
            }
            .padding(16)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusCard, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 1)
            )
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
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(active ? CorbaseTheme.accentForeground : CorbaseTheme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .background(
                active ? CorbaseTheme.accent : CorbaseTheme.canvas,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusPanel, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private var customDatePickers: some View {
        let now = Date()
        let isInvalid = !store.isCustomDateValid
        let maxStart = min(store.customEndDate, now)
        let minEnd = min(store.customStartDate, now)

        return VStack(alignment: .leading, spacing: 8) {
            Divider().overlay(CorbaseTheme.border)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.dateFrom)
                        .font(.caption)
                        .foregroundStyle(CorbaseTheme.textSecondary)
                    DatePicker(
                        l10n.dateFrom,
                        selection: Binding(
                            get: { store.customStartDate },
                            set: { store.updateCustomDates(start: $0, end: store.customEndDate) }
                        ),
                        in: ...maxStart,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                            .strokeBorder(isInvalid ? CorbaseTheme.error : CorbaseTheme.border, lineWidth: 1)
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.dateTo)
                        .font(.caption)
                        .foregroundStyle(CorbaseTheme.textSecondary)
                    DatePicker(
                        l10n.dateTo,
                        selection: Binding(
                            get: { store.customEndDate },
                            set: { store.updateCustomDates(start: store.customStartDate, end: $0) }
                        ),
                        in: minEnd...now,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: CorbaseTheme.radiusControl, style: .continuous)
                            .strokeBorder(isInvalid ? CorbaseTheme.error : CorbaseTheme.border, lineWidth: 1)
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if case let .failure(error) = store.resolvedWindowResult {
                Text(l10n.validationError(error))
                    .font(.caption)
                    .foregroundStyle(CorbaseTheme.error)
            }
        }
    }

    private func rangeDisplayText(_ window: ResolvedExportWindow) -> String {
        switch store.period {
        case .sinceLast:
            return "\(l10n.shortDateTime(window.start)) -> \(l10n.shortDateTime(window.end))"
        case .sevenDays, .thirtyDays:
            return "\(l10n.shortDate(window.start)) -> \(l10n.shortDate(window.end, includeYear: true))"
        case .custom:
            return "\(l10n.shortDate(window.start, includeYear: true)) -> \(l10n.shortDate(window.end, includeYear: true))"
        }
    }

    private var metricsRow: some View {
        let allSelected = store.selectedMetricIDs.count == MetricCatalog.totalCount
        let gpxSuffix = store.includeGPX ? " + GPX" : ""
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
            HStack {
                Text(l10n.metricsRow)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(CorbaseTheme.textPrimary)
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Text(summary)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(CorbaseTheme.textSecondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CorbaseTheme.textMuted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(CorbaseTheme.card, in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CorbaseTheme.radiusCard, style: .continuous)
                    .strokeBorder(CorbaseTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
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
        } else if !store.isCustomDateValid {
            buttonText = l10n.exportButton
        } else {
            buttonText = "\(l10n.exportButton) (~\(store.estimatedArchiveSizeLabel))"
        }

        return Button {
            Task { await store.startExport(auto: false, force: true) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.up.doc")
                    .font(.subheadline.weight(.semibold))
                Text(buttonText)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            }
            .foregroundStyle(CorbaseTheme.accentForeground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                CorbaseTheme.accent,
                in: RoundedRectangle(cornerRadius: CorbaseTheme.radiusCard, style: .continuous)
            )
            .opacity(store.canExport ? 1.0 : 0.5)
        }
        .disabled(!store.canExport)
    }
}
