# ArcheryPro Release Notes

## `v1.1.0` (Build `5`) — December 2026

### 🎯 Official World Archery / FITA Rules & Classifications
- Added multi-stage official rounds (`RoundType` & `RoundStage`): **WA 720** (`70m`, `60m`, `50m Compound`, `50m Barebow`), **FITA 1440** (Men `90/70/50/30m` & Women `70/60/50/30m`), **WA 18m** (`60` & `30` arrows), **WA 25m** (`60cm` & `60cm` vertical 3-spot), **WA Combined Indoor 120**, **Vegas 300**, **WA 900**, and **WA Field 24**.
- Added `WA 60cm Triple Vertical` and `WA Field` (`6..1` yellow/black) target faces, `ScoringRuleset` (`waStandard`, `vegas300`, `waField`, `wa3D`), automatic `lineCutter` ($\le 0.8\text{ mm}$) & `isInnerTen` evaluation, and special arrow flags (`bouncer`, `passThrough`, `equipmentMakeUp`).
- Added `SportsClassificationEngine` with automatic **EVSK (`III`, `II`, `I`, `КМС`, `МС`, `МСМК`)** and **WA Target Award Pin** calculation.
- Added official **WA Shooting Line Timer** (`WALineTimerEngine` & `WALineTimerSheet`) with synthesized PCM referee whistles (`2` whistles `10s` prep, `1` whistle `120s/240s/20s/30s` green, yellow `30s/5s` warning, `3` whistles stop, `AB/CD` line rotation) and **Ghost Match Play Simulator** (`MatchPlaySimulatorView`).

### ⌚️ 200Hz CoreMotion SCATT-lite & Watch UX
- Upgraded `MotionShotDetector` to `200Hz` `CMBatchedSensorManager` (with `100Hz` `CMMotionManager` fallback) on a dedicated `.userInteractive` queue using monotonic `motion.timestamp`.
- Added `CMPedometer` walking cadence gate to eliminate false shots while walking to the target or pulling arrows, orientation-invariant bow-arm elevation check, and live **Bow Cant (`°`)** angle indicator.
- Added `BiomechanicsDSP` virtual Sight-Pin **Aim Trace in MOA** (`AimTracePoint`), automated release fault diagnosis (`cleanRelease`, `lateralPluck`, `bowArmDrop`, `overheld`, `earlySnap`, `excessiveCant`), clicker `CV%` consistency, and optimal 10-ring HR zone detection.
- Added one-handed **Digital Crown + Double Tap** scoring, `0.1Hz` haptic breathing pacer, 1-tap standalone Watch workout presets, chronological shot-to-score pairing, and crash-safe JSON checkpointing.

### ❤️ Apple Health (`HealthKit`) & Readiness
- Added **CNS Readiness Score (`0–100%`)** powered by `heartRateVariabilitySDNN` and `restingHeartRate`.
- Added per-shot cardiac deceleration (`Setup HR → Release HR`), `WKApplicationDelegate` active Watch workout crash recovery, `distanceWalkingRunning` tracking, `HKWorkoutEvent` end segments, and personalized draw-weight workout energy calculation.

### 🏹 Vector Loupe 2.8x, Photo CV, Bow Tuning Lab & Offline Backup
- Upgraded `TargetMagnifierOverlay` & `TargetCanvasView` with edge-aware anti-clip positioning, true scaled shaft diameter ring, visible neighbor impacts, drag-repositioning of placed arrows, `Pinch-to-Zoom`, KDE Heatmaps, fatigue drift view, and high-contrast sunlight mode.
- Added on-device Computer Vision target photo hole detector (`TargetPhotoCVDetector`).
- Added Bow Tuning Passport, string wear shot counter, arrow `FOC %` / launch velocity / kinetic energy calculator (`ArrowPhysicsCalculator`), parabolic-drag `10–90m` Sight Tapes & Barebow String-Walking crawl charts (`SightBallisticsSolver`), and `#1..#12` rogue arrow outlier detection.
- Added lossless full-database JSON backup & restore, CSV export, printable **A4 World Archery Official PDF Scorecards** (`BackupExportService`), Siri `AppShortcuts`, and `PrivacyInfo.xcprivacy` manifests.
