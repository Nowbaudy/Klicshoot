#!/bin/zsh
# Compile, signe et installe Klicshoot dans /Applications, puis le lance.
set -euo pipefail
cd "${0:A:h}"

CIBLE="/Applications/Klicshoot.app"

./scripts/construire.sh

# Remplace la version installée, une fois l'ancienne quittée.
pkill -x Klicshoot 2>/dev/null || true
while pgrep -xq Klicshoot; do sleep 0.1; done
rm -rf "$CIBLE"
ditto build/Klicshoot.app "$CIBLE"
open "$CIBLE"
echo "Klicshoot est installé dans /Applications et lancé."
