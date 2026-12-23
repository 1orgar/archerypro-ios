import Foundation

/// Centralized localization utility for the Archery Ecosystem (iOS & watchOS).
public enum L10n {
    public static var isEnglish: Bool {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
        if preferred.hasPrefix("en") { return true }
        if preferred.hasPrefix("ru") { return false }
        let currentCode = Locale.current.language.languageCode?.identifier.lowercased() ?? "ru"
        return currentCode.hasPrefix("en")
    }
    
    public static func tr(_ ru: String, _ en: String) -> String {
        return isEnglish ? en : ru
    }
    
    // MARK: - Common Navigation & Actions
    public static var diary: String { tr("Дневник", "Diary") }
    public static var analytics: String { tr("Аналитика", "Analytics") }
    public static var inventory: String { tr("Инвентарь", "Equipment") }
    public static var locations: String { tr("Локации", "Locations") }
    public static var settings: String { tr("Настройки", "Settings") }
    
    public static var startWorkout: String { tr("Начать тренировку", "Start Workout") }
    public static var quickStart: String { tr("Быстрый старт", "Quick Start") }
    public static var repeatLastWorkout: String { tr("Повторить прошлую", "Repeat Last") }
    public static var finishWorkout: String { tr("Завершить", "Finish") }
    public static var finishSession: String { tr("Завершить тренировку", "Finish Workout") }
    public static var unlockForEditing: String { tr("Разблокировать для правки", "Unlock to Edit") }
    public static var save: String { tr("Сохранить", "Save") }
    public static var done: String { tr("Готово", "Done") }
    public static var edit: String { tr("Изменить", "Edit") }
    public static var add: String { tr("Добавить", "Add") }
    public static var all: String { tr("Все", "All") }
    public static var cancel: String { tr("Отмена", "Cancel") }
    public static var delete: String { tr("Удалить", "Delete") }
    public static var rename: String { tr("Переименовать", "Rename") }
    public static var reset: String { tr("Сброс", "Reset") }
    public static var completeEnd: String { tr("Завершить серию", "Complete End") }
    public static var deleteArrow: String { tr("Удалить стрелу", "Delete Arrow") }
    public static var newWorkout: String { tr("Новая тренировка", "New Workout") }
    public static var activeWorkouts: String { tr("Активные тренировки", "Active Workouts") }
    public static var workoutHistory: String { tr("История тренировок", "Workout History") }
    public static var noWorkouts: String { tr("Нет тренировок", "No workouts yet") }
    public static var active: String { tr("Активна", "Active") }
    public static var completed: String { tr("Завершена", "Completed") }
    public static var resume: String { tr("Продолжить", "Resume") }
    public static var pause: String { tr("Пауза", "Pause") }
    
    // MARK: - Archive & Offline Backup
    public static var archive: String { tr("Архив", "Archive") }
    public static var workoutArchive: String { tr("Архив тренировок", "Workout Archive") }
    public static var moveToArchive: String { tr("В архив", "Move to Archive") }
    public static var restoreFromArchive: String { tr("Восстановить", "Restore") }
    public static var unarchive: String { tr("Восстановить из архива", "Restore to History") }
    public static var noArchivedWorkouts: String { tr("В архиве нет тренировок", "No archived workouts") }
    public static var archived: String { tr("В архиве", "Archived") }
    public static var exportBackup: String { tr("Экспорт резервной копии", "Export Full Backup") }
    public static var importBackup: String { tr("Восстановить из копии", "Restore Backup") }
    public static var exportPdfScorecard: String { tr("Протокол WA (PDF)", "WA Scorecard (PDF)") }
    public static var exportCsv: String { tr("Экспорт таблицы (CSV)", "Export CSV") }
    
    // MARK: - Constraints & Protection Alerts
    public static var selectRequiredItemsPrompt: String { tr("Выберите инвентарь или нажмите «Автопрофиль» для старта в 1 касание.", "Select equipment or tap Auto-Setup for 1-tap quick start.") }
    public static var equipmentRequired: String { tr("Требуется инвентарь и локация", "Equipment & Location Required") }
    public static var cannotDeleteActiveEquipmentTitle: String { tr("Невозможно удалить инвентарь", "Cannot Delete Equipment") }
    public static var cannotDeleteActiveEquipmentMsg: String { tr("Этот предмет используется в активной (не завершенной) тренировке. Завершите тренировку перед удалением.", "This equipment is currently used in an active workout. Finish or cancel the workout first.") }
    public static var cannotDeleteActiveLocationTitle: String { tr("Невозможно удалить локацию", "Cannot Delete Location") }
    public static var cannotDeleteActiveLocationMsg: String { tr("Эта локация привязана к активной (не завершенной) тренировке. Завершите тренировку перед удалением.", "This location is currently linked to an active workout. Finish or cancel the workout first.") }
    
