#!/bin/zsh
# Compile et signe build/Klicshoot.app.
set -euo pipefail
cd "${0:A:h}/.."

NOM="Klicshoot Signature Locale"
APP="build/Klicshoot.app"

./scripts/certificat.sh
OPTIONS=(-c release --product Klicshoot)
swift build $OPTIONS

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build $OPTIONS --show-bin-path)/Klicshoot" "$APP/Contents/MacOS/"
# Retire les infos de débogage, qui contiennent les chemins du Mac de compilation.
strip -S "$APP/Contents/MacOS/Klicshoot"
cp Ressources/Info.plist "$APP/Contents/"
cp Ressources/Klicshoot.icns "$APP/Contents/Resources/"

# L'empreinte évite toute ambiguïté si un autre certificat porte le même nom.
EMPREINTE=$(security find-certificate -c "$NOM" -Z | awk '/SHA-1/ {print $NF; exit}')
codesign --force --options runtime --timestamp=none --sign "$EMPREINTE" "$APP"
codesign --verify --strict "$APP"
