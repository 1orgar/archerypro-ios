#!/usr/bin/env zsh
set -euo pipefail

export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
PROJECT_ROOT="/Users/kirill/Documents/projects/archery"
PUBLISH_DIR="$PROJECT_ROOT/publish"

IPHONE_UDID="384ADEE9-DAE8-450C-90A3-898BC7533DCA" # iPhone 17 Pro Max (1320 x 2868)
IPAD_UDID="3409A1C1-ADA8-46C5-8E01-818905F92A9F"   # iPad Pro 13-inch (M5) (2752 x 2064)
WATCH_UDID="41C607DF-F3B7-4AEA-A73C-7DE6E660FB32"  # Apple Watch Series 11 (46mm) (416 x 496)

IOS_APP="/tmp/ArcherySimBuild/Build/Products/Debug-iphonesimulator/ArcheryPro.app"
WATCH_APP="/tmp/ArcherySimBuild/Build/Products/Debug-watchsimulator/ArcheryWatch.app"

IOS_BUNDLE="org.ksholokhov.ArcheryPro"
WATCH_BUNDLE="org.ksholokhov.ArcheryPro.watchkitapp"

mkdir -p "$PUBLISH_DIR/iphone/RU" "$PUBLISH_DIR/iphone/EN" \
         "$PUBLISH_DIR/ipad/RU"   "$PUBLISH_DIR/ipad/EN" \
         "$PUBLISH_DIR/watch/RU"  "$PUBLISH_DIR/watch/EN"

echo "1. Booting iPhone, iPad, and Apple Watch Simulators..."
xcrun simctl boot "$IPHONE_UDID" 2>/dev/null || true
xcrun simctl boot "$IPAD_UDID" 2>/dev/null || true
xcrun simctl boot "$WATCH_UDID" 2>/dev/null || true

xcrun simctl bootstatus "$IPHONE_UDID" -b
xcrun simctl bootstatus "$IPAD_UDID" -b
xcrun simctl bootstatus "$WATCH_UDID" -b

echo "2. Installing ArcheryPro & ArcheryWatch..."
xcrun simctl install "$IPHONE_UDID" "$IOS_APP"
xcrun simctl install "$IPAD_UDID" "$IOS_APP"
xcrun simctl install "$WATCH_UDID" "$WATCH_APP"

echo "3. Configuring Dark Appearance & 09:41 Marketing Status Bar..."
for UDID in "$IPHONE_UDID" "$IPAD_UDID"; do
  xcrun simctl ui "$UDID" appearance dark
  xcrun simctl status_bar "$UDID" override \
    --time "09:41" \
    --dataNetwork wifi \
    --wifiMode active \
    --wifiBars 3 \
    --cellularMode active \
    --cellularBars 4 \
    --batteryState charged \
    --batteryLevel 100
done

capture_ios_route() {
  local UDID="$1"
  local LANG_CODE="$2"
  local LOCALE_CODE="$3"
  local ROUTE="$4"
  local EXTRA_FLAG="$5"
  local OUT_PATH="$6"
  local WAIT_SEC="$7"

  xcrun simctl terminate "$UDID" "$IOS_BUNDLE" 2>/dev/null || true
  if [[ -n "$EXTRA_FLAG" ]]; then
    xcrun simctl launch "$UDID" "$IOS_BUNDLE" \
      -AppleLanguages "($LANG_CODE)" -AppleLocale "$LOCALE_CODE" \
      --MarketingDemo --ScreenshotRoute "$ROUTE" "$EXTRA_FLAG" >/dev/null
  else
    xcrun simctl launch "$UDID" "$IOS_BUNDLE" \
      -AppleLanguages "($LANG_CODE)" -AppleLocale "$LOCALE_CODE" \
      --MarketingDemo --ScreenshotRoute "$ROUTE" >/dev/null
  fi
  sleep "$WAIT_SEC"
  xcrun simctl io "$UDID" screenshot --type=png --mask=ignored "$OUT_PATH"
  echo "  -> Captured $OUT_PATH"
}

