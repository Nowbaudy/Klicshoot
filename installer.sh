#!/bin/zsh
# Compile, signe et installe Klicshoot dans /Applications, puis le lance.
set -euo pipefail
cd "${0:A:h}"

NOM="Klicshoot Signature Locale"
APP="build/Klicshoot.app"
CIBLE="/Applications/Klicshoot.app"

./scripts/certificat.sh
OPTIONS=(-c release --product Klicshoot)
swift build $OPTIONS

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build $OPTIONS --show-bin-path)/Klicshoot" "$APP/Contents/MacOS/"
cp Ressources/Info.plist "$APP/Contents/"
cp Ressources/Klicshoot.icns "$APP/Contents/Resources/"

# L'empreinte évite toute ambiguïté si un autre certificat porte le même nom.
EMPREINTE=$(security find-certificate -c "$NOM" -Z | awk '/SHA-1/ {print $NF; exit}')
codesign --force --options runtime --timestamp=none --sign "$EMPREINTE" "$APP"
codesign --verify --strict "$APP"

# Remplace la version installée, une fois l'ancienne quittée.
pkill -x Klicshoot 2>/dev/null || true
while pgrep -xq Klicshoot; do sleep 0.1; done
rm -rf "$CIBLE"
ditto "$APP" "$CIBLE"
open "$CIBLE"
echo "Klicshoot est installé dans /Applications et lancé."
