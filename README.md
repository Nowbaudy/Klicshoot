# Klicshoot

Capture d'écran annotée pour la barre des menus de macOS. Tout reste sur le Mac : aucun réseau, aucun compte, aucune télémétrie.

Prérequis : Apple Silicon, macOS 27, Command Line Tools (`xcode-select --install`). Xcode n'est pas nécessaire.

## Installer

```sh
./installer.sh
```

Le script compile, signe, installe dans `/Applications` et lance l'app. Au premier lancement, autorisez Klicshoot dans **Réglages Système > Confidentialité et sécurité > Enregistrement de l'écran**, puis relancez-le.

### Sur un autre Mac

```sh
./scripts/dmg.sh
```

Crée `build/Klicshoot-1.0.dmg`. L'app n'est pas validée par Apple : au premier lancement, passez par **Réglages Système > Confidentialité et sécurité > Ouvrir quand même**. Les étapes sont dans le DMG.

## Utiliser

| Action | Raccourci |
|---|---|
| Capturer | ⇧⌘1 (modifiable) |
| Copier et fermer | ⌘C ou Entrée |
| Enregistrer en PNG | ⌘S |
| Annuler / rétablir | ⌘Z / ⇧⌘Z |
| Quitter sans copier | Échap |
| Texte : valider / nouvelle ligne | Entrée / ⇧Entrée |

Les PNG vont dans `Images/Klicshoot`, sauf autre choix dans les réglages.

## À savoir

- Une sélection reste sur un seul écran.
- L'image copiée n'est pas transmise aux autres appareils par le presse-papiers universel.
- Le floutage remplace la zone par des moyennes de gros blocs. Pour un mot de passe, préférez ne pas l'inclure dans la capture.
- Un raccourci n'est signalé comme pris que si macOS l'utilise ou si l'autre app l'a réservé en mode exclusif : macOS n'expose pas les autres cas.

## Développer

```sh
swift test
```

- `Sources/KlicshootCore` : géométrie, historique, rendu, export.
- `Sources/Klicshoot` : capture, overlay, réglages.
- `scripts/certificat.sh` : crée une fois le certificat local « Klicshoot Signature Locale ». Le supprimer du trousseau oblige à redonner l'autorisation d'écran.
- `scripts/icone.swift` : dessine l'icône.
