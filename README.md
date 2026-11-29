<p align="center">
  <img src="docs/logo.png" alt="Logo de ScreenMyMac" width="120">
</p>

<h1 align="center">ScreenMyMac — photos et vidéos d’écran sur Mac</h1>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-000000?logo=apple&logoColor=white" alt="macOS 15 ou plus récent">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-555555" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white" alt="Swift 5">
  <img src="https://img.shields.io/badge/100%25-hors%20ligne-2E7D32" alt="100 % hors ligne">
  <img src="https://img.shields.io/badge/langue-FR-1F6FEB" alt="Français">
</p>

<p align="center">
  Une application macOS native pour photographier et filmer votre écran, en entier ou sur une zone choisie.<br>
  Elle vit dans la barre des menus et fonctionne sur votre Mac : aucun compte, aucune connexion.
</p>

<p align="center">
  <img src="docs/screenshots/accueil.png" alt="Fenêtre de ScreenMyMac : quatre modes de capture et leurs options" width="380">
</p>

## Points forts

- **Quatre modes, quatre raccourcis** : photo ou vidéo, écran entier ou zone, depuis n’importe quelle app.
- **Son du Mac et micro** : chacun s’active séparément pour les vidéos.
- **Prêt à coller** : chaque capture est enregistrée et placée dans le presse-papiers.
- **Aperçu glissable** : déposez la capture dans une autre app, ouvrez-la ou jetez-la.
- **Photo pendant une vidéo** : les raccourcis photo restent actifs pendant l’enregistrement.
- **Captures propres** : les fenêtres de ScreenMyMac sont exclues des images et des vidéos.
- **Sans dépendance externe** : uniquement les frameworks d’Apple.

## Les modes

| Mode | Raccourci | Ce qu’il fait |
| --- | --- | --- |
| **Photo écran entier** | `⌃⌥1` | PNG de l’écran où se trouve la souris. |
| **Photo d’une zone** | `⌃⌥2` | PNG de la zone dessinée. |
| **Vidéo écran entier** | `⌃⌥3` | MP4 de l’écran où se trouve la souris. |
| **Vidéo d’une zone** | `⌃⌥4` | MP4 de la zone dessinée, entourée d’un cadre rouge absent de la vidéo. |

Les vidéos sont demandées à 60 images par seconde au plus, en H.264, ou en HEVC au-delà de 4096 × 2304 pixels.
Le pointeur est visible dans les vidéos, pas dans les photos.

## Options

| Option | Par défaut | Où la régler |
| --- | --- | --- |
| Attendre 3 secondes | Non | Fenêtre ou menu |
| Son du Mac | Oui | Fenêtre ou menu |
| Micro | Non | Fenêtre ou menu |
| Dossier des captures | `~/Pictures/ScreenMyMac` | Menu |
| Lancer à l’ouverture de session | Non | Menu |

## Captures d’écran

<p align="center">
  <img src="docs/screenshots/enregistrement.png" alt="Barre d’enregistrement : durée et bouton Arrêter" width="230"><br>
  <sub>Pendant une vidéo : durée écoulée et bouton Arrêter</sub>
</p>

## Configuration requise

- macOS 15 Sequoia ou plus récent, sur Mac Apple Silicon.
- L’autorisation « Enregistrement de l’écran » ; le micro est facultatif.
- Pour compiler : un SDK macOS 15 ou plus récent (Xcode ou ses outils en ligne de commande).

## Installation

1. Ouvrez `ScreenMyMac-1.0.dmg` et glissez **ScreenMyMac** dans le dossier **Applications**.
2. Lancez ScreenMyMac et faites une première capture.
3. Autorisez l’app dans **Réglages Système › Confidentialité et sécurité › Enregistrement de l’écran**, puis relancez-la.

> [!NOTE]
> L’app n’est pas signée avec un certificat Developer ID ni notarisée par Apple : macOS peut bloquer son premier lancement.
> Autorisez-la dans **Réglages Système › Confidentialité et sécurité › Ouvrir quand même**.
> N’installez ScreenMyMac que depuis une source de confiance.

## Prise en main

- **Lancer une capture** : raccourci, icône de la barre des menus ou fenêtre de l’app.
- **Choisir une zone** : glissez à la souris ; `Échap` ou un clic droit annule.
- **Arrêter une vidéo** : bouton **Arrêter**, clic sur l’icône de la barre des menus, `⌃⌥3` ou `⌃⌥4`.
- **Après la capture** : un aperçu s’affiche 8 secondes en bas à droite et reste tant que la souris le survole.

## Compiler depuis les sources

```bash
./build.sh    # compile, génère l’icône, signe et installe dans ~/Applications
./dmg.sh      # crée build/ScreenMyMac-<version>.dmg à partir de l’app compilée
```

Le script `build.sh` :
- compile pour arm64 avec `swiftc`, sans projet Xcode ;
- signe avec le premier certificat *Apple Development* trouvé, sinon en ad hoc (macOS peut alors redemander l’autorisation d’enregistrement après chaque compilation) ;
- ferme ScreenMyMac si elle tourne et remplace la copie installée : terminez d’abord tout enregistrement.

### Autotest

```bash
mkdir -p build/selftest
swiftc -D SELFTEST -swift-version 5 -target arm64-apple-macosx15.0 Sources/*.swift -o build/selftest/run
build/selftest/run build/selftest
```

Absent de l’app livrée. Il génère un rendu PNG des vues puis, si l’enregistrement d’écran est autorisé, filme réellement chaque écran.

## Structure du projet

```text
Sources/main.swift        point d’entrée
Sources/App.swift         barre des menus, raccourcis, déroulement des captures, aperçu
Sources/Capture.swift     photo et enregistrement vidéo
Sources/Selection.swift   sélection d’une zone
Sources/Views.swift       vues SwiftUI et modes de capture
Sources/SelfTest.swift    autotest
icon.swift                dessin de l’icône
Info.plist                métadonnées de l’app
build.sh, dmg.sh          compilation, installation, création du DMG
docs/                     logo et images du README
```

## Confidentialité et sécurité

- Le code de l’app n’envoie rien sur le réseau : pas de serveur, pas de statistiques, pas de compte.
- Les captures restent dans le dossier choisi ; si ce dossier est synchronisé (iCloud, Dropbox…), elles le seront aussi.
- Chaque capture est copiée dans le presse-papiers, lisible par les autres apps.
- L’accès au micro n’est demandé que si l’option est activée et qu’une vidéo démarre.

## Dépannage

- **macOS bloque l’app** : voir la note de la section Installation.
- **La capture demande une autorisation déjà donnée** : quittez et relancez ScreenMyMac.
- **Un raccourci ne répond pas** : une autre app l’utilise peut-être ; passez par l’icône de la barre des menus.
- **La vidéo n’a pas de micro** : autorisez ScreenMyMac dans Réglages Système › Confidentialité et sécurité › Microphone, puis réactivez l’option.
- **L’app n’est pas dans le Dock** : c’est normal, elle vit dans la barre des menus.

## Remerciements

- [**ScreenCaptureKit**](https://developer.apple.com/documentation/screencapturekit) — photos et vidéos de l’écran.
- [**SwiftUI**](https://developer.apple.com/documentation/swiftui) et [**AppKit**](https://developer.apple.com/documentation/appkit) — interface.
- [**Shields.io**](https://shields.io) — badges de ce README.
- La présentation de ce README s’inspire de celui de [**KPDF**](https://github.com/WeInpulse/Kpdf).
