import CorbaseSyncCore
import Foundation

struct L10n: Sendable {
    let isRussian: Bool

    static func resolve(preference: LanguagePreference) -> L10n {
        switch preference {
        case .en:
            return L10n(isRussian: false)
        case .ru:
            return L10n(isRussian: true)
        case .system:
            if let bundleLang = Bundle.main.preferredLocalizations.first?.lowercased() {
                return L10n(isRussian: bundleLang.hasPrefix("ru"))
            }
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return L10n(isRussian: preferred.hasPrefix("ru"))
        }
    }

    var locale: Locale {
        Locale(identifier: isRussian ? "ru_RU" : "en_US")
    }

    // Common
    var appTitle: String { "Corbase Sync" }
    var skip: String { isRussian ? "Пропустить" : "Skip" }
    var next: String { isRussian ? "Далее" : "Continue" }
    var getStarted: String { isRussian ? "Начать" : "Get Started" }
    var back: String { isRussian ? "Назад" : "Back" }
    var cancel: String { isRussian ? "Отмена" : "Cancel" }
    var save: String { isRussian ? "Сохранить" : "Save" }
    var saveAndAllow: String { isRussian ? "Сохранить и разрешить" : "Save & Allow Access" }
    var all: String { isRussian ? "Все" : "All" }
    var reset: String { isRussian ? "Сбросить" : "Reset" }
    var done: String { isRussian ? "Готово" : "Done" }
    var share: String { isRussian ? "Поделиться" : "Share" }
    var retry: String { isRussian ? "Повторить" : "Run again" }

    // Onboarding Step 1
    var onb1Title: String { isRussian ? "Доступ к Apple Health" : "Apple Health Access" }
    var onb1Desc: String {
        isRussian
            ? "Выберите данные для локального экспорта на компьютер. Приложение не отправляет данные в интернет"
            : "Choose what to read for local export to your computer. The app never sends data to any server"
    }
    var onb1All: String { isRussian ? "Все данные Apple Health" : "All Health Data" }
    var onb1AllSub: String {
        isRussian
            ? "Сэмплы, сон, кольца, тренировки и GPS-маршруты"
            : "Samples, sleep, rings, workouts, and GPS routes"
    }
    var onb1Custom: String { isRussian ? "Выбрать категории вручную" : "Choose categories manually" }
    var onb1CustomSub: String {
        isRussian
            ? "Настроить список до системного диалога Apple"
            : "Customize before Apple's permission prompt"
    }
    var onb1Note: String {
        isRussian
            ? "Apple скрывает статус прав на чтение. Изменить доступ можно в любой момент: Здоровье → Приложения → Corbase Sync"
            : "Apple hides Read permission status. You can edit access anytime in Health → Apps → Corbase Sync"
    }

    // Onboarding Step 2
    var onb2Title: String { isRussian ? "Папка синхронизации" : "Sync Folder" }
    var onb2Desc: String {
        isRussian
            ? "Выберите, куда сохранять выгрузки для автоимпорта в Corbase"
            : "Choose where exports are saved for automatic Corbase sync"
    }
    var onb2ICloud: String { "iCloud Drive" }
    var onb2ICloudSub: String {
        isRussian
            ? "Автоматическая синхронизация с Corbase через iCloud Drive"
            : "Automatic sync with Corbase via iCloud Drive"
    }
    var storageCustomFolder: String { isRussian ? "Выбрать папку" : "Custom Folder" }
    var onb2CustomPlaceholderSub: String {
        isRussian
            ? "Любая папка на устройстве или в облаке"
            : "Save to any local or cloud folder"
    }
    var onb2CustomSub: String {
        isRussian
            ? "Выбранная вами папка для выгрузок"
            : "Your selected folder for exports"
    }
    var onb2Manual: String { isRussian ? "Меню «Поделиться»" : "Share Menu" }
    var onb2ManualSub: String {
        isRussian
            ? "AirDrop, Файлы или любой другой способ"
            : "AirDrop, Files, or any system share target"
    }
    var onb2ChooseOther: String {
        isRussian
            ? "Или выбрать другую папку в «Файлах»…"
            : "Or choose another folder in Files…"
    }