capture_watch_route() {
  local LANG_CODE="$1"
  local LOCALE_CODE="$2"
  local ROUTE="$3"
  local EXTRA_FLAG="$4"
  local OUT_PATH="$5"

  xcrun simctl terminate "$WATCH_UDID" "$WATCH_BUNDLE" 2>/dev/null || true
  if [[ -n "$EXTRA_FLAG" ]]; then
    xcrun simctl launch "$WATCH_UDID" "$WATCH_BUNDLE" \
      -AppleLanguages "($LANG_CODE)" -AppleLocale "$LOCALE_CODE" \
      --MarketingDemo --ScreenshotRoute "$ROUTE" "$EXTRA_FLAG" >/dev/null
  else
    xcrun simctl launch "$WATCH_UDID" "$WATCH_BUNDLE" \
      -AppleLanguages "($LANG_CODE)" -AppleLocale "$LOCALE_CODE" \
      --MarketingDemo --ScreenshotRoute "$ROUTE" >/dev/null
  fi
  sleep 2.2
  xcrun simctl io "$WATCH_UDID" screenshot --type=png --mask=black "$OUT_PATH"
  echo "  -> Captured $OUT_PATH"
}

for LANG_PAIR in "RU:ru:ru_RU" "EN:en:en_US"; do
  DIR_LANG="${LANG_PAIR%%:*}"
  REST="${LANG_PAIR#*:}"
  APPLE_LANG="${REST%%:*}"
  APPLE_LOCALE="${REST#*:}"

  echo "=== Capturing iPhone ($DIR_LANG) ==="
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "target_loupe"    "--DemoLoupeActive" "$PUBLISH_DIR/iphone/$DIR_LANG/01_TargetLoupe.png" 2.2
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "session_summary" ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/02_QualificationSCATT.png" 2.2
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "diary"           ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/03_DiaryReadiness.png" 2.2
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "line_timer"      ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/04_WALineTimer.png" 2.0
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "match_play"      ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/05_MatchPlayDuel.png" 2.0
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "analytics"       ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/06_AnalyticsMPI.png" 2.2
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "equipment"       ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/07_EquipmentTuning.png" 2.0
  capture_ios_route "$IPHONE_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "sight_tape"      ""                  "$PUBLISH_DIR/iphone/$DIR_LANG/08_SightTapeBallistics.png" 2.0

  echo "=== Capturing iPad ($DIR_LANG) ==="
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "target_loupe"    "--DemoLoupeActive" "$PUBLISH_DIR/ipad/$DIR_LANG/01_TargetLoupe.png" 2.6
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "session_summary" ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/02_QualificationSCATT.png" 2.5
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "diary"           ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/03_DiaryReadiness.png" 2.5
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "line_timer"      ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/04_WALineTimer.png" 2.3
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "match_play"      ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/05_MatchPlayDuel.png" 2.3
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "analytics"       ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/06_AnalyticsMPI.png" 2.5
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "equipment"       ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/07_EquipmentTuning.png" 2.3
  capture_ios_route "$IPAD_UDID" "$APPLE_LANG" "$APPLE_LOCALE" "sight_tape"      ""                  "$PUBLISH_DIR/ipad/$DIR_LANG/08_SightTapeBallistics.png" 2.3

  echo "=== Capturing Apple Watch ($DIR_LANG) ==="
  capture_watch_route "$APPLE_LANG" "$APPLE_LOCALE" "home"         ""                  "$PUBLISH_DIR/watch/$DIR_LANG/01_HomeRings.png"
  capture_watch_route "$APPLE_LANG" "$APPLE_LOCALE" "stability"    ""                  "$PUBLISH_DIR/watch/$DIR_LANG/02_StabilityBiomechanics.png"
  capture_watch_route "$APPLE_LANG" "$APPLE_LOCALE" "keypad"       ""                  "$PUBLISH_DIR/watch/$DIR_LANG/03_CrownScoring.png"
  capture_watch_route "$APPLE_LANG" "$APPLE_LOCALE" "target_loupe" "--DemoLoupeActive" "$PUBLISH_DIR/watch/$DIR_LANG/04_TargetLoupe45.png"
  capture_watch_route "$APPLE_LANG" "$APPLE_LOCALE" "aim_trace"    ""                  "$PUBLISH_DIR/watch/$DIR_LANG/05_AimTraceSCATT.png"
  capture_watch_route "$APPLE_LANG" "$APPLE_LOCALE" "timer"        ""                  "$PUBLISH_DIR/watch/$DIR_LANG/06_LineTimerBreathing.png"
done

echo "4. Shutting down Simulators..."
xcrun simctl status_bar "$IPHONE_UDID" clear || true
xcrun simctl status_bar "$IPAD_UDID" clear || true
xcrun simctl shutdown "$IPHONE_UDID" || true
xcrun simctl shutdown "$IPAD_UDID" || true
xcrun simctl shutdown "$WATCH_UDID" || true

echo "ALL REAL SIMULATOR SCREENSHOTS CAPTURED!"