    // MARK: - Sharing
    public static var shareWorkout: String { tr("Поделиться тренировкой", "Share Workout") }
    public static var shareCard: String { tr("Карточка тренировки", "Workout Card") }
    public static var share: String { tr("Поделиться", "Share") }
    public static var saveImage: String { tr("Сохранить фото", "Save Image") }
    public static var imageSaved: String { tr("Сохранено в Фото", "Saved to Photos") }
    public static var photoAccessDenied: String { tr("Нет доступа к Фотопленке. Разрешите доступ в Настройках.", "Photo Library access denied. Enable it in Settings.") }
    public static var format: String { tr("Формат", "Format") }
    public static var squareRatio: String { tr("1:1 Квадрат", "1:1 Square") }
    public static var postRatio: String { tr("4:5 Пост", "4:5 Post") }
    public static var vertical16_9Ratio: String { tr("16:9 Вертикальный", "16:9 Vertical") }
    public static var landscapeRatio: String { tr("16:9 Горизонтальный", "16:9 Landscape") }
    public static var storyRatio: String { tr("9:16 История", "9:16 Story") }
    
    // MARK: - Parameters & FITA Rounds
    public static var bow: String { tr("Лук", "Bow") }
    public static var arrows: String { tr("Стрелы", "Arrows") }
    public static var location: String { tr("Локация", "Location") }
    public static var distance: String { tr("Дистанция", "Distance") }
    public static var targetFace: String { tr("Мишень", "Target Face") }
    public static var arrowsPerEnd: String { tr("Стрел в серии", "Arrows per End") }
    public static var division: String { tr("Дивизион", "Division") }
    public static var spot: String { tr("Спот", "Spot") }
    public static var roundFormat: String { tr("Упражнение WA / FITA", "WA / FITA Round") }
    public static var lineTimer: String { tr("Таймер рубежа WA", "WA Line Timer") }
    public static var matchPlaySimulator: String { tr("Спарринг-тренажер", "Match Play Duel") }
    
    // MARK: - Scoring & Metrics
    public static var end: String { tr("Серия", "End") }
    public static var arrow: String { tr("Стрела", "Arrow") }
    public static var arrowShaftNumber: String { tr("Номер стрелы", "Shaft #") }
    public static var shots: String { tr("Выстрелов", "Shots") }
    public static var score: String { tr("Очки", "Score") }
    public static var points: String { tr("оч.", "pts") }
    public static var total: String { tr("Сумма", "Total") }
    public static var average: String { tr("Среднее", "Average") }
    public static var grouping: String { tr("Кучность", "Grouping") }
    public static var centerOfImpact: String { tr("СТП", "Center of Impact") }
    public static var tens: String { tr("Десяток (10)", "Tens (10)") }
    public static var xs: String { tr("Иксов (X)", "Xs (X)") }
    public static var stability: String { tr("Стабильность", "Stability") }
    public static var aimTrace: String { tr("Трек мушки", "Aim Trace") }
    public static var bowCant: String { tr("Завал лука", "Bow Cant") }
    
    // MARK: - Watch Specific
    public static var autoDetectOn: String { tr("Автоподсчет: ВКЛ", "Auto-detect: ON") }
    public static var autoDetectOff: String { tr("Автоподсчет: ВЫКЛ", "Auto-detect: OFF") }
    public static var counter: String { tr("Счетчик", "Counter") }
    public static var workout: String { tr("Тренировка", "Workout") }
    public static var calibration: String { tr("Калибровка", "Calibration") }
    public static var modeDiaryScores: String { tr("Режим: Дневник и Очки", "Mode: Diary & Scores") }
    public static var modeShotCounter: String { tr("Режим: Счетчик выстрелов", "Mode: Shot Counter") }
    public static var scoringInputMode: String { tr("Режим ввода очков", "Scoring Input Mode") }
    public static var scoringModeButtons: String { tr("Кнопки очков", "Keypad Buttons") }
    public static var scoringModeVisualTarget: String { tr("Мишень с лупой", "Target with Magnifier") }
    public static var dragToAimPrompt: String { tr("Ведите палец для наведения с лупой", "Drag finger to aim with magnifier") }
    public static var nextShot: String { tr("Следующий выстрел", "Next Shot") }
    public static var finishRecording: String { tr("Завершить запись", "Finish Recording") }
    public static var save1_0sProfile: String { tr("Сохранить диапазон 1.0с", "Save 1.0s Profile") }
    public static var calibrated: String { tr("Калиброван", "Calibrated") }
    public static var baseProfile: String { tr("Базовый профиль", "Base Profile") }
    public static var threshold: String { tr("Порог", "Threshold") }
    public static var resetCounterPrompt: String { tr("Сбросить счетчик выстрелов?", "Reset shot counter?") }
    public static var resetToZero: String { tr("Сбросить в 0", "Reset to 0") }
    public static var breathingPacer: String { tr("Дыхание", "Breathing") }
    
    // MARK: - Photos & Sharing
    public static var addPhoto: String { tr("Добавить фото", "Add Photo") }
    public static var takePhoto: String { tr("Сделать снимок (Камера)", "Take Photo (Camera)") }
    public static var chooseFromLibrary: String { tr("Выбрать из галереи", "Choose from Gallery") }
    public static var photos: String { tr("Фотографии", "Photos") }
    public static var attachedPhotos: String { tr("Фотографии тренировки", "Workout Photos") }
    public static var targetCard: String { tr("Мишень", "Target") }
    public static var photoCard: String { tr("Фото", "Photo") }
    public static var maxPhotosReached: String { tr("Максимум 3 фото", "Maximum 3 photos") }
    public static var deletePhoto: String { tr("Удалить фото", "Delete photo") }
    public static var detectArrowsFromPhoto: String { tr("Распознать пробоины (CV)", "Detect Hits from Photo (CV)") }
}