    // Onboarding Step 3
    var onb3Title: String { isRussian ? "Автовыгрузка" : "Auto-Export" }
    var onb3Desc: String {
        isRussian
            ? "Выберите, что должно происходить при открытии приложения"
            : "Choose what happens when you open the app"
    }
    var autoEnabledTitle: String { isRussian ? "Включена" : "Enabled" }
    var autoEnabledSubFolder: String {
        isRussian
            ? "Выгружает новые данные с прошлого экспорта в папку синхронизации"
            : "Exports new data since last sync to your sync folder"
    }
    var autoEnabledSubManual: String {
        isRussian
            ? "Выгружает новые данные с прошлого экспорта и открывает «Поделиться»"
            : "Exports new data since last sync and opens Share Sheet"
    }
    var autoDisabledTitle: String { isRussian ? "Выключена" : "Disabled" }
    var autoDisabledSub: String {
        isRussian
            ? "Без автовыгрузок, экспорт только по кнопке"
            : "No automatic exports, export only when you tap Export"
    }
    var shortcutTipTitle: String {
        isRussian ? "Быстрые команды" : "Shortcuts Automation"
    }
    var shortcutTipBody: String {
        isRussian
            ? "Привяжите действие Export Health Data to Corbase к выключению будильника для утренней выгрузки"
            : "Bind Export Health Data to Corbase to your morning alarm for hands-free syncing"
    }

    // Home
    var syncedPrefix: String { isRussian ? "Выгружено" : "Synced" }
    var statusFresh: String { isRussian ? "Всё актуально (<15 мин)" : "Up to date (<15 min)" }
    var statusSyncing: String { isRussian ? "Экспорт Apple Health…" : "Exporting Apple Health…" }
    var statusDestManual: String { isRussian ? "Поделиться" : "Share Menu" }
    var statusNoExportYet: String { isRussian ? "Экспортов ещё не было" : "No exports yet" }
    var statusNoExportSub: String {
        isRussian ? "Готово к первой выгрузке Apple Health" : "Ready for your first Apple Health export"
    }
    var statusReadySub: String {
        isRussian ? "Готово к следующей выгрузке" : "Ready for the next export"
    }
    var inProgressLabel: String { isRussian ? "Выполняется" : "In Progress" }
    var statusSavedTitle: String { isRussian ? "Сохранено" : "Saved" }
    func savedStatusSubtitle(destination: String) -> String {
        if destination == statusDestManual || destination == "Share Sheet" {
            return isRussian ? "Отправлено через «Поделиться»" : "Sent via Share Menu"
        }
        return isRussian
            ? "Сохранено в \(destination)"
            : "Saved to \(destination)"
    }
    var syncSteps: [String] {
        isRussian
            ? ["Сэмплы", "Сон", "Тренировки", "ZIP"]
            : ["Samples", "Sleep", "Workouts", "ZIP"]
    }
    var periodSection: String { isRussian ? "ПЕРИОД" : "RANGE" }
    var setupSection: String { isRussian ? "НАСТРОЙКИ ВЫГРУЗКИ" : "EXPORT SETUP" }
    var destinationRow: String { isRussian ? "Куда сохранить" : "Destination" }
    var destinationSheetTitle: String { isRussian ? "Куда сохранить" : "Export destination" }
    var dateRangeSection: String { isRussian ? "ДАТЫ" : "DATE RANGE" }
    var overlapShort: String { isRussian ? "−30м" : "−30m" }
    var daysShort: String { isRussian ? "дн." : "d" }
    var periodSinceLast: String { isRussian ? "С прошлого" : "Since last" }
    var period7d: String { isRussian ? "7 дней" : "7 days" }
    var period30d: String { isRussian ? "1 месяц" : "1 month" }
    var period90d: String { isRussian ? "3 месяца" : "3 months" }
    var periodAll: String { isRussian ? "Всё время" : "All time" }
    var periodCustom: String { isRussian ? "Выбрать даты" : "Pick dates" }
    var allTimeRangePlaceholder: String { isRussian ? "Все доступные данные" : "All available data" }
    var allTimeShort: String { isRussian ? "Всё" : "All" }
    var dateFrom: String { isRussian ? "С" : "From" }
    var dateTo: String { isRussian ? "По" : "To" }
    var errDateOrder: String {
        isRussian
            ? "Дата начала не может быть позже даты окончания"
            : "Start date cannot be after end date"
    }
    var errDateFuture: String {
        isRussian
            ? "Дата не может быть в будущем"
            : "Date cannot be in the future"
    }
    var metricsRow: String { isRussian ? "Метрики" : "Metrics" }
    var allCategories: String { isRussian ? "Все" : "All" }
    var exportButton: String { isRussian ? "Экспортировать" : "Export" }
    var savedButton: String { isRussian ? "Сохранено" : "Saved" }
    var packingButton: String { isRussian ? "Упаковка .zip…" : "Packing .zip…" }

