#!/bin/zsh
set -euo pipefail

cd "$(dirname "$0")"

echo "==> Compiling Tacto (Release arm64)..."
mkdir -p .build/release
BIN_PATH="$(pwd)/.build/release/Tacto"
swiftc -O -parse-as-library \
    -target arm64-apple-macosx14.0 \
    -sdk "$(xcrun --show-sdk-path)" \
    -framework AppKit \
    -framework SwiftUI \
    -framework Network \
    -framework CoreGraphics \
    -framework ScreenCaptureKit \
    -framework EventKit \
    -framework CoreMIDI \
    -framework CoreAudio \
    -framework AudioToolbox \
    -framework AVFoundation \
    -framework IOKit \
    -framework CoreImage \
    -framework ApplicationServices \
    Sources/Tacto/*.swift \
    -o "$BIN_PATH"

APP_DIR="$(pwd)/Tacto.app"

echo "==> Creating macOS Application Bundle at $APP_DIR..."
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/Tacto"
chmod +x "$APP_DIR/Contents/MacOS/Tacto"

if [ -f "Assets/AppIcon.icns" ]; then
    cp "Assets/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi
if [ -f "Assets/tacto-icon.png" ]; then
    cp "Assets/tacto-icon.png" "$APP_DIR/Contents/Resources/tacto-icon.png"
fi
if [ -d "Resources/web" ]; then
    rm -rf "$APP_DIR/Contents/Resources/web"
    cp -R "Resources/web" "$APP_DIR/Contents/Resources/web"
fi

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleExecutable</key>
    <string>Tacto</string>
    <key>CFBundleIdentifier</key>
    <string>app.tacto.studio</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Tacto</string>
    <key>CFBundleDisplayName</key>
    <string>Tacto</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3.0</string>
    <key>CFBundleVersion</key>
    <string>4</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>Tacto sirve tu panel de control táctil en tu red Wi-Fi local para tus tablets y móviles.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>Tacto controla reproducción multimedia (Spotify, YouTube, Music) y acciones del sistema en tu Mac.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>Tacto utiliza el nivel de entrada únicamente cuando añades el widget Medidor de Nivel (VU) en vivo.</string>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>Tacto muestra tus próximos eventos y enlaces de reunión cuando añades el widget de Calendario en tu panel.</string>
    <key>NSCalendarsUsageDescription</key>
    <string>Tacto muestra tus próximos eventos cuando añades el widget de Calendario.</string>
    <key>NSRemindersFullAccessUsageDescription</key>
    <string>Tacto muestra y permite completar o crear recordatorios desde tu panel cuando añades el widget de Recordatorios.</string>
    <key>NSRemindersUsageDescription</key>
    <string>Tacto muestra tus recordatorios cuando añades el widget de Recordatorios.</string>
</dict>
</plist>
PLIST

if command -v codesign >/dev/null 2>&1; then
    codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true
fi

echo "==> Done! Ready to launch: $APP_DIR"
