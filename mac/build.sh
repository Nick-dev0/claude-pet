#!/bin/sh
# Prueft, baut und startet die Figur neu. Mit --check nur pruefen; das Kontaktblatt aller Posen liegt dann in $TMPDIR/ClaudePet/posen.png
set -eu
cd "$(dirname "$0")"
tmp="${TMPDIR:-/tmp}/ClaudePet"
app="$HOME/Applications/ClaudePet.app"
mkdir -p "$tmp"

swiftc -O -parse-as-library -o "$tmp/Check" Figure.swift Brain.swift Tools.swift Check.swift
"$tmp/Check" "$tmp/posen.png"
swiftc -O -parse-as-library -o "$tmp/ClaudePet" Figure.swift Brain.swift Tools.swift ClaudePet.swift
[ "${1:-}" = "--check" ] && exit 0

mkdir -p "$app/Contents/MacOS"
pkill -x ClaudePet || true
cp "$tmp/ClaudePet" "$app/Contents/MacOS/ClaudePet"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>dev.claudepet.mac</string>
  <key>CFBundleName</key><string>ClaudePet</string>
  <key>CFBundleExecutable</key><string>ClaudePet</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
open "$app"
echo "Gestartet: $app"
