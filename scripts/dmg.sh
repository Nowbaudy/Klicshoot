#!/bin/zsh
# Crée build/Klicshoot-<version>.dmg, pour installer l'app sur un autre Mac.
set -euo pipefail
cd "${0:A:h}/.."

./scripts/construire.sh

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Ressources/Info.plist)
DMG="build/Klicshoot-$VERSION.dmg"
DOSSIER=$(mktemp -d)
trap 'rm -rf "$DOSSIER"' EXIT

ditto build/Klicshoot.app "$DOSSIER/Klicshoot.app"
ln -s /Applications "$DOSSIER/Applications"
cp Ressources/Installation.txt "$DOSSIER/À lire avant d'ouvrir.txt"
hdiutil create -quiet -ov -volname Klicshoot -fs HFS+ -format UDZO -srcfolder "$DOSSIER" "$DMG"
hdiutil verify -quiet "$DMG"
echo "Image disque créée : $PWD/$DMG"
