# Print Humanum

Nom de code du module : **Print Humanum** — HUMANUM CONSEILS & FORMATION, usage interne.
Équivalent fonctionnel de « Smart Printer App: Print, Scan », sous marque propre, sans abonnement ni publicité, 100 % local.

## Livrables générés

| Plateforme | Fichier |
|---|---|
| Android | `Print Humanum.apk` (universel) et `Print Humanum arm64.apk` (plus léger, téléphones récents) |
| Windows | `Print Humanum Setup.exe` (installateur) et le dossier portable `Release/print_humanum.exe` |
| macOS | `Print Humanum.dmg` (glisser l'app dans Applications) |

## Obtenir les trois binaires sans rien installer (recommandé)

1. Créer un dépôt **privé** sur GitHub, puis y déposer tout le contenu de ce dossier (bouton « uploading an existing file », dossier `.github` compris).
2. Onglet **Actions** : le workflow « Print Humanum — compilation » se lance tout seul (≈ 15 min).
3. En bas de l'exécution terminée, la rubrique **Artifacts** contient les fichiers Android, Windows et macOS.

## Compilation locale

- Mac : `./build-mac.sh` (Flutter 3.35+, Xcode ; produit aussi l'APK si le SDK Android est installé).
- Windows : `./build-windows.ps1` (Flutter 3.35+, Visual Studio 2022 « Développement Desktop C++ »).

## Fonctions

- **Imprimer** : PDF, Word, TXT, images, photos (1/2/4/9 par page, pleine page, N&B), page web (Android, macOS), notes. Dialogue système complet ; impression directe sur bureau avec imprimante mémorisée.
- **Scanner** : caméra avec détection des bords (Android, ML Kit), scanner réseau des multifonctions AirScan/eSCL (vitre ou chargeur, 150/300/600 ppp) sur les 3 plateformes, import d'images. Filtres, rotation, réordonnancement, export PDF.
- **Outils** : OCR local (ML Kit / Apple Vision / Windows.Media.Ocr), export Word, texte, PDF ; images → PDF, PDF → JPG, Word/TXT → PDF.
- **Modèles** : papier ligné, quadrillé, pointillé, calendrier mensuel, planning hebdomadaire, liste de tâches, étiquettes 3 × 8, carte de vœux pliée.
- **Documents** : bibliothèque locale (ouvrir, imprimer, OCR, partager, renommer, supprimer).

## Architecture

```
lib/
  main.dart · theme.dart          charte noir / Navy / blanc, police Inter, aucune icône
  core/ print_service             spouleurs natifs (Android Print Framework, Win32, CUPS)
        escl_scanner              découverte mDNS _uscan._tcp + protocole eSCL
        ocr_service               ML Kit · canal natif Vision · WinRT via PowerShell
        convert_service           DOCX lecture/écriture, PDF ↔ images
        pdf_builder · templates   génération PDF vectorielle
        library                   stockage local « Print Humanum »
  ui/   shell + 5 pages, print_sheet (aperçu et sortie commun)
platform_overrides/macos          fenêtre + OCR Vision
tool/patch_platforms.py           permissions, entitlements, noms, minSdk
tool/installer.iss                installateur Windows
```

## Limites connues

- Impression de page web indisponible sous Windows (moteur HTML absent) : imprimer depuis le navigateur.
- Scan caméra automatique réservé à Android ; sur ordinateur, utiliser le scanner de l'imprimante ou l'import.
- OCR Windows : requiert le pack de langue français de Windows (présent par défaut sur un Windows français).
- macOS : app signée localement (non notarisée) ; au premier lancement, clic droit sur l'app puis « Ouvrir ».
- Android : APK hors Play Store, autoriser « Installer des applications inconnues ».
