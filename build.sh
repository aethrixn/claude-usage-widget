#!/bin/zsh
# Builds ClaudeUsage.app (bundle needed for macOS notifications), ad-hoc signed.
set -e
cd "${0:A:h}"
APP=ClaudeUsage.app
VERSION=$(sed -n 's/^let appVersion = "\(.*\)"$/\1/p' ClaudeUsageWidget.swift)
# One binary for macOS 15 and newer, built with the current SDK: Liquid Glass only where
# `#available(macOS 26, *)` says so. The compiler flags any newer API that isn't guarded.
MIN_MACOS=15.0
swiftc -O -parse-as-library -target "$(uname -m)-apple-macos$MIN_MACOS" ClaudeUsageWidget.swift -o ClaudeUsageWidget
mkdir -p $APP/Contents/MacOS
cp ClaudeUsageWidget $APP/Contents/MacOS/ClaudeUsage
# translations (Localizations/README.md): every <code>.json is a language on offer
rm -rf $APP/Contents/Resources/Localizations
mkdir -p $APP/Contents/Resources/Localizations
cp Localizations/*.json $APP/Contents/Resources/Localizations/
# the English keys for --strings and --check-translations: every L("…") literal outside comment lines
keys=$(grep -v '^[[:space:]]*//' ClaudeUsageWidget.swift | grep -oE '(^|[^A-Za-z0-9_])L\("([^"\\]|\\.)*"' | sed 's/^[^"]*//' | awk '!seen[$0]++')
if print -r -- "$keys" | grep -q '\\('; then
  print -r -- "$keys" | grep '\\(' >&2
  echo "error: an L() key has \\(…) in it; pass the value as an argument: L(\"Copy %@\", name)" >&2
  exit 1
fi
{ echo '['; print -r -- "$keys" | sed '$!s/$/,/'; echo ']'; } > $APP/Contents/Resources/keys.json
cat > $APP/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.jandolecek.claude-usage</string>
  <key>CFBundleName</key><string>Claude Usage</string>
  <key>CFBundleExecutable</key><string>ClaudeUsage</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - $APP
$APP/Contents/MacOS/ClaudeUsage --check-translations >/dev/null || {
  $APP/Contents/MacOS/ClaudeUsage --check-translations | grep -v ': ok'
  echo "warning: the translations above need work (CI fails on this)"
}
echo "built $APP $VERSION"
