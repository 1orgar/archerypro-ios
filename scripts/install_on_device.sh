#!/bin/bash
set -e

echo "🏹 ArcheryPro: Установка на физический iPhone..."

APP_PATH="/Users/kirill/Documents/projects/archery/.build/ios_device/ArcheryPro.app"
IPA_PATH="/Users/kirill/Documents/projects/archery/.build/ios_device/ArcheryPro-Release.ipa"

if [ ! -d "$APP_PATH" ]; then
    echo "❌ Файл $APP_PATH не найден. Сначала соберите проект."
    exit 1
fi

echo "🔍 Поиск подключенных устройств..."
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun devicectl list devices

echo ""
echo "📱 Для установки выполните:"
echo "   xcrun devicectl device install app --device <ИМЯ_ИЛИ_UUID_УСТРОЙСТВА> \"$APP_PATH\""
echo ""
echo "💡 Или откройте Xcode -> Window -> Devices and Simulators (Shift+Cmd+2)"
echo "   и перетащите файл:"
echo "   $IPA_PATH"
echo "   в раздел Installed Apps вашего iPhone."
