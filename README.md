<div align="center">

<img src="docs/images/archerypro-social-preview.png" alt="ArcheryPro — World Archery Training Diary, Ballistics &amp; 200Hz Apple Watch Biomechanics" width="100%">

<br>

# ArcheryPro — iOS, iPadOS &amp; watchOS

**Precision World Archery training diary, parabolic sight ballistics, and 200Hz on-wrist SCATT-lite biomechanics.**  
<sub>Native Swift 6 / SwiftUI · SwiftData · CoreMotion 200Hz · HealthKit · 100% Offline-First</sub>

[![App Store](https://img.shields.io/badge/App_Store-Download-0D96F6?logo=app-store&logoColor=white)](https://apps.apple.com/app/archerypro/id6807936236)
[![Platform](https://img.shields.io/badge/Platform-iOS%2017%2B%20%7C%20iPadOS%2017%2B%20%7C%20watchOS%2010%2B-000000?logo=apple)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-6.0%20Concurrency-F05138?logo=swift&logoColor=white)](https://swift.org)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero%20External%20SDKs-10b981)](#-architecture)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20On--Device%20Offline-2563eb)](#privacy--offline-storage)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b.svg)](LICENSE)

[**🌐 Website**](https://1orgar.github.io/archerypro/) · [**📋 Release Notes (`v1.1.0`)**](RELEASE_NOTES.md) · [**🗺 Roadmap**](ROADMAP.md) · [**📦 App Store Materials (`publish/`)**](publish/APP_STORE_METADATA.md)

</div>

---

## 🖼 Visual Overview

### iPhone &amp; iPadOS

<table>
  <tr>
    <td width="33.3%" valign="top">
      <a href="publish/iphone/EN/00_PR_Hero.png">
        <img src="publish/iphone/EN/00_PR_Hero.png" alt="ArcheryPro iPhone Hero Overview" width="100%">
      </a>
      <p align="center"><sub><b>Vector WA Targets &amp; 2.8x Loupe</b> — Edge-aware optical magnifier with scaled shaft diameter &amp; neighbor impacts.</sub></p>
    </td>
    <td width="33.3%" valign="top">
      <a href="publish/iphone/EN/02_QualificationSCATT.png">
        <img src="publish/iphone/EN/02_QualificationSCATT.png" alt="Qualification Summary, MPI &amp; SCATT-lite Aim Trace" width="100%">
      </a>
      <p align="center"><sub><b>MPI, R95 &amp; SCATT-lite Aim Trace</b> — Mean Point of Impact, sight click adjustments, rogue shaft #1..#12 &amp; Watch MOA trace.</sub></p>
    </td>
    <td width="33.3%" valign="top">
      <a href="publish/iphone/EN/04_WALineTimer.png">
        <img src="publish/iphone/EN/04_WALineTimer.png" alt="Official World Archery Line Timer" width="100%">
      </a>
      <p align="center"><sub><b>Official WA Shooting Line Timer</b> — 10s prep + 120s/240s/20s/30s traffic light with synthesized referee whistles.</sub></p>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="publish/ipad/EN/00_PR_Hero.png">
        <img src="publish/ipad/EN/00_PR_Hero.png" alt="ArcheryPro iPadOS Studio" width="100%">
      </a>
      <p align="center"><sub><b>iPadOS Coaching &amp; Scoring Studio</b> — Two-column vector canvas, parabolic 10–90m sight tapes &amp; printable A4 WA scorecards.</sub></p>
    </td>
    <td width="50%" valign="top">
      <a href="publish/ipad/EN/05_MatchPlayDuel.png">
        <img src="publish/ipad/EN/05_MatchPlayDuel.png" alt="Ghost Match Play Simulator" width="100%">
      </a>
      <p align="center"><sub><b>Ghost Match Play Simulator</b> — Solo Olympic Set System duels, Compound 15-arrow finals &amp; millimeter Shoot-offs.</sub></p>
    </td>
  </tr>
</table>

### Apple Watch (`watchOS`)

<table>
  <tr>
    <td width="25%" valign="top">
      <img src="publish/watch/EN/02_StabilityBiomechanics.png" alt="200Hz Aim Stability &amp; Bow Cant" width="100%">
      <p align="center"><sub><b>200Hz Aim Stability</b> &amp; live Bow Cant (°)</sub></p>
    </td>
    <td width="25%" valign="top">
      <img src="publish/watch/EN/03_CrownScoring.png" alt="Digital Crown &amp; Double Tap Scoring" width="100%">
      <p align="center"><sub><b>Digital Crown</b> &amp; Double Tap keypad</sub></p>
    </td>
    <td width="25%" valign="top">
      <img src="publish/watch/EN/04_TargetLoupe45.png" alt="Ergonomic 45° Watch Loupe" width="100%">
      <p align="center"><sub><b>45° Optical Loupe</b> on wrist</sub></p>
    </td>
    <td width="25%" valign="top">
      <img src="publish/watch/EN/05_AimTraceSCATT.png" alt="SCATT-lite Aim Trace on Watch" width="100%">
      <p align="center"><sub><b>SCATT-lite Aim Trace</b> (±MOA &amp; release tag)</sub></p>
    </td>
  </tr>
</table>

---

## ✨ Key Capabilities (`v1.1.0`)

- **Official World Archery &amp; FITA Rounds**: `WA 720` (`70m / 60m / 50m / 50m Barebow`), `FITA 1440` (`90/70/50/30m` &amp; `70/60/50/30m`), `WA 18m`, `WA 25m` (`60cm` &amp; `60cm 3-spot`), `Combined Indoor 120`, `Vegas 300`, `WA 900`, `WA Field 24`, plus automatic **WA Target Award Pins** and **EVSK (`III → МСМК`)** classification calculation.
- **Vector Target Canvas &amp; Photo CV**: `WA 122cm`, `WA 80cm` (5/6/10-ring), `WA 60cm` (single &amp; 3-spot), `WA 40cm` (vertical 3-spot, Vegas triangle, single), and `WA Field` with an anti-clip `2.8x` optical loupe, drag-repositioning, `Pinch-to-Zoom`, KDE Heatmaps, sunlight high-contrast mode, and on-device Computer Vision target hole detection.
- **200Hz CoreMotion SCATT-lite on Apple Watch**: `CMBatchedSensorManager` (`200Hz` on Series 8 / Ultra+) with `CMPedometer` walking lockout, 1.2s virtual Sight-Pin Aim Trace in **MOA**, pre-release flinch / pluck / bow-arm drop diagnosis, live Bow Cant angle (`°`), clicker timing `CV%`, `0.1Hz` haptic breathing pacer, and 1-tap standalone workouts.
- **Parabolic Sight Tapes &amp; Bow Tuning Lab**: Gravity + aerodynamic drag sight mark solver generating `10–90m` Sight Tapes and Barebow String-Walking crawl charts from 2+ anchor marks, arrow `FOC %` / speed / kinetic energy physics, string wear shot counter, and `#1..#12` rogue shaft outlier detection.
- **Apple Health HRV Readiness**: CNS Readiness index (`0–100%`) derived from `HRV SDNN` and Resting Heart Rate, per-shot cardiac deceleration, physics-based draw-weight workout calories, and crash-safe `WKApplicationDelegate` workout recovery.
- **100% Offline Data Ownership**: Local `SwiftData` persistence with lossless JSON full-database backup &amp; restore, `CSV` export, Siri `AppShortcuts`, and printable **A4 World Archery Official PDF Scorecards**.

---

## 🏛 Architecture

```text
archerypro-ios/
├── ArcheryCore/          # Pure Swift 6 domain package (WA rules, DSP, ballistics, EVSK, timers)
├── ArcheryPro/           # iOS & iPadOS SwiftUI + SwiftData app (org.ksholokhov.ArcheryPro)
├── ArcheryWatch/         # watchOS companion & standalone app (org.ksholokhov.ArcheryPro.watchkitapp)
├── publish/              # Bilingual (RU/EN) App Store screenshots, PR hero covers & metadata
└── project.yml           # XcodeGen declarative project specification
```

## 🛠 Building &amp; Running Tests

```bash
# 1. Run ArcheryCore unit test suite
swift test --package-path ArcheryCore

# 2. Regenerate Archery.xcodeproj (requires XcodeGen)
xcodegen generate

# 3. Build iOS + embedded watchOS targets
xcodebuild -project Archery.xcodeproj -scheme ArcheryPro -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## 🔒 Privacy &amp; Offline Storage

ArcheryPro stores 100% of training sessions, equipment, and HealthKit summaries locally on the user's device. There are **no accounts, no cloud databases, no analytics SDKs, and zero tracking** (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`).

## 📄 License

Released under the [MIT License](LICENSE).
