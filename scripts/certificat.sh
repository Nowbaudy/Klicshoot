#!/bin/zsh
# Crée, une seule fois, le certificat local qui signe Klicshoot.
# Une signature stable évite que macOS oublie l'autorisation à chaque compilation.
set -euo pipefail

NOM="Klicshoot Signature Locale"
TROUSSEAU="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NOM" "$TROUSSEAU" >/dev/null 2>&1; then
    echo "Certificat « $NOM » déjà présent."
    exit 0
fi

DOSSIER=$(mktemp -d)
trap 'rm -rf "$DOSSIER"' EXIT
umask 077

cat > "$DOSSIER/config" <<FIN
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NOM
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
FIN

/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$DOSSIER/config" \
    -keyout "$DOSSIER/cle.pem" -out "$DOSSIER/cert.pem" 2>/dev/null
MOTDEPASSE=$(/usr/bin/openssl rand -hex 16)
/usr/bin/openssl pkcs12 -export -inkey "$DOSSIER/cle.pem" -in "$DOSSIER/cert.pem" \
    -name "$NOM" -out "$DOSSIER/id.p12" -passout "pass:$MOTDEPASSE"
# Seul codesign est autorisé à utiliser la clé.
security import "$DOSSIER/id.p12" -k "$TROUSSEAU" -P "$MOTDEPASSE" -T /usr/bin/codesign
echo "Certificat « $NOM » créé dans le trousseau de session."
