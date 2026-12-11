#!/bin/bash
# Baut Zirkel.app aus diesem Ordner. Aufruf: ./bauen.sh
set -e
cd "$(dirname "$0")"
APP="../Zirkel.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/Zirkel" Zirkel.swift
cp server.js seite.html "$APP/Contents/Resources/"
TMP=$(mktemp -d)
if qlmanage -t -s 1024 -o "$TMP" icon.svg >/dev/null 2>&1 && [ -f "$TMP/icon.svg.png" ]; then
  mkdir "$TMP/Zirkel.iconset"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$TMP/icon.svg.png" --out "$TMP/Zirkel.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$TMP/icon.svg.png" --out "$TMP/Zirkel.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$TMP/Zirkel.iconset" -o "$APP/Contents/Resources/Zirkel.icns" || true
fi
rm -rf "$TMP"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Zirkel</string>
<key>CFBundleDisplayName</key><string>Zirkel</string>
<key>CFBundleIdentifier</key><string>local.zirkel.app</string>
<key>CFBundleExecutable</key><string>Zirkel</string>
<key>CFBundleIconFile</key><string>Zirkel</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
codesign --force -s - "$APP" >/dev/null 2>&1 || true
echo "fertig: $(cd "$APP" && pwd)"
