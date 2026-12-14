// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'Vérification de ZKVdrive_Vault/...';

  @override
  String get authSubtitle =>
      'Coffre-fort chiffré 100 % zero-knowledge sur votre propre cloud. Aucun serveur intermédiaire, clé dérivée localement.';

  @override
  String get chooseCloudStorage => 'Choisissez votre stockage cloud';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • Accès limité à ZKVdrive_Vault/';

  @override
  String get activeBadge => 'Actif';

  @override
  String get comingSoonBadge => 'Bientôt';

  @override
  String get oneDriveSubtitle => 'Stockage personnel & professionnel';

  @override
  String get dropboxSubtitle => 'Synchronisation chiffrée de bout en bout';

  @override
  String get webDavSubtitle => 'Serveur auto-hébergé compatible WebDAV';

  @override
  String get languageLabel => 'Langue';

  @override
  String get systemDefaultLanguage => 'Langue du système';

  @override
  String get createVaultTitle => 'Créer votre coffre';

  @override
  String get changeCloud => 'Changer de cloud';

  @override
  String get noVaultDetectedTitle => 'Aucun coffre détecté sur ce Drive';

  @override
  String get noVaultDetectedSubtitle =>
      'Choisissez un mot de passe maître robuste. Il dérive localement votre clé Argon2id et ne quitte jamais votre appareil.';

  @override
  String get masterPasswordLabel => 'Mot de passe maître';

  @override
  String get confirmMasterPasswordLabel => 'Confirmer le mot de passe maître';

  @override
  String get passwordsDoNotMatch => 'Les mots de passe ne correspondent pas';

  @override
  String get argon2Moderate => 'Modéré';

  @override
  String get argon2Fast => 'Rapide';

  @override
  String get generatingArgon2Keys => 'Génération des clés Argon2id...';

  @override
  String get createEncryptedVault => 'Créer le coffre chiffré';

  @override
  String strengthPrefix(String label) {
    return 'Robustesse : $label';
  }

  @override
  String get strengthWeak => 'Faible';

  @override
  String get strengthFair => 'Moyen';

  @override
  String get strengthGood => 'Bon';

  @override
  String get strengthExcellent => 'Excellent';

  @override
  String get passwordMinHint => 'Min. 8 car. (12+ recommandé)';

  @override
  String get criteriaMinLength => '12+ car.';

  @override
  String get criteriaUpperLower => 'Maj/min';

  @override
  String get criteriaDigits => 'Chiffres';

  @override
  String get criteriaSymbols => 'Symboles';

  @override
  String get recoveryKeyMandatoryTitle => 'Clé de récupération obligatoire';

  @override
  String get recoveryKeyWarning =>
      'ZKVdrive ne peut pas réinitialiser votre mot de passe. Conservez cette clé hors ligne (papier ou gestionnaire de mots de passe) : elle ne sera affichée qu\'une seule fois.';

  @override
  String get yourRecoveryKeyLabel => 'Votre clé de récupération (256 bits)';

  @override
  String get copyRecoveryKey => 'Copier la clé de récupération';

  @override
  String get recoveryKeyCopied => 'Clé copiée dans le presse-papiers';

  @override
  String get recoverySavedCheckbox =>
      'J\'ai sauvegardé ma clé de récupération en lieu sûr et je comprends qu\'elle est indispensable en cas d\'oubli.';

  @override
  String get enterMyVault => 'Accéder à mon coffre';

  @override
  String get unlockTitle => 'Déverrouiller ZKVdrive';

  @override
  String get disconnect => 'Déconnecter';

  @override
  String get vaultLockedTitle => 'Coffre chiffré verrouillé';

  @override
  String get vaultRecoveryTitle => 'Récupération du coffre';

  @override
  String get unlockPasswordSubtitle =>
      'Saisissez votre mot de passe maître pour déchiffrer localement votre coffre.';

  @override
  String get unlockRecoverySubtitle =>
      'Saisissez votre clé de récupération (groupes de 4 caractères) pour déchiffrer la clé maître localement.';

  @override
  String get recoveryKeyInputLabel => 'Clé de récupération (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'Déchiffrement local...';

  @override
  String get unlockButton => 'Déverrouiller';

  @override
  String get unlockWithBiometrics => 'Déverrouiller par biométrie';

  @override
  String get useMasterPassword => 'Utiliser le mot de passe maître';

  @override
  String get forgotPasswordUseRecovery =>
      'Mot de passe oublié ? Utiliser la clé de récupération';

  @override
  String get invalidPasswordError => 'Mot de passe maître incorrect.';

  @override
  String get invalidRecoveryKeyError =>
      'Clé de récupération invalide ou erronée.';

  @override
  String get biometricCancelledError =>
      'Authentification biométrique annulée ou clé indisponible.';

  @override
  String get navMyVault => 'Mon Coffre';

  @override
  String get navRecents => 'Récents';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get uploadAction => 'Importer';

  @override
  String get newFolderAction => 'Nouveau dossier';

  @override
  String get newAction => 'Nouveau';

  @override
  String get lockAction => 'Verrouiller';

  @override
  String get syncAction => 'Synchroniser';

  @override
  String get syncedSnackbar => 'Coffre synchronisé avec le cloud.';

  @override
  String get searchPlaceholder => 'Rechercher dans le coffre (100 % local)...';

  @override
  String get dropOverlayText =>
      'Déposez vos fichiers pour les chiffrer et les envoyer';

  @override
  String emptySearchTitle(String query) {
    return 'Aucun résultat pour « $query »';
  }

  @override
  String get emptySearchSubtitle =>
      'La recherche s\'effectue localement sur votre index déchiffré.';

  @override
  String get emptyFolderTitle => 'Ce dossier est vide';

  @override
  String get emptyFolderSubtitle =>
      'Glissez-déposez des fichiers ici ou cliquez sur Importer.';

  @override
  String get folderLabel => 'Dossier';

  @override
  String get actionPreview => 'Aperçu sécurisé';

  @override
  String get actionDownload => 'Télécharger';

  @override
  String get actionRename => 'Renommer';

  @override
  String get actionMove => 'Déplacer';

  @override
  String get actionDelete => 'Supprimer';

  @override
  String get cancelAction => 'Annuler';

  @override
  String get createAction => 'Créer';

  @override
  String get saveAction => 'Enregistrer';

  @override
  String get folderNameLabel => 'Nom du dossier';

  @override
  String get folderNameHint => 'Ex. Documents fiscaux';

  @override
  String get newNameLabel => 'Nouveau nom';

  @override
  String moveToTitle(String name) {
    return 'Déplacer « $name » vers';
  }

  @override
  String get vaultRootOption => 'Mon Coffre (racine)';

  @override
  String get deleteConfirmTitle => 'Supprimer définitivement ?';

  @override
  String deleteConfirmBody(String name) {
    return '« $name » sera supprimé du coffre chiffré et du cloud.';
  }

  @override
  String get saveDecryptedTitle => 'Enregistrer le fichier déchiffré';

  @override
  String downloadedSnackbar(String name) {
    return 'Téléchargé et déchiffré : $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return 'Chiffrement & envoi de $name ($percent %)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return 'Téléchargement & déchiffrement de $name ($percent %)';
  }

  @override
  String get viewerSubtitle => 'Déchiffré en mémoire • Effacé à la fermeture';

  @override
  String get viewerDecrypting => 'Déchiffrement sécurisé en cours...';

  @override
  String viewerError(String error) {
    return 'Impossible de déchiffrer l\'aperçu :\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'Aperçu intégré indisponible pour ce type ($mimeType). Le fichier a été déchiffré et vérifié ($bytes octets).';
  }

  @override
  String get viewerSaveToDevice => 'Enregistrer sur l\'appareil';

  @override
  String viewerPdfVerified(int bytes) {
    return 'Document PDF vérifié • $bytes octets';
  }

  @override
  String get viewerPdfTempNote =>
      'Un cache temporaire isolé sera écrasé par des zéros et supprimé dès la fermeture.';

  @override
  String get viewerExportPdf => 'Exporter le PDF déchiffré';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get biometricToggleTitle => 'Déverrouillage biométrique';

  @override
  String get biometricToggleSupported =>
      'Face ID, Touch ID, empreinte ou Windows Hello. Clé maître stockée uniquement dans le trousseau matériel.';

  @override
  String get biometricToggleUnsupported =>
      'Biométrie non disponible ou non configurée sur cet appareil.';

  @override
  String get autoLockTitle => 'Verrouillage automatique après inactivité';

  @override
  String get autoLockSubtitle =>
      'Efface immédiatement la clé maître en mémoire et purge le cache temporaire.';

  @override
  String get autoLockNever => 'Jamais';

  @override
  String get appearanceTitle => 'Apparence';

  @override
  String get themeAuto => 'Auto';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get syncSettingsTitle => 'Synchronisation multi-appareils';

  @override
  String get syncSettingsSubtitle =>
      'Vérifie l\'ETag / date distante de index.enc avant chaque écriture et rafraîchit au retour au premier plan.';

  @override
  String get syncAutoMerge => 'Fusion auto';

  @override
  String get syncStrict => 'Strict';

  @override
  String get vaultIdTitle => 'Identifiant du coffre';

  @override
  String get cryptographyTitle => 'Cryptographie';

  @override
  String get aboutSecurityTitle => 'À propos & Sécurité';

  @override
  String get aboutSecuritySubtitle =>
      'Fonctionnement zero-knowledge, licence GNU GPLv3 et dépôt GitHub';

  @override
  String get lockVaultNow => 'Verrouiller le coffre maintenant';

  @override
  String get disconnectCloudAccount => 'Déconnecter le compte cloud';

  @override
  String get aboutTagline =>
      'Coffre-fort cloud 100 % Zero-Knowledge • Open Source';

  @override
  String get aboutZkHeading => 'Architecture 100 % Zero-Knowledge';

  @override
  String get aboutZkBullet1 =>
      'Aucun serveur ZKVdrive : l\'application communique directement entre votre appareil et votre propre espace cloud (Google Drive).';

  @override
  String get aboutZkBullet2 =>
      'Chiffrement intégral côté client : vos fichiers, leurs noms et votre arborescence sont chiffrés localement avant tout envoi.';

  @override
  String get aboutZkBullet3 =>
      'Dérivation locale Argon2id : votre mot de passe maître ne quitte jamais votre appareil.';

  @override
  String get aboutZkBullet4 =>
      'Chiffrement authentifié XChaCha20-Poly1305 & secretstream (blocs de 64 Ko) via libsodium : confidentialité, intégrité et faible empreinte RAM.';

  @override
  String get aboutZkBullet5 =>
      'Trousseau matériel uniquement : lorsque la biométrie est activée, la clé maître reste dans le trousseau matériel et n\'est jamais écrite en clair sur le disque.';

  @override
  String get aboutLicenseHeading => 'Licence libre GNU GPLv3';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive est un logiciel libre distribué sous licence GNU General Public License v3.0 (GPLv3).';

  @override
  String get aboutLicenseBullet2 =>
      'Le code source est entièrement auditable, modifiable et redistribuable selon les termes de la GPLv3.';

  @override
  String get aboutGithubHeading => 'Code source & signalement de faille';

  @override
  String get aboutOpenGithub => 'Ouvrir le dépôt GitHub';

  @override
  String get aboutGithubCopied =>
      'Lien GitHub copié : https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'Configurez GOOGLE_CLIENT_ID via --dart-define=GOOGLE_CLIENT_ID=... pour activer Google Drive OAuth PKCE.';

  @override
  String currentVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get updatesSectionTitle => 'Mises à jour';

  @override
  String get updatesManualOnlyNote =>
      'ZKVdrive ne vérifie jamais les mises à jour automatiquement. Cliquez ci-dessous pour interroger GitHub Releases à la demande.';

  @override
  String get checkForUpdatesButton => 'Vérifier les mises à jour';

  @override
  String get checkingForUpdates => 'Vérification sur GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'Une nouvelle version ($version) est disponible sur GitHub Releases.';
  }

  @override
  String get downloadUpdateButton => 'Télécharger la mise à jour';

  @override
  String appUpToDateMessage(String version) {
    return 'ZKVdrive est à jour (v$version).';
  }

  @override
  String get updateCheckError =>
      'Impossible de vérifier les mises à jour pour le moment. Vérifiez votre connexion.';

  @override
  String get aboutAndUpdatesChip => 'Mises à jour & Infos';

  @override
  String get savedAccountsHeading => 'Vos coffres & comptes';

  @override
  String get addAnotherAccountHeading => 'Ajouter un autre Drive ou coffre';

  @override
  String get localVaultTitle => 'Dossier local chiffré';

  @override
  String get localVaultSubtitle =>
      'Zéro config • Disque local, SSD externe, clé USB ou dossier iCloud';

  @override
  String get addGoogleDriveTitle => 'Connecter un compte Google Drive';

  @override
  String get accountNameLabel => 'Nom du compte';

  @override
  String get googleClientIdHelper =>
      'Collez une seule fois votre Client ID et votre Client Secret Google Desktop OAuth (enregistrés localement pour tous vos comptes Google Drive). Google exige les deux sur ordinateur, même avec PKCE.';

  @override
  String get connectGoogleButton => 'Se connecter avec Google';

  @override
  String get switchAccountAction => 'Changer de compte / coffre';

  @override
  String get openSetupGuideButton => 'Tutoriel pas à pas (2 min)';

  @override
  String get googleGuideTitle => 'Guide de configuration Google Drive';

  @override
  String get googleGuideIntro =>
      'Comme ZKVdrive n\'utilise aucun serveur intermédiaire, la connexion à Google Drive utilise votre propre Client ID OAuth gratuit. Vous ne faites cette étape qu\'une seule fois — ensuite vous pourrez connecter 1, 2 ou plusieurs comptes Google Drive en un clic.';

  @override
  String get googleGuideStep1Title => 'Créer un projet Google Cloud gratuit';

  @override
  String get googleGuideStep1Body =>
      'Ouvrez Google Cloud Console, connectez-vous et créez un nouveau projet nommé « ZKVdrive » (aucune carte bancaire requise).';

  @override
  String get googleGuideOpenCloudConsole => 'Créer le projet sur Google Cloud';

  @override
  String get googleGuideStep2Title => 'Activer l\'API Google Drive';

  @override
  String get googleGuideStep2Body =>
      'Dans votre projet ZKVdrive, ouvrez la fiche « Google Drive API » puis cliquez sur « Activer ».';

  @override
  String get googleGuideOpenDriveApi => 'Ouvrir Google Drive API';

  @override
  String get googleGuideStep3Title =>
      'Configurer l\'écran de consentement OAuth';

  @override
  String get googleGuideStep3Body =>
      'Choisissez « Externe », indiquez « ZKVdrive » et votre email. Dans Champs d\'application (Scopes), ajoutez UNIQUEMENT le scope minimal drive.file ci-dessous. Dans Utilisateurs tests, ajoutez chaque adresse Gmail que vous souhaitez connecter.';

  @override
  String get googleGuideOpenConsentScreen => 'Ouvrir l\'écran de consentement';

  @override
  String get copyScopeTooltip => 'Copier le scope';

  @override
  String get googleGuideStep4Title =>
      'Créer un ID client OAuth (Application de bureau)';

  @override
  String get googleGuideStep4Body =>
      'Allez dans Identifiants → « Créer des identifiants » → « ID client OAuth » → Type : « Application de bureau » (Desktop app). Copiez à la fois l\'ID client (.apps.googleusercontent.com) ET le Code secret du client (GOCSPX-...) : Google exige les deux sur ordinateur même avec PKCE.';

  @override
  String get googleGuideOpenCredentials => 'Ouvrir la page Identifiants';

  @override
  String get googleGuideStep5Title =>
      'Coller votre Client ID et Client Secret une seule fois';

  @override
  String get googleGuideStep5Body =>
      'Collez les deux valeurs ci-dessous puis cliquez sur Enregistrer & continuer. Elles sont enregistrées localement pour tous vos comptes Google Drive.';

  @override
  String get googleGuideSaveAndContinue => 'Enregistrer & continuer';

  @override
  String get downloadAndInstallButton => 'Télécharger et installer';

  @override
  String get openOnGithubButton => 'Ouvrir sur GitHub';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'Téléchargement $percent %...';
  }

  @override
  String get verifyingUpdateChecksum =>
      'Vérification de l\'empreinte SHA-256...';

  @override
  String get updateReadyInstalled =>
      'Mise à jour vérifiée (SHA-256 OK) et ouverte. Remplacez ZKVdrive via l\'installateur — vos coffres et réglages restent intacts.';

  @override
  String get updateOpenInstallerAgain => 'Rouvrir l\'installateur';

  @override
  String updateDownloadFailed(String error) {
    return 'Échec du téléchargement ou de la vérification SHA-256 : $error';
  }

  @override
  String get googleClientSecretLabel => 'Client Secret Google OAuth (Bureau)';

  @override
  String get googleGuideTestUsersWarning =>
      'Important : dans Audience → Utilisateurs tests (Test users), vous DEVEZ ajouter chaque adresse Gmail que vous voulez connecter, sinon Google bloquera la connexion (Erreur 403).';

  @override
  String get uploadFolderAction => 'Importer un dossier';

  @override
  String get restartToUpdateButton => 'Redémarrer pour mettre à jour';

  @override
  String updateReadyToRestart(String version) {
    return 'Mise à jour $version vérifiée (SHA-256 OK) et prête ! Cliquez sur Redémarrer pour l\'appliquer automatiquement — vos coffres et réglages restent intacts.';
  }

  @override
  String get preparingUpdateInstall => 'Préparation de la mise à jour...';

  @override
  String get foldersSectionLabel => 'Dossiers';

  @override
  String get filesSectionLabel => 'Fichiers';

  @override
  String get gridViewTooltip => 'Vue grille';

  @override
  String get listViewTooltip => 'Vue liste';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count fichiers chiffrés • $size';
  }

  @override
  String get multiSyncAction => 'Synchroniser vers d\'autres coffres';

  @override
  String get multiSyncDialogTitle => 'Copier vers d\'autres coffres';

  @override
  String get multiSyncDialogSubtitle =>
      'Sélectionnez un ou plusieurs coffres (Google Drive, dossier local, SSD…) pour y copier et re-chiffrer ce contenu. Les fichiers déjà identiques sont ignorés.';

  @override
  String get multiSyncNoOtherVaults =>
      'Ajoutez d\'abord un autre Google Drive ou coffre local pour synchroniser vos dossiers sur plusieurs supports.';

  @override
  String get multiSyncLockedHint =>
      'Déverrouillez ce coffre une fois dans la session pour le cocher';

  @override
  String multiSyncStartButton(int count) {
    return 'Synchroniser ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return '$copied fichier(s) copié(s) vers $vaults coffre(s) ($skipped déjà à jour).';
  }

  @override
  String get autoMirrorSectionTitle => 'Sauvegarde automatique multi-coffres';

  @override
  String get autoMirrorSectionSubtitle =>
      'Chaque nouveau fichier ou dossier ajouté dans ce coffre est automatiquement copié et re-chiffré vers les coffres activés avec leur propre clé maître (les suppressions ne sont jamais propagées).';

  @override
  String get autoMirrorToggleInDialog =>
      'Synchroniser aussi automatiquement tous les futurs fichiers vers ces coffres';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'Sauvegarde auto active ($count)';
  }

  @override
  String get securityModeTitle => 'Mode de sécurité';

  @override
  String get securityModeChillLabel => 'Chill (Quotidien)';

  @override
  String get securityModeUltraLabel => 'Ultra-Sécurisé';

  @override
  String get securityModeChillDesc =>
      'Toujours 100 % chiffré sur Google Drive, mais s\'ouvre directement sur cet appareil sans retaper ton mot de passe à chaque fois (verrouillage auto désactivé).';

  @override
  String get securityModeUltraDesc =>
      'Sécurité maximale : ne mémorise jamais ta clé sur cet appareil, redemande ton mot de passe à chaque ouverture et verrouille automatiquement après inactivité.';

  @override
  String get rememberOnThisDeviceLabel =>
      'Rester déverrouillé sur cet appareil (Mode Chill)';

  @override
  String get addWebDavTitle => 'Connecter WebDAV / Nextcloud';

  @override
  String get webDavUrlLabel => 'URL du serveur (HTTPS)';

  @override
  String get webDavUsernameLabel => 'Nom d\'utilisateur';

  @override
  String get webDavPasswordLabel => 'Mot de passe (ou mot de passe d\'app)';

  @override
  String get webDavHelper =>
      'Compatible Nextcloud (/remote.php/dav/files/utilisateur/), ownCloud, NAS Synology, kDrive, Koofr, Hetzner Storage Box ou tout serveur WebDAV. Le mot de passe est stocké dans le trousseau sécurisé de votre appareil.';
}