    // Action Sheet & Toasts
    var sheetTitle: String { isRussian ? "Архив готов" : "Archive ready" }
    var sheetSave: String { isRussian ? "Сохранить в папку синхронизации" : "Save to sync folder" }
    var sheetShare: String {
        isRussian
            ? "Поделиться (AirDrop / Файлы)…"
            : "Share via AirDrop / Files…"
    }

    func archiveSummary(samples: Int, workouts: Int, size: String) -> String {
        let samplesText = formattedNumber(samples)
        if isRussian {
            return "\(samplesText) зап. · \(workouts) трен. · \(size)"
        }
        let workoutWord = workouts == 1 ? "workout" : "workouts"
        return "\(samplesText) samples · \(workouts) \(workoutWord) · \(size)"
    }
    var toastSaved: String {
        isRussian ? "Сохранено в папку синхронизации" : "Saved to sync folder"
    }
    var toastShared: String { isRussian ? "Отправлено через Share Sheet" : "Sent via Share Sheet" }
    var toastAuthUpdated: String {
        isRussian ? "Запрос прав Apple Health обновлён" : "HealthKit permissions prompt refreshed"
    }
    var toastFolderSaved: String {
        isRussian ? "Папка синхронизации сохранена" : "Sync folder linked"
    }
    var toastICloudConnected: String {
        isRussian ? "iCloud Drive подключён" : "iCloud Drive connected"
    }
    var toastICloudUnavailable: String {
        isRussian
            ? "Включите iCloud Drive в настройках iOS, чтобы использовать папку Corbase Sync."
            : "Enable iCloud Drive in iOS Settings to use the Corbase Sync folder."
    }
    var toastFolderUnlinked: String {
        isRussian ? "Выбрано меню «Поделиться»" : "Switched to Share Menu"
    }
    var toastHealthUnavailable: String {
        isRussian
            ? "Apple Health недоступен на этом устройстве"
            : "Apple Health is unavailable on this device"
    }
    var toastDeviceLocked: String {
        isRussian
            ? "Разблокируйте iPhone, чтобы прочитать данные Apple Health"
            : "Unlock your iPhone to read Apple Health data"
    }
    var toastFolderMissing: String {
        isRussian
            ? "Папка синхронизации не выбрана"
            : "No sync folder linked"
    }
    var toastFolderAccessLost: String {
        isRussian
            ? "Не удалось открыть папку синхронизации. Выберите её заново в настройках."
            : "Could not access the sync folder. Please pick it again in Settings."
    }

