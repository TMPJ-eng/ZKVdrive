# Politique de sécurité — ZKVdrive

Ce document décrit le modèle de menace de **ZKVdrive**, l'architecture cryptographique prévue ainsi que la procédure pour signaler une vulnérabilité de sécurité sur le dépôt [TMPJ-eng/ZKVdrive](https://github.com/TMPJ-eng/ZKVdrive).

---

## 1. Architecture Zero-Knowledge

ZKVdrive est conçu selon un modèle **100 % zero-knowledge** et **sans serveur tiers** :

- Aucun serveur ZKVdrive ne reçoit, ne stocke ni ne relaie vos fichiers, vos clés ou votre mot de passe maître.
- Toute dérivation de clé et toute opération de chiffrement / déchiffrement s'effectuent exclusivement en local sur l'appareil de l'utilisateur.
- Le fournisseur de stockage cloud (Google Drive, etc.) est considéré comme un stockage **non fiable** (*untrusted storage*).

---

## 2. Algorithmes cryptographiques prévus

| Rôle | Algorithme prévu | Notes de conception |
| :--- | :--- | :--- |
| **Dérivation de clé (KDF)** | **Argon2id** | Résistant aux attaques par GPU/ASIC et aux canaux auxiliaires ; paramètres (mémoire, itérations, parallélisme) et sel aléatoire stockés dans `vault.json`. |
| **Chiffrement authentifié (AEAD)** | **XChaCha20-Poly1305** | Clés 256 bits, nonces 192 bits (réduisant drastiquement le risque de collision de nonce lors de synchronisations multi-appareils) et authentification intégrée (intégrité + confidentialité). |
| **Métadonnées & structure** | Index chiffré + `vault.json` | Les noms de fichiers, l'arborescence et les métadonnées sensibles sont chiffrés ; seuls les paramètres cryptographiques publics nécessaires à l'ouverture du coffre figurent en clair dans `vault.json`. |

Le module `lib/core/crypto/` est isolé du reste de l'application avec **zéro dépendance UI**, afin de faciliter l'audit, les tests unitaires déterministes et la vérification cryptographique.

---

## 3. Modèle de menace

### Ce que ZKVdrive protège

- **Compromission du fournisseur cloud ou du compte cloud** : un attaquant ayant un accès en lecture seule au Drive ne peut lire ni le contenu des fichiers, ni leurs noms, ni l'arborescence, sans connaître le mot de passe maître.
- **Altération silencieuse des données distantes** : toute modification non autorisée d'un fichier chiffré ou de l'index est détectée grâce à l'authentification AEAD (Poly1305).
- **Interception réseau** : en complément de TLS vers les API du fournisseur cloud, les données transitent déjà chiffrées de bout en bout.

### Hors périmètre (limites connues)

- **Appareil compromis** : si le système d'exploitation de l'utilisateur est infecté par un malware (keylogger, dump mémoire, accès root), la confidentialité ne peut pas être garantie pendant que le coffre est déverrouillé.
- **Mot de passe maître faible** : la résistance face à une attaque hors ligne sur un coffre exfiltré dépend directement de l'entropie du mot de passe maître choisi par l'utilisateur.
- **Métadonnées inhérentes au stockage cloud** : le fournisseur cloud peut toujours observer le volume global stocké, le nombre d'objets chiffrés, les tailles approximatives et les horodatages d'accès/synchronisation.
- **Suppression malveillante sur le cloud** : un attaquant disposant d'un accès en écriture sur le Drive peut supprimer les fichiers chiffrés (disponibilité) ; des sauvegardes indépendantes restent recommandées.

---

## 4. Signaler une vulnérabilité

Si vous identifiez une faille de sécurité (cryptographie, fuite mémoire, gestion OAuth, validation de données, etc.), merci de suivre une divulgation responsable :

1. **Ne créez pas d'issue publique** et ne publiez pas d'exploit avant qu'un correctif soit disponible.
2. Signalez la vulnérabilité de manière privée via **GitHub Security Advisories** sur le dépôt officiel :  
   👉 [https://github.com/TMPJ-eng/ZKVdrive/security/advisories/new](https://github.com/TMPJ-eng/ZKVdrive/security/advisories/new)
3. Fournissez autant d'éléments que possible :
   - Description précise du problème et de l'impact potentiel ;
   - Étapes de reproduction ou preuve de concept ;
   - Version de ZKVdrive, plateforme et environnement concernés ;
   - Piste de correction éventuelle si vous en avez une.

### Engagement de traitement

- Un accusé de réception sera envoyé dès que possible après le signalement.
- Nous collaborerons avec vous pour confirmer le problème, préparer un correctif et coordonner la publication de l'avis de sécurité.
