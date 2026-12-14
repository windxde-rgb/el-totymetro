#!/bin/zsh
# Compila El Totymetro.app (universal: chips Apple e Intel) y lo instala en Aplicaciones.
# Uso: zsh construir.sh          -> compila e instala
#      zsh construir.sh --zip    -> además deja dist/ElTotymetro-mac.zip para compartir
set -euo pipefail
cd "$(dirname "$0")"
WEB=".."
OUT="build/El Totymetro.app"
rm -rf build && mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources/web"

for arq in arm64 x86_64; do
  swiftc -O -target "$arq-apple-macos13.0" -o "build/Totymetro-$arq" main.swift \
    -framework Cocoa -framework WebKit -framework UserNotifications
done
lipo -create build/Totymetro-arm64 build/Totymetro-x86_64 -output "$OUT/Contents/MacOS/Totymetro"

swift icono.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$OUT/Contents/Resources/AppIcon.icns"

cp "$WEB/index.html" "$WEB/data.json" "$OUT/Contents/Resources/web/"

cat > "$OUT/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>El Totymetro</string>
  <key>CFBundleDisplayName</key><string>El Totymetro</string>
  <key>CFBundleIdentifier</key><string>py.totymetro.app</string>
  <key>CFBundleExecutable</key><string>Totymetro</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.1</string>
  <key>CFBundleVersion</key><string>2</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.weather</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Datos: Open-Meteo (CC BY 4.0)</string>
</dict></plist>
PLIST

codesign --force --deep --sign - "$OUT"

if [[ "${1:-}" == "--zip" ]]; then
  mkdir -p ../dist
  rm -f ../dist/ElTotymetro-mac.zip
  ditto -c -k --keepParent "$OUT" ../dist/ElTotymetro-mac.zip
  echo "Zip listo: $(cd ../dist && pwd)/ElTotymetro-mac.zip"
fi

DEST="/Applications"
[[ -w "$DEST" ]] || DEST="$HOME/Applications"
rm -rf "$DEST/El Totymetro.app"
cp -R "$OUT" "$DEST/"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST/El Totymetro.app" || true
echo "Instalada en: $DEST/El Totymetro.app"