    // Metrics
    var metricsTitle: String { isRussian ? "Метрики" : "Metrics" }
    var searchPlaceholder: String { isRussian ? "Поиск метрики…" : "Search metric…" }
    var gpxLabel: String {
        isRussian ? "GPS-треки тренировок (GPX)" : "Workout GPS tracks (GPX)"
    }
    var gpxHintOn: String {
        isRussian
            ? "Карты и маршруты · включены в архив"
            : "Maps & routes · included in archive"
    }
    var gpxHintOff: String {
        isRussian
            ? "Увеличивает размер архива для > 30 дн."
            : "Increases archive size on > 30 days"
    }
    var gpxInlineSubOn: String {
        isRussian
            ? "Включены · увеличивают размер архива"
            : "Included · increases archive size"
    }
    var gpxInlineSubOff: String {
        isRussian
            ? "Выключены · архив меньше"
            : "Excluded · smaller archive"
    }
    var requestMissingPermsTitle: String {
        isRussian ? "Запросить доступ в HealthKit?" : "Request HealthKit access?"
    }
    var requestMissingPermsMsg: String {
        isRussian
            ? "Вы включили метрики, которые ранее не запрашивались. Открыть системный диалог разрешений Apple Health?"
            : "You enabled metrics that were not requested earlier. Open Apple Health's permission dialog?"
    }
    var requestNow: String { isRussian ? "Запросить" : "Request" }

    func selectedCountSummary(selected: Int, total: Int) -> String {
        isRussian ? "Выбрано \(selected) из \(total)" : "\(selected) of \(total) selected"
    }

    func categoryName(_ id: MetricCategoryID) -> String {
        switch id {
        case .heart: return isRussian ? "Сердце" : "Heart"
        case .sleep: return isRussian ? "Сон" : "Sleep"
        case .vitals: return isRussian ? "Витальные" : "Vitals"
        case .activity: return isRussian ? "Активность и тренировки" : "Activity & Workouts"
        case .biomech: return isRussian ? "Бег, вело и биомеханика" : "Running, Cycling & Gait"
        case .body: return isRussian ? "Тело, цикл и прочее" : "Body, Cycle & Other"
        }
    }

    // Settings
    var settingsTitle: String { isRussian ? "Настройки" : "Settings" }
    var secAuto: String { isRussian ? "АВТОЭКСПОРТ" : "AUTO-EXPORT" }
    var autoExportToggleTitle: String {
        isRussian ? "Автовыгрузка" : "Auto-Export"
    }
    var autoExportToggleFooter: String {
        isRussian
            ? "Автоматически выгружает данные с прошлого экспорта при запуске приложения."
            : "Automatically exports data since last sync whenever you open the app."
    }
    var secStorage: String { isRussian ? "КУДА СОХРАНЯТЬ" : "EXPORT DESTINATION" }
    var secAppearance: String { isRussian ? "ОФОРМЛЕНИЕ" : "APPEARANCE" }
    var accentColorTitle: String { isRussian ? "Акцентный цвет" : "Accent Color" }
    var matchAppIconTitle: String { isRussian ? "Менять иконку приложения" : "Match App Icon" }
    var matchAppIconSub: String {
        isRussian
            ? "Синхронизирует иконку на экране «Домой»"
            : "Syncs the Home Screen icon with your accent"
    }
    var secAutomation: String { isRussian ? "АВТОМАТИЗАЦИЯ" : "AUTOMATION" }
    var secData: String { isRussian ? "ДАННЫЕ И ПРАВА" : "DATA & PERMISSIONS" }
    var secHistory: String { isRussian ? "ИСТОРИЯ ЭКСПОРТОВ" : "EXPORT HISTORY" }
    var secAbout: String { isRussian ? "О ПРИЛОЖЕНИИ" : "ABOUT" }

    func accentName(_ theme: AccentTheme) -> String {
        switch theme {
        case .orange: return isRussian ? "Оранжевый" : "Orange"
        case .coral: return isRussian ? "Коралл" : "Coral"
        case .cobalt: return isRussian ? "Кобальт" : "Cobalt"
        case .emerald: return isRussian ? "Изумруд" : "Emerald"
        case .graphite: return isRussian ? "Графит" : "Graphite"
        }
    }

