#!/bin/bash
# Roda os testes e monta build/DockUD22.app
set -euo pipefail
cd "$(dirname "$0")"

APP=build/DockUD22.app
rm -rf build
mkdir -p "$APP/Contents/MacOS"

swiftc -swift-version 5 Sources/Protocolo.swift Tests/main.swift -o build/testes
./build/testes

swiftc -swift-version 5 -parse-as-library -O -target "$(uname -m)-apple-macos13.0" \
    Sources/*.swift -o "$APP/Contents/MacOS/DockUD22"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>DockUD22</string>
    <key>CFBundleIdentifier</key><string>com.marcosnathanael.dockud22</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleName</key><string>DockUD22</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

mkdir -p "$APP/Contents/Resources"
cp Resources/dock.malha "Resources/icone@2x.png" Resources/AppIcon.icns "$APP/Contents/Resources/"
# Enfeites do 3D que não vão para o repositório: copiados só se existirem
for f in logo rot_frente rot_tras; do
    if [ -f "Resources/$f.png" ]; then cp "Resources/$f.png" "$APP/Contents/Resources/"; fi
done

codesign --force --sign - "$APP"
echo "Pronto: $APP"
