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
    var all: String { isRussian ? "Все" : "All" }
    var reset: String { isRussian ? "Сбросить" : "Reset" }
    var done: String { isRussian ? "Готово" : "Done" }
    var share: String { isRussian ? "Поделиться" : "Share" }
    var retry: String { isRussian ? "Повторить" : "Run again" }

    // Onboarding
    var onb1Title: String { isRussian ? "Доступ к Apple Health" : "Apple Health Access" }
    var onb1Desc: String {
        isRussian
            ? "Выберите, какие данные читать для локального экспорта на компьютер. Приложение ничего не отправляет в интернет."
            : "Choose what to read for local export to your computer. The app never sends data to any server."
    }
    var onb1All: String { isRussian ? "Выбрать всё для Corbase" : "Select all for Corbase" }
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
            ? "Apple намеренно скрывает статус прав на чтение (Read). Доступ можно изменить в любой момент в «Здоровье -> Приложения -> Corbase Sync»."
            : "Apple intentionally hides Read permission status. You can edit access anytime in Health -> Apps -> Corbase Sync."
    }

    var onb2Title: String { isRussian ? "Папка синхронизации" : "Sync Folder" }
    var onb2Desc: String {
        isRussian
            ? "Выберите папку в «Файлах» - iCloud Drive, Syncthing или Nextcloud. Архив сохраняется атомарно."
            : "Pick a folder in Files - iCloud Drive, Syncthing, or Nextcloud. Archives are written atomically."
    }
    var onb2Icloud: String { "iCloud Drive / Corbase / Sync Data" }
    var onb2IcloudSub: String {
        isRussian
            ? "Рекомендуется для автоматического импорта"
            : "Recommended for automatic desktop import"
    }
    var onb2Manual: String { isRussian ? "Пропустить - отправлять вручную" : "Skip - share manually" }
    var onb2ManualSub: String {
        isRussian
            ? "AirDrop, LocalSend или Taildrop через Share Sheet"
            : "AirDrop, LocalSend, or Taildrop via Share Sheet"
    }

    var onb3Title: String { isRussian ? "Автовыгрузка при открытии" : "Auto-Export on Launch" }
    var onb3Desc: String {
        isRussian
            ? "При запуске приложение возьмёт период с прошлого экспорта (с перекрытием -1 день ради ночного сна и HRV)."
            : "On open, exports since your last sync (with a -1 day overlap so overnight sleep and HRV are never missed)."
    }
    var autoOff: String { isRussian ? "Выкл (только вручную)" : "Off (manual only)" }
    var autoSave: String { isRussian ? "Сохранять сразу в папку синка" : "Save directly to sync folder" }
    var autoAsk: String { isRussian ? "Спрашивать (открывать «Поделиться»)" : "Ask every time (open Share Sheet)" }
    var shortcutTipTitle: String {
        isRussian ? "Совет · Быстрые команды (Shortcuts)" : "Tip · Apple Shortcuts"
    }
    var shortcutTipBody: String {
        isRussian
            ? "Привяжите действие Export Health Data to Corbase к выключению утреннего будильника для почти полной автоматизации."
            : "Bind Export Health Data to Corbase to your morning alarm for nearly hands-free syncing."
    }

    // Home
    var statusFresh: String { isRussian ? "Всё актуально (<15 мин)" : "Up to date (<15 min)" }
    var statusSyncing: String { isRussian ? "Экспорт Apple Health..." : "Exporting Apple Health..." }
    var statusDestManual: String { isRussian ? "Ручная отправка" : "Manual share" }
    var statusNoExportYet: String { isRussian ? "Экспортов ещё не было" : "No exports yet" }
    var syncSteps: [String] {
        isRussian
            ? ["Сэмплы", "Сон", "Тренировки", "ZIP"]
            : ["Samples", "Sleep", "Workouts", "ZIP"]
    }
    var periodSection: String { isRussian ? "ПЕРИОД" : "RANGE" }
    var overlapShort: String { isRussian ? "-1д" : "-1d" }
    var daysShort: String { isRussian ? "дн." : "d" }
    var periodSinceLast: String { isRussian ? "С прошлого" : "Since last" }
    var period7d: String { isRussian ? "7 дней" : "7 days" }
    var period30d: String { isRussian ? "1 месяц" : "1 month" }
    var periodCustom: String { isRussian ? "Выбрать даты" : "Pick dates" }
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
    var allCategories: String { isRussian ? "Все категории" : "All categories" }
    var exportButton: String { isRussian ? "Экспортировать" : "Export" }
    var packingButton: String { isRussian ? "Упаковка .zip..." : "Packing .zip..." }

    // Action Sheet & Toasts
    var sheetTitle: String { isRussian ? "Архив готов" : "Archive ready" }
    var sheetSave: String { isRussian ? "Сохранить в папку синка" : "Save to sync folder" }
    var sheetShare: String {
        isRussian
            ? "Поделиться (AirDrop / LocalSend / Файлы)..."
            : "Share (AirDrop / LocalSend / Files)..."
    }
    var toastSaved: String {
        isRussian ? "Сохранено атомарно в папку синка" : "Saved atomically to sync folder"
    }
    var toastShared: String { isRussian ? "Отправлено через Share Sheet" : "Sent via Share Sheet" }
    var toastAuthUpdated: String {
        isRussian ? "Запрос прав Apple Health обновлён" : "HealthKit permissions prompt refreshed"
    }
    var toastFolderSaved: String {
        isRussian ? "Папка синхронизации сохранена" : "Sync folder linked"
    }
    var toastFolderUnlinked: String {
        isRussian ? "Папка отвязана" : "Sync folder unlinked"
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
            ? "Не удалось открыть папку синка. Выберите её заново в настройках."
            : "Could not access the sync folder. Please pick it again in Settings."
    }

    // Metrics
    var metricsTitle: String { isRussian ? "Метрики" : "Metrics" }
    var searchPlaceholder: String { isRussian ? "Поиск метрики..." : "Search metric..." }
    var gpxLabel: String {
        isRussian ? "GPS-треки тренировок (GPX)" : "Workout GPS tracks (GPX)"
    }
    var gpxHintOn: String {
        isRussian
            ? "Из Apple Health · для карт и рельефа (v1.3+)"
            : "From Apple Health · maps & GAP (v1.3+)"
    }
    var gpxHintOff: String {
        isRussian
            ? "Авто-выкл. для > 30 дней (экономит размер)"
            : "Auto-off for > 30 days (keeps archive compact)"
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
    var secStorage: String { isRussian ? "ХРАНИЛИЩЕ" : "STORAGE" }
    var secAppearance: String { isRussian ? "ИНТЕРФЕЙС" : "APPEARANCE" }
    var secAutomation: String { isRussian ? "АВТОМАТИЗАЦИЯ (СОВЕТ)" : "AUTOMATION (TIP)" }
    var secData: String { isRussian ? "ДАННЫЕ И ПРАВА" : "DATA & PERMISSIONS" }
    var secHistory: String { isRussian ? "ИСТОРИЯ ЭКСПОРТОВ" : "EXPORT HISTORY" }
    var secAbout: String { isRussian ? "О ПРИЛОЖЕНИИ" : "ABOUT" }

    var folderChange: String { isRussian ? "Изменить" : "Change" }
    var folderChoose: String { isRussian ? "Выбрать папку" : "Choose folder" }
    var folderClear: String { isRussian ? "Отвязать" : "Unlink" }
    var langTitle: String { isRussian ? "Язык" : "Language" }
    var langSystem: String { isRussian ? "Системный" : "System" }
    var displayTitle: String { isRussian ? "Оформление" : "Display mode" }
    var displayAuto: String { isRussian ? "Авто" : "Auto" }
    var displayDark: String { isRussian ? "Тёмная" : "Dark" }
    var displayLight: String { isRussian ? "Светлая" : "Light" }
    var shortcutsTitle: String {
        isRussian ? "Быстрые команды (Apple Shortcuts)" : "Apple Shortcuts"
    }
    var shortcutsSteps: String {
        isRussian
            ? "1. Откройте «Быстрые команды» -> Автоматизация\n2. Триггер: «Выключение будильника» (или 09:00)\n3. Действие: Export Health Data to Corbase"
            : "1. Open Shortcuts -> Automation\n2. Trigger: When alarm stops (or 09:00)\n3. Action: Export Health Data to Corbase"
    }
    var shortcutsOpen: String {
        isRussian ? "Открыть Быстрые команды" : "Open Shortcuts"
    }
    var reAuthButton: String {
        isRussian ? "Запросить все права повторно" : "Request all permissions again"
    }
    var historyEmpty: String {
        isRussian ? "История пока пуста" : "No exports recorded yet"
    }
    var privacyPolicy: String { "Privacy Policy" }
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
        case .custom: return periodCustom
        }
    }

    func validationError(_ error: DateRangeValidationError) -> String {
        switch error {
        case .startAfterEnd: return errDateOrder
        case .dateInFuture: return errDateFuture
        }
    }

    func todayLabel(for date: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        let timeFmt = DateFormatter()
        timeFmt.locale = locale
        timeFmt.dateFormat = "HH:mm"
        let timeStr = timeFmt.string(from: date)
        if cal.isDate(date, inSameDayAs: now) {
            return isRussian ? "Сегодня, \(timeStr)" : "Today, \(timeStr)"
        }
        if let yesterday = cal.date(byAdding: .day, value: -1, to: now),
           cal.isDate(date, inSameDayAs: yesterday) {
            return isRussian ? "Вчера, \(timeStr)" : "Yesterday, \(timeStr)"
        }
        let dateFmt = DateFormatter()
        dateFmt.locale = locale
        dateFmt.dateFormat = "d MMM, HH:mm"
        return dateFmt.string(from: date)
    }

    func shortDate(_ date: Date, includeYear: Bool = false) -> String {
        let fmt = DateFormatter()
        fmt.locale = locale
        fmt.dateFormat = includeYear ? "d MMM yyyy" : "d MMM"
        return fmt.string(from: date)
    }

    func shortDateTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = locale
        fmt.dateFormat = "d MMM, HH:mm"
        return fmt.string(from: date)
    }
}
