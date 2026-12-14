# ZKVdrive

**Accès chiffré de bout en bout à votre propre stockage cloud — 100 % zero-knowledge.**

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![Repository](https://img.shields.io/badge/GitHub-TMPJ--eng%2FZKVdrive-181717?logo=github)](https://github.com/TMPJ-eng/ZKVdrive)

---

## Présentation

**ZKVdrive** est une application multiplateforme Flutter (**macOS, Linux, Windows, iOS, Android**) permettant de créer et d'utiliser un coffre-fort chiffré directement sur votre propre espace cloud (en commençant par **Google Drive**).

### Principes Zero-Knowledge

- **Aucun serveur intermédiaire** : l'application communique uniquement et directement entre votre appareil et votre fournisseur de stockage cloud.
- **Chiffrement intégral côté client** : vos fichiers, leurs noms et l'arborescence de votre coffre sont chiffrés localement avant tout envoi vers le cloud.
- **Clé dérivée localement** : votre mot de passe maître ne quitte jamais votre appareil ; les clés cryptographiques sont dérivées localement à la volée (Argon2id) et les données sont protégées par chiffrement authentifié (XChaCha20-Poly1305).
- **Propriété totale des données** : votre fournisseur cloud ne voit que des blocs chiffrés opaques et les métadonnées minimales nécessaires à la synchronisation multi-appareils (`vault.json`).

Pour plus de détails sur le modèle de menace et les choix cryptographiques, consultez [SECURITY.md](SECURITY.md).

---

## Plateformes cibles

- macOS
- Linux
- Windows
- iOS
- Android

---

## Architecture du projet

Le projet suit une **Clean Architecture simplifiée**, avec une séparation stricte entre le cœur métier/cryptographique et l'interface utilisateur :

```text
lib/
├── core/
│   ├── crypto/          # Moteur de chiffrement zero-knowledge (zéro dépendance UI)
│   ├── storage/         # Interface abstraite CloudStorageProvider et implémentations
│   │   └── google_drive/
│   └── vault/           # Gestion du coffre (vault.json, index chiffré, synchro multi-appareils)
└── features/
    ├── auth/            # Authentification cloud & déverrouillage du coffre
    ├── onboarding/      # Parcours de création / connexion d'un coffre
    ├── explorer/        # Explorateur de fichiers chiffrés
    ├── viewer/          # Prévisualisation sécurisée de fichiers
    └── settings/        # Paramètres de l'application et de sécurité
```

---

## Développement

### Prérequis

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK ^3.14)
- Outils natifs correspondants à la plateforme cible (Xcode, Android Studio, toolchain Linux/Windows)

### Commandes utiles

```bash
# Récupérer les dépendances
flutter pub get

# Vérifier l'analyse statique
flutter analyze

# Lancer les tests
flutter test
```

> **Note sécurité :** ne commitez jamais vos fichiers de configuration OAuth locaux (`.env`, `google-services.json`, `GoogleService-Info.plist`, etc.). Ils sont strictement exclus par `.gitignore`.

---

## Sécurité

Si vous découvrez une vulnérabilité de sécurité, **n'ouvrez pas d'issue publique**. Consultez la procédure de signalement dans [SECURITY.md](SECURITY.md).

---

## Licence

Ce projet est distribué sous licence **GNU General Public License v3.0 (GPLv3)**.  
Consultez le fichier [LICENSE](LICENSE) pour le texte complet.
