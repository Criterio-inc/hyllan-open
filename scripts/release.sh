#!/bin/zsh
# Notariserad skivavbild för nedladdning: ~/Desktop/Hyllan-<version>.dmg
# Appen notariseras och häftas först, sedan skivavbilden. Avbilden innehåller
# bara appen och en länk till Program.
set -euo pipefail
cd "${0:A:h}/.."

IDENTITET=5F58695D630552C980E2CFF2D70463BD219F3B47
PROFIL=Saecula-Notary
NYCKELRING=~/Library/Keychains/login.keychain-db
APP=build/Build/Products/Release/Hyllan.app
VERSION=$(sed -n 's/^ *MARKETING_VERSION: //p' project.yml)
DMG=~/Desktop/Hyllan-$VERSION.dmg
ARBETE=$(mktemp -d)
trap 'rm -rf "$ARBETE"' EXIT

notarisera() {
  local fil=$1
  echo "Notariserar $(basename "$fil") …"
  local svar
  svar=$(xcrun notarytool submit "$fil" --keychain-profile "$PROFIL" --keychain "$NYCKELRING" --wait 2>&1)
  echo "$svar" | grep -E 'id:|status:' | head -3
  if ! echo "$svar" | grep -q 'status: Accepted'; then
    echo "$svar" >&2
    local id
    id=$(echo "$svar" | awk '/ id: /{print $2; exit}')
    [[ -n "$id" ]] && xcrun notarytool log "$id" --keychain-profile "$PROFIL" --keychain "$NYCKELRING" >&2 || true
    exit 1
  fi
}

./scripts/bygg.sh

# 1. Appen
ditto -c -k --keepParent "$APP" "$ARBETE/Hyllan.zip"
notarisera "$ARBETE/Hyllan.zip"
xcrun stapler staple "$APP"

# 2. Skivavbilden
mkdir "$ARBETE/innehall"
ditto "$APP" "$ARBETE/innehall/Hyllan.app"
ln -s /Applications "$ARBETE/innehall/Program"
rm -f "$DMG"
hdiutil create -volname Hyllan -srcfolder "$ARBETE/innehall" -format UDZO -ov "$ARBETE/Hyllan.dmg" -quiet
codesign --force --timestamp -s "$IDENTITET" "$ARBETE/Hyllan.dmg"
notarisera "$ARBETE/Hyllan.dmg"
xcrun stapler staple "$ARBETE/Hyllan.dmg"
cp "$ARBETE/Hyllan.dmg" "$DMG"

# 3. Det avgörande provet: en kopia med karantänflagga.
cp "$DMG" "$ARBETE/prov.dmg"
xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;" "$ARBETE/prov.dmg"
spctl -a -vv -t open --context context:primary-signature "$ARBETE/prov.dmg" 2>&1
MONT=$(hdiutil attach -nobrowse -readonly "$DMG" | awk -F'\t' '/\/Volumes\//{print $NF}')
codesign --verify --deep --strict "$MONT/Hyllan.app" && echo "Appen i avbilden: signaturen håller"
spctl -a -vv -t exec "$MONT/Hyllan.app" 2>&1
hdiutil detach "$MONT" -quiet
echo "Klar: $DMG ($(du -h "$DMG" | cut -f1))"
