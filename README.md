# Klicshoot

Capture d'écran annotée pour la barre des menus de macOS. Tout reste sur le Mac : aucun réseau, aucun compte, aucune télémétrie.

Site : [nowbaudy.github.io/Klicshoot](https://nowbaudy.github.io/Klicshoot/)

![Une zone sélectionnée et annotée dans Klicshoot, avec la barre d'outils](docs/apercu.png)

Il faut un Mac Apple Silicon (M1 ou plus récent) sous macOS 27 ou plus.

## Télécharger

1. Téléchargez le fichier `.dmg` de la [dernière version](https://github.com/Nowbaudy/Klicshoot/releases/latest), ouvrez-le et glissez Klicshoot dans Applications.
2. Ouvrez Klicshoot. macOS le bloque, car l'app n'est pas validée par Apple : fermez le message, puis passez par **Réglages Système > Confidentialité et sécurité > Ouvrir quand même**.
3. Autorisez l'enregistrement de l'écran quand Klicshoot le demande, puis relancez-le.

## Compiler soi-même

Prérequis : Command Line Tools (`xcode-select --install`). Xcode n'est pas nécessaire.

```sh
./installer.sh
```

Le script compile, signe, installe dans `/Applications` et lance l'app. Au premier lancement, autorisez Klicshoot dans **Réglages Système > Confidentialité et sécurité > Enregistrement de l'écran**, puis relancez-le.

Pour créer l'image disque `build/Klicshoot-1.0.dmg` :

```sh
./scripts/dmg.sh
```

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

## Licence

[MIT](LICENSE)