    var folderUseICloud: String { isRussian ? "Использовать iCloud Drive" : "Use iCloud Drive" }
    var folderChange: String { isRussian ? "Изменить папку" : "Change folder" }
    var folderClear: String { isRussian ? "Отправлять вручную" : "Use manual share" }
    var langTitle: String { isRussian ? "Язык" : "Language" }
    var langSystem: String { isRussian ? "Системный" : "System" }
    var displayTitle: String { isRussian ? "Тема" : "Display mode" }
    var displayAuto: String { isRussian ? "Авто" : "Auto" }
    var displayDark: String { isRussian ? "Тёмная" : "Dark" }
    var displayLight: String { isRussian ? "Светлая" : "Light" }
    var shortcutsTitle: String {
        isRussian ? "Команды (Shortcuts)" : "Shortcuts Automation"
    }
    var shortcutsRowSub: String {
        isRussian
            ? "Утренняя выгрузка по будильнику"
            : "Hands-free morning sync with alarm"
    }
    var shortcutsSheetTitle: String {
        isRussian ? "Автоматизация в Командах" : "Shortcuts Automation"
    }
    var shortcutsSheetDesc: String {
        isRussian
            ? "Запускайте тихую выгрузку без открытия приложения каждое утро"
            : "Trigger silent background exports every morning without opening the app"
    }
    var shortcutsStepList: [String] {
        isRussian
            ? [
                "Откройте приложение «Команды» → вкладка «Автоматизация»",
                "Выберите триггер «Будильник» (при выключении) или время 09:00",
                "Добавьте действие «Export Health Data to Corbase»",
            ]
            : [
                "Open the Shortcuts app → Automation tab",
                "Choose trigger: When alarm stops (or 09:00 daily)",
                "Add action: Export Health Data to Corbase",
            ]
    }
    var shortcutsOpen: String {
        isRussian ? "Открыть Команды" : "Open Shortcuts"
    }
    var reAuthButton: String {
        isRussian ? "Права Apple Health" : "Apple Health permissions"
    }
    var healthPermsAlreadyRequestedTitle: String {
        isRussian ? "Права уже запрашивались" : "Permissions already requested"
    }
    var healthPermsAlreadyRequestedMsg: String {
        isRussian
            ? "iOS показывает диалог Apple Health только один раз для каждой метрики. Изменить доступ можно в приложении «Здоровье» → Поделиться → Приложения → Corbase Sync"
            : "iOS only shows the Apple Health prompt once per metric. To change access, open Health → Sharing → Apps → Corbase Sync"
    }
    var openHealthApp: String {
        isRussian ? "Открыть «Здоровье»" : "Open Health"
    }
    var lastExportRowTitle: String {
        isRussian ? "Последняя выгрузка" : "Last export"
    }
    var lastExportNever: String {
        isRussian ? "Ещё не было" : "Never"
    }
    var historyRowTitle: String {
        isRussian ? "История экспортов" : "Export history"
    }
    var historyStatusSuccess: String {
        isRussian ? "Успешно" : "Success"
    }
    var historyStatusFailed: String {
        isRussian ? "Ошибка" : "Failed"
    }
    var historyEmpty: String {
        isRussian ? "История пока пуста" : "No exports recorded yet"
    }
    var privacyPolicy: String {
        isRussian ? "Политика конфиденциальности" : "Privacy Policy"
    }
    var rateApp: String { isRussian ? "Оценить в App Store" : "Rate on the App Store" }
    var websiteLabel: String { isRussian ? "Сайт corbase.app" : "corbase.app" }

    func aboutFooter(version: String) -> String {
        isRussian
            ? "Corbase Sync v\(version) · Только локальный экспорт. Не является медицинским прибором."
            : "Corbase Sync v\(version) · Local export only. Not a medical device."
    }

