#!/bin/bash
# Compile Print Humanum pour macOS (et Android si le SDK Android est installé). Prérequis : Flutter 3.35+, Xcode.
set -e
cd "$(dirname "$0")"
flutter create --platforms=android,macos --project-name print_humanum --org fr.humanum .
python3 tool/patch_platforms.py
flutter pub get
dart run flutter_launcher_icons
flutter build macos --release
mkdir -p dist
APP="build/macos/Build/Products/Release/Print Humanum.app"
codesign --force --deep --sign - "$APP"
hdiutil create -volname "Print Humanum" -srcfolder "$APP" -ov -format UDZO "dist/Print Humanum.dmg"
if flutter doctor | grep -q "Android toolchain.*✓\|\[✓\] Android"; then
  flutter build apk --release && cp build/app/outputs/flutter-apk/app-release.apk "dist/Print Humanum.apk"
fi
echo "Terminé : dossier dist/"
