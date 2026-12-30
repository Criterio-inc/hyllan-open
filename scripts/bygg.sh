#!/bin/zsh
# Bygger Hyllan, signerar med Developer ID och kan installera i /Applications.
#   scripts/bygg.sh               bygg och signera
#   scripts/bygg.sh --installera  dessutom: spara förra versionen som zip, installera, starta
set -euo pipefail
cd "${0:A:h}/.."

# Certifikatet väljs med hash: "PÁR" i namnet kodas om och hittas inte.
IDENTITET=5F58695D630552C980E2CFF2D70463BD219F3B47
APP=build/Build/Products/Release/Hyllan.app
MAL=/Applications/Hyllan.app

xcodegen generate --quiet
xcodebuild -project Hyllan.xcodeproj -scheme Hyllan -configuration Release \
  -derivedDataPath build -destination 'generic/platform=macOS' CODE_SIGN_IDENTITY=- build -quiet

# Bara ASCII-filnamn inuti appen, annars räknas den som skadad när den flyttas.
if find "$APP" -print | LC_ALL=C grep -q '[^ -~]'; then
  echo "Fel: filnamn med andra tecken än ASCII inuti appen" >&2
  find "$APP" -print | LC_ALL=C grep '[^ -~]' >&2
  exit 1
fi

# Felsökningsinformationen innehåller sökvägar från datorn som bygger. De ska inte följa med ut.
strip -S -x "$APP/Contents/MacOS/Hyllan"
if LC_ALL=C grep -rqaF "$HOME" "$APP"; then
  echo "Fel: hemmappens sökväg finns kvar i appen" >&2
  exit 1
fi

# Kalendern kräver ett eget tillstånd i signaturen, annars nekar macOS utan att fråga.
codesign --force --options runtime --timestamp --entitlements Config/Hyllan.entitlements -s "$IDENTITET" "$APP"
codesign --verify --strict --verbose=1 "$APP"
echo "Byggd: $APP ($(lipo -archs "$APP/Contents/MacOS/Hyllan"))"

if [[ "${1:-}" == "--installera" ]]; then
  # Den gamla versionen sparas som zip. En andra .app med samma bundle-id förvirrar macOS.
  if [[ -d "$MAL/Contents" ]]; then
    mkdir -p ~/Backups/hyllan
    rm -f ~/Backups/hyllan/Hyllan-forra.zip
    ditto -c -k --keepParent "$MAL" ~/Backups/hyllan/Hyllan-forra.zip
  fi
  pkill -x Hyllan 2>/dev/null || true
  sleep 0.5
  # Appmappen står kvar och bara innehållet byts, så att inloggningsobjektet hittar rätt.
  mkdir -p "$MAL"
  rm -rf "$MAL/Contents"
  ditto "$APP/Contents" "$MAL/Contents"
  # En anpassad ikon på appmappen (satt i Finder eller med setIcon) räknas som skräp vid strikt kontroll.
  rm -f "$MAL/Icon"$'\r'
  xattr -d com.apple.FinderInfo "$MAL" 2>/dev/null || true
  codesign --verify --strict "$MAL"
  # macOS klipper ikonen i appens egen icns med sin egen form, och då försvinner glasets kantlinje.
  # Samma bild sätts därför som anpassad ikon, som visas som den är. Först efter den strikta kontrollen.
  swift ~/.claude/skills/ikonfamiljen/scripts/sattikon.swift "$MAL" App/Hyllan.icns >/dev/null 2>&1 || true
  open "$MAL"
  echo "Installerad och startad: $MAL"
fi