    var privacyURL: URL {
        URL(string: isRussian ? "https://corbase.app/ru/privacy/" : "https://corbase.app/privacy/")!
    }
    var websiteURL: URL {
        URL(string: "https://corbase.app")!
    }

    func periodLabel(_ period: ExportPeriod) -> String {
        switch period {
        case .sinceLast: return periodSinceLast
        case .sevenDays: return period7d
        case .thirtyDays: return period30d
        case .ninetyDays: return period90d
        case .allTime: return periodAll
        case .custom: return periodCustom
        }
    }

    func historyRangeLabel(for entry: ExportHistoryEntry) -> String {
        if let period = entry.period {
            return periodLabel(period)
        }
        if let parsed = ExportPeriod(rawValue: entry.rangeLabel) {
            return periodLabel(parsed)
        }
        switch entry.rangeLabel {
        case "Since last", "С прошлого":
            return periodSinceLast
        case "7 days", "7 дней":
            return period7d
        case "1 month", "1 месяц":
            return period30d
        case "3 months", "3 месяца":
            return period90d
        case "All time", "Всё время":
            return periodAll
        case "Pick dates", "Выбрать даты":
            return periodCustom
        default:
            return entry.rangeLabel
        }
    }

    func historyMeta(samples: Int, workouts: Int, destination: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = locale
        let samplesText = formatter.string(from: NSNumber(value: samples)) ?? "\(samples)"
        if isRussian {
            return "\(samplesText) зап. · \(workouts) трен. · \(destination)"
        }
        let workoutWord = workouts == 1 ? "workout" : "workouts"
        return "\(samplesText) samples · \(workouts) \(workoutWord) · \(destination)"
    }

    func formattedNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = locale
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    func validationError(_ error: DateRangeValidationError) -> String {
        switch error {
        case .startAfterEnd: return errDateOrder
        case .dateInFuture: return errDateFuture
        }
    }

    func todayLabel(for date: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        let timeStr = DateFormatterCache.shared.string(from: date, format: "HH:mm", localeIdentifier: locale.identifier)
        if cal.isDate(date, inSameDayAs: now) {
            return isRussian ? "Сегодня, \(timeStr)" : "Today, \(timeStr)"
        }
        if let yesterday = cal.date(byAdding: .day, value: -1, to: now),
           cal.isDate(date, inSameDayAs: yesterday) {
            return isRussian ? "Вчера, \(timeStr)" : "Yesterday, \(timeStr)"
        }
        return DateFormatterCache.shared.string(from: date, format: "d MMM, HH:mm", localeIdentifier: locale.identifier)
    }

    func shortDate(_ date: Date, includeYear: Bool = false) -> String {
        let format = includeYear ? "d MMM yyyy" : "d MMM"
        return DateFormatterCache.shared
            .string(from: date, format: format, localeIdentifier: locale.identifier)
            .replacingOccurrences(of: ".", with: "")
    }

    func pickerDate(_ date: Date) -> String {
        DateFormatterCache.shared
            .string(from: date, format: "dd MMM yyyy", localeIdentifier: locale.identifier)
            .replacingOccurrences(of: ".", with: "")
    }

    func shortDateTime(_ date: Date) -> String {
        DateFormatterCache.shared.string(from: date, format: "d MMM, HH:mm", localeIdentifier: locale.identifier)
    }
}

private final class DateFormatterCache: @unchecked Sendable {
    static let shared = DateFormatterCache()

    private let lock = NSLock()
    private var formatters: [String: DateFormatter] = [:]

    func string(from date: Date, format: String, localeIdentifier: String) -> String {
        let key = "\(localeIdentifier)|\(format)"
        lock.lock()
        defer { lock.unlock() }
        let formatter: DateFormatter
        if let existing = formatters[key] {
            formatter = existing
        } else {
            let created = DateFormatter()
            created.locale = Locale(identifier: localeIdentifier)
            created.dateFormat = format
            formatters[key] = created
            formatter = created
        }
        return formatter.string(from: date)
    }
}
