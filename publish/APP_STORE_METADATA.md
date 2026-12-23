# ArcheryPro (iOS, iPadOS & watchOS) — App Store Connect Metadata (`v1.1.0`)

## 1. General Information & Technical Summary
- **Bundle ID (iOS / iPadOS App)**: `org.ksholokhov.ArcheryPro`
- **Bundle ID (Apple Watch App)**: `org.ksholokhov.ArcheryPro.watchkitapp`
- **Version / Build**: `1.1.0` (`5`)
- **Development Team**: `886CSW93R8`
- **Supported Languages**: Russian (`ru`), English (`en-US`)
- **Minimum OS**: `iOS 17.0` / `iPadOS 17.0` / `watchOS 10.0`
- **Supported Devices**: iPhone, iPad, Apple Watch
- **Primary Category**: Sports (*Спорт*)
- **Secondary Category**: Health & Fitness (*Здоровье и фитнес*)
- **Age Rating**: `4+` (No objectionable content)
- **Export Compliance (`ITSAppUsesNonExemptEncryption`)**: **No** (`false` in both `ArcheryPro/Info.plist` & `ArcheryWatch/Info.plist`)
- **App Privacy (App Store Connect)**: **Data Not Collected** (`PrivacyInfo.xcprivacy` bundled in both targets: `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, `NSPrivacyAccessedAPICategoryUserDefaults` = `CA92.1`, `NSPrivacyAccessedAPICategoryFileTimestamp` = `C617.1`)

### URLs Configured in App Store Connect
- **Marketing URL**: `https://1orgar.github.io/archerypro/`
- **Privacy Policy URL (RU)**: `https://1orgar.github.io/archerypro/ru/privacy/`
- **Privacy Policy URL (EN)**: `https://1orgar.github.io/archerypro/en/privacy/`
- **Support URL (RU)**: `https://1orgar.github.io/archerypro/ru/support/`
- **Support URL (EN)**: `https://1orgar.github.io/archerypro/en/support/`
- **Source Code Repository**: `https://github.com/1orgar/archerypro-ios`

---

## 2. Русская локализация (`ru`)

### Название *(27 / 30 символов)*
```text
ArcheryPro: Дневник Лучника
```

### Подзаголовок *(29 / 30 символов)*
```text
Мишени WA, СТП и Биомеханика
```

### Рекламный текст / Promotional Text *(166 / 170 символов)*
```text
Раунды WA, FITA 1440 и Vegas 300, авторасчет разрядов ЕВСК, 200 Гц трек мушки на Apple Watch, светофор рубежа со свистками, парабола прицела 10–90м и печатный A4 PDF.
```

### Ключевые слова / Keywords *(99 / 100 символов)*
```text
стрельба из лука,лучник,мишень,world archery,блочный лук,тир,стп,кучность,очки,прицел,спарринг,евск
```

### Что нового в этой версии — `1.1.0` *(2 190 / 4 000 символов)*
```text
Большое обновление ArcheryPro 1.1 — официальные раунды World Archery, 200 Гц биомеханика на Apple Watch, светофор рубежа и параболическая баллистика прицела:

• Официальные раунды WA, FITA и нормативы ЕВСК: добавлены многодистанционные раунды WA 720 (70м/60м/50м/Barebow), FITA 1440 (90/70/50/30м и 70/60/50/30м), WA 18м, WA 25м (мишень 60 см и тройник), Combined Indoor 120, Vegas 300 и полевой раунд WA Field. Автоматический расчет выполненного спортивного разряда ЕВСК (от III разряда до МСМК) и значков WA Target Award.
• Светофор рубежа со свистками и тренажер спаррингов: полноэкранный стрелковый таймер World Archery (10 с подготовка, 120/240/20/30 с, линии AB/CD и синтез судейских свистков), а также режим «Ghost Duel» — олимпийские спарринги по сетовой системе и перестрелки Shoot-off до миллиметров.
• 200 Гц SCATT-биомеханика на Apple Watch: высокочастотный захват CoreMotion (200 Гц на Series 8 / Ultra и новее), виртуальный трек мушки в угловых минутах (MOA) за 1.2 с до выпуска, диагностика срыва и подсада упора, контроль завала лука (°), фильтр шагов при походе к щиту, ввод очков колесиком Digital Crown и жестом Double Tap, а также дыхательный метроном 0.1 Гц.
• Apple Health и готовность ЦНС: индекс готовности к стрельбе по вариабельности пульса (ВСР / HRV) и пульсу покоя, замер кардио-децелерации перед выпуском, физический расчет калорий с учетом фунтажа лука и автоматическое восстановление тренировки на часах.
• Улучшенная лупа 2.8x, CV по фото и парабола прицела: анти-клип лупа с реальным диаметром древка и соседними пробоинами, перетаскивание стрел, тепловая карта (Heatmap), распознавание пробоин по фото мишени (CV), нумерация стрел #1..#12 с поиском «отрывных» древок, расчет FOC % и кинетической энергии, баллистическая лента прицела 10–90 м и таблица перехватов Barebow.
• 100% офлайн-надежность и экспорт: полный JSON-бэкап и восстановление всей базы тренировок, экспорт CSV, команды Siri и генерация официальной печатной карточки World Archery (A4 PDF) с подписями спортсмена и судьи.
```

### Описание *(2 720 / 4 000 символов)*
```text
ArcheryPro — профессиональный дневник лучника, баллистический калькулятор и система 200 Гц биомеханики на Apple Watch по стандартам World Archery (WA / FITA).

Создано для спортсменов любого уровня: от первых шагов в тире до выполнения нормативов КМС, МС и МСМК.

ВЕКТОРНЫЕ МИШЕНИ И ОПТИЧЕСКАЯ ЛУПА 2.8X
• Официальные мишени World Archery: WA 122 см, WA 80 см (5, 6 и 10 зон), WA 60 см (полная и тройник 25м), WA 40 см (тройник вертикальный, треугольник Vegas, одиночная) и полевая мишень WA Field.
• Анти-клип лупа 2.8x показывает реальное сечение вашего древка и соседние стрелы без перекрытия центра мишени пальцем, поддерживает перетаскивание пробоин, Pinch-to-Zoom, тепловую карту (KDE Heatmap) и контрастный режим для яркого солнца.
• Распознавание пробоин по фотографии мишени (Computer Vision) с интерактивной проверкой перед сохранением серии.
• Полная поддержка дивизионов Recurve, Compound (Inner-10 в зале и Vegas 300), Barebow и Longbow, учет спорных габаритов и автоматический расчет разрядов ЕВСК РФ и значков WA.

БАЛЛИСТИКА, СТП, ПАСПОРТ ЛУКА И ЛЕНТА ПРИЦЕЛА
• Расчет средней точки попадания (СТП / MPI), радиусов кучности R50 / R95 и точной поправки прицела в кликах под ваш вынос и шаг микровинта.
• Нумерация стрел #1..#12 с автоматическим выявлением «кривых» отрывных стрел в комплекте.
• Лаборатория настройки инвентаря: база лука, тиллер, седло, плунжер, счетчик износа тетивы, расчет FOC %, скорости и кинетической энергии стрелы.
• Параболическая баллистика прицела (Sight Tape 10–90 м с учетом аэродинамического сопротивления) и таблица перехватов тетивы для Barebow (String-Walking).

200 ГЦ БИОМЕХАНИКА НА APPLE WATCH И APPLE HEALTH
• Высокочастотный анализ выстрела CoreMotion (до 200 Гц): фазы «Изготовка -> Растяжка -> Прицеливание -> Выпуск -> Доводка», фильтр ходьбы к щиту и живой уровень завала лука (°).
• Виртуальный трек прицельной марки (Aim Trace в MOA), автоматическая диагностика ошибки выпуска (чистый выпуск, рывок, провал упора, передержка) и стабильность ритма кликера (CV%).
• Ввод очков одной рукой через Digital Crown и жест Double Tap, мишень с лупой 45°, стрелковый таймер WA и тактильный дыхательный пейсер 0.1 Гц.
• Apple HealthKit: индекс готовности ЦНС по ВСР (HRV) и пульсу покоя, кардио-децелерация на выстреле и точный расход калорий.

СВЕТОФОР РУБЕЖА, СПАРРИНГИ И ПЕЧАТНЫЙ PDF
• Официальный светофор рубежа World Archery (120/240/20/30 с, линии AB/CD) со встроенными судейскими свистками.
• Соло-тренажер олимпийских спаррингов «Ghost Duel» (сетовая система 0–6, блочный финал 150 очков и Shoot-off в мм).
• 100% локальное хранение без регистрации и облаков: полный JSON-бэкап, CSV и печать официальных карточек WA (A4 PDF).
```

---

## 3. English Localization (`en-US`)

### App Name *(23 / 30 chars)*
```text
ArcheryPro: Archery Log
```

### Subtitle *(29 / 30 chars)*
```text
WA Targets, MPI & Watch SCATT
```

### Promotional Text *(166 / 170 chars)*
```text
Official WA, FITA 1440 & Vegas rounds, 200Hz Apple Watch Aim Trace in MOA, WA line timer with referee whistles, parabolic 10–90m sight tapes & printable PDF cards.
```

### Keywords *(99 / 100 chars)*
```text
archery,world archery,bow,recurve,compound,barebow,target,scoring,sight,marks,grouping,fita,vegas
```

### What's New in This Version — `1.1.0` *(2,140 / 4,000 chars)*
```text
ArcheryPro 1.1 is a major upgrade bringing official World Archery multi-distance rounds, 200Hz on-wrist SCATT-lite biomechanics, an official shooting line timer, and parabolic sight ballistics:

• Official WA, FITA & Vegas Rounds + Classifications: Shoot full multi-stage rounds including WA 720 (70m/60m/50m/Barebow), FITA 1440 (90/70/50/30m & 70/60/50/30m), WA 18m, WA 25m (60cm & 3-spot), Combined Indoor 120, Vegas 300, and WA Field. Automatic World Archery Target Award Pins and sports classification tracking.
• Official WA Line Timer & Ghost Match Play: Full-screen World Archery traffic-light timer (10s preparation, 120s/240s/20s/30s, AB/CD lines, and synthesized referee whistles), plus the new Ghost Match Play simulator for Olympic Set System duels, Compound 15-arrow finals, and millimeter Shoot-offs.
• 200Hz SCATT-lite Watch Biomechanics: High-frequency 200Hz CoreMotion capture (Apple Watch Series 8 / Ultra and newer), 1.2-second virtual Sight-Pin Aim Trace in MOA, automated release fault diagnosis (Clean Release, Pluck, Bow-Arm Drop, Overheld), live Bow Cant angle (°), pedometer walking lockout when retrieving arrows, one-handed Digital Crown & Double Tap scoring, and a 0.1Hz haptic breathing pacer.
• Apple Health HRV Readiness: Pre-session CNS Readiness score powered by Heart Rate Variability (HRV SDNN) and Resting Heart Rate, per-shot cardiac deceleration tracking, draw-weight physics calorie modeling, and automatic crash-safe Watch workout recovery.
• Upgraded 2.8x Loupe, Photo CV & Parabolic Sight Tapes: Edge-aware optical loupe displaying true scaled shaft diameter and neighbor impacts, drag-repositioning of placed arrows, KDE Heatmaps, Computer Vision target photo hole detection, #1..#12 rogue arrow outlier analysis, arrow FOC % & kinetic energy physics, parabolic-drag 10–90m Sight Tapes, and Barebow String-Walking crawl tables.
• 100% Offline Backup & Printable WA PDF Scorecards: Full lossless JSON database backup/restore, CSV export, Siri Shortcuts, and official A4 World Archery PDF Scorecards with archer and target judge signature blocks.
```

### Description *(2,645 / 4,000 chars)*
```text
ArcheryPro is a professional World Archery (WA / FITA) training diary, ballistic sight calculator, and 200Hz Apple Watch biomechanics studio for iPhone, iPad, and Apple Watch.

Built for target, indoor, and field archers across Recurve, Compound, Barebow, and Longbow divisions.

VECTOR TARGETS & 2.8X ANTI-CLIP OPTICAL LOUPE
• Official World Archery faces: WA 122cm, WA 80cm (5, 6, and 10-ring), WA 60cm (single & 25m vertical 3-spot), WA 40cm (vertical 3-spot, Vegas triangle, single), and WA Field.
• Edge-aware 2.8x optical magnifier displays your exact scaled shaft diameter and neighboring arrows without finger occlusion, with drag-repositioning, Pinch-to-Zoom, KDE Heatmaps, fatigue drift coloring, and high-contrast sunlight mode.
• Computer Vision (CV) target photo detector locates arrow holes from camera photos with interactive verification.
• Complete WA rule enforcement: Compound Indoor Inner-10, Vegas 300 scoring, WA Rule 14.2.2 multi-spot penalties, line-cutter detection, and WA Target Award Pins.

BALLISTICS, MPI, BOW TUNING LAB & PARABOLIC SIGHT TAPES
• Real-time Mean Point of Impact (MPI) in millimeters, R50 / R95 dispersion radii, and bow-specific sight click recommendations calibrated to your sight extension and click pitch.
• Per-shaft #1..#12 grouping analysis automatically flags rogue outlier arrows in your quiver.
• Bow Tuning Passport: log brace height, tiller, nocking point, plunger tension, string wear shot counter, arrow FOC %, estimated launch speed, and kinetic energy.
• Parabolic-drag ballistic solver generates complete 10–90m Sight Tapes and Barebow String-Walking crawl charts from just two anchor marks.

200HZ APPLE WATCH BIOMECHANICS & APPLE HEALTH
• High-frequency CoreMotion IMU pipeline (up to 200Hz): tracks Setup -> Draw -> Hold/Aim -> Release -> Follow-through, locks out walking steps to the target, and monitors live Bow Cant angle (°).
• Virtual Sight-Pin Aim Trace (MOA), automated release fault tags (Clean Release, Pluck, Bow-Arm Drop, Overheld), and clicker timing consistency (CV%).
• Score one-handed via Digital Crown + Double Tap or ergonomic 45° target loupe, plus an on-wrist WA line timer and 0.1Hz haptic breathing pacer.
• Apple HealthKit integration: HRV & Resting HR CNS Readiness index, per-shot cardiac deceleration, and physics-based Archery workout calories.

WA LINE TIMER, GHOST MATCH PLAY & A4 PDF SCORECARDS
• Official World Archery shooting line traffic light (120s/240s/20s/30s, AB/CD lines) with synthesized referee whistles.
• Solo Ghost Match Play simulator for Olympic Set System duels and millimeter Shoot-offs.
• 100% offline local SwiftData storage with zero accounts or cloud trackers: full JSON backup/restore, CSV export, Siri Shortcuts, and printable A4 World Archery PDF Scorecards.
```
