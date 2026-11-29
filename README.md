# ScreenMyMac

Une app de barre des menus pour prendre des photos et des vidéos de l'écran de votre Mac, en entier ou sur une zone choisie.

Écrite en Swift (AppKit, SwiftUI, ScreenCaptureKit), sans dépendance externe ni projet Xcode.

## Utilisation

| Mode | Raccourci | Résultat |
| --- | --- | --- |
| Photo écran entier | `⌃⌥1` | PNG |
| Photo d'une zone | `⌃⌥2` | PNG |
| Vidéo écran entier | `⌃⌥3` | MP4 |
| Vidéo d'une zone | `⌃⌥4` | MP4 |

Les raccourcis fonctionnent depuis n'importe quelle app. Ils utilisent les touches physiques 1 à 4 de la rangée du haut, en AZERTY comme en QWERTY. Les modes sont aussi accessibles depuis l'icône de la barre des menus et la fenêtre de l'app.

- **Écran entier :** l'écran capturé est celui où se trouve la souris.
- **Zone :** glissez pour dessiner la zone. `Échap` ou un clic droit annule.
- **Arrêter une vidéo :** cliquez sur « Arrêter » ou sur l'icône de la barre des menus, ou appuyez sur `⌃⌥3` ou `⌃⌥4`.
- **Pendant une vidéo :** les raccourcis photo restent disponibles.

Les fenêtres de ScreenMyMac n'apparaissent pas dans les captures. Le pointeur est visible dans les vidéos, pas dans les photos.

### Après la capture

Le résultat est enregistré et placé dans le presse-papiers. Un aperçu s'affiche 8 secondes en bas à droite : glissez-le vers une autre app, ou utilisez ses boutons pour copier, montrer dans le Finder, ouvrir, mettre à la corbeille ou fermer.

### Options

| Option | Par défaut |
| --- | --- |
| Attendre 3 secondes | Non |
| Enregistrer le son du Mac | Oui |
| Enregistrer le micro | Non |
| Dossier des captures | `~/Pictures/ScreenMyMac` |
| Lancer à l'ouverture de session | Non |

Le dossier et le lancement à l'ouverture de session se règlent dans le menu de l'icône.

## Installation

Il faut un Mac Apple Silicon avec macOS 15 ou plus récent.

1. Ouvrez `ScreenMyMac-1.0.dmg` et glissez l'app dans Applications.
2. L'app n'est pas notariée. Si macOS la bloque, allez dans Réglages Système › Confidentialité et sécurité, puis « Ouvrir quand même ».
3. À la première capture, autorisez ScreenMyMac dans Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran, puis relancez l'app.

L'accès au micro n'est demandé que si vous activez cette option et lancez une vidéo.

## Compiler

Il faut un SDK macOS 15 ou plus récent (Xcode ou ses outils en ligne de commande).

```bash
./build.sh
```

Ce script compile l'app, génère l'icône, signe le tout et installe `ScreenMyMac.app` dans `~/Applications`. Il ferme l'app si elle tourne (terminez d'abord tout enregistrement) et remplace la copie installée.

La signature utilise le premier certificat *Apple Development* trouvé, ou à défaut une signature ad hoc. Avec une signature ad hoc, macOS peut redemander l'autorisation d'enregistrement après chaque compilation.

### Créer le DMG

```bash
./dmg.sh
```

À lancer après `build.sh`. Le fichier est créé dans `build/ScreenMyMac-<version>.dmg`, la version venant de `Info.plist`.

Pour distribuer l'app sans alerte Gatekeeper, il faut la signer avec un certificat *Developer ID Application* et la faire notarier. Ces scripts ne le font pas.

### Autotest

Absent de l'app livrée, il se compile avec le drapeau `SELFTEST` :

```bash
mkdir -p build/selftest && swiftc -D SELFTEST -swift-version 5 -target arm64-apple-macosx15.0 Sources/*.swift -o build/selftest/run && build/selftest/run build/selftest
```

Il produit un rendu PNG des vues, puis, si l'enregistrement d'écran est autorisé, de vraies vidéos de chaque écran dans `build/selftest`.

## Organisation

| Fichier | Rôle |
| --- | --- |
| `Sources/main.swift` | Point d'entrée |
| `Sources/App.swift` | Barre des menus, raccourcis, déroulement des captures, aperçu |
| `Sources/Capture.swift` | Photo et enregistrement vidéo (ScreenCaptureKit) |
| `Sources/Selection.swift` | Sélection d'une zone |
| `Sources/Views.swift` | Vues SwiftUI et modes de capture |
| `Sources/SelfTest.swift` | Autotest |
| `icon.swift` | Dessin de l'icône |
| `Info.plist` | Métadonnées de l'app |
| `build.sh` | Compilation, signature, installation |
| `dmg.sh` | Création du DMG |
